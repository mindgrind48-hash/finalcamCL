import AVFoundation
import FinalCamCore

/// Owns the capture session. Everything that touches it runs on one serial queue.
/// The `CameraController+` files hold the rest of it, so its members are not private.
final class CameraController: @unchecked Sendable {
    let session = AVCaptureSession()

    // Set once, before `start`. Called from background queues.
    var onState: (@Sendable (CameraState) -> Void)?
    var onLensSwitch: (@Sendable (Bool) -> Void)?
    var onProblem: (@Sendable (String?) -> Void)?

    let queue = DispatchQueue(label: "com.mindgrind.igcam.session")
    let output = AVCapturePhotoOutput()
    let log: EventLog

    var cameras = RearCameras.none
    var frontDevice: AVCaptureDevice?
    var frontPlan = LensPlan(lenses: [])
    var input: AVCaptureDeviceInput?
    var lens = LensKind.wide
    var zoom = 1.0
    var deviceZoom = 1.0
    /// The rear zoom to come back to from the front camera.
    var rearZoom = 1.0
    var torchLevel: Float?
    /// Photo sizes the camera in use advertises.
    var sizes: [PixelSize] = []
    var isConfigured = false
    var wantsRunning = false
    weak var previewLayer: AVCaptureVideoPreviewLayer?
    var rotation: AVCaptureDevice.RotationCoordinator?
    var previewAngleObservation: NSKeyValueObservation?
    var captures: [Int64: PhotoCaptureProcessor] = [:]
    var observers: [NSObjectProtocol] = []

    let pinchLock = NSLock()
    var pendingPinch: Double?

    var device: AVCaptureDevice? { input?.device }
    var activePlan: LensPlan { lens == .front ? frontPlan : cameras.plan }

    init(log: EventLog) {
        self.log = log
        observeSession()
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    func attach(_ layer: AVCaptureVideoPreviewLayer) {
        queue.async {
            self.previewLayer = layer
            if let device = self.device { self.followRotation(of: device) }
        }
    }

    /// Configures on first use, then runs the session.
    func start(openFront: Bool,
               initialZoom: @escaping @Sendable (LensPlan) -> Double,
               completion: @escaping @Sendable (Result<Void, Error>) -> Void) {
        queue.async {
            self.wantsRunning = true
            do {
                if !self.isConfigured {
                    try self.configure(openFront: openFront, initialZoom: initialZoom)
                }
                if !self.session.isRunning {
                    self.session.startRunning()
                    // Some of what a camera offers may only be known once it is running.
                    self.publish()
                }
                completion(.success(()))
            } catch {
                self.log.error("Camera setup failed: \(error.localizedDescription)")
                completion(.failure(error))
            }
        }
    }

    func resume() {
        queue.async {
            self.wantsRunning = true
            if self.isConfigured, !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        queue.async {
            self.wantsRunning = false
            // The torch does not come back on by itself after leaving the camera.
            if self.torchLevel != nil {
                self.torchLevel = nil
                self.applyTorch()
                self.publish()
            }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    // MARK: - Switching cameras

    func move(to target: ZoomTarget?) {
        guard isConfigured, let target else { return }
        do {
            if target.lens == lens, let device {
                try apply(target, to: device)
                publish()
            } else {
                onLensSwitch?(true)
                defer { onLensSwitch?(false) }
                try use(target)
                log.info("Switched camera to \(target.lens.rawValue)")
            }
        } catch {
            log.error("Zoom failed: \(error.localizedDescription)")
        }
    }

    private func configure(openFront: Bool, initialZoom: (LensPlan) -> Double) throws {
        cameras = CameraDiscovery.rear()
        frontDevice = CameraDiscovery.front()
        if let frontDevice, let format = CameraDiscovery.bestPhotoFormat(frontDevice) {
            frontPlan = LensPlan.front(maxDeviceZoom: Double(format.videoMaxZoomFactor))
        }
        rearZoom = initialZoom(cameras.plan)
        let rear = cameras.plan.target(for: rearZoom)
        let front = frontPlan.target(for: 1)
        guard let target = openFront ? (front ?? rear) : (rear ?? front) else {
            throw CameraError.noCamera
        }
        try use(target)
        isConfigured = true
        log.info("Camera ready: \(cameras.devices.count) rear, front \(frontDevice == nil ? "missing" : "found")")
    }

    /// Switches to the target's camera. Input, rotation and zoom change in one transaction,
    /// so the preview never shows a frame at the wrong angle or crop.
    private func use(_ target: ZoomTarget) throws {
        let found = target.lens == .front ? frontDevice : cameras.devices[target.lens]
        guard let newDevice = found else { throw CameraError.noCamera }
        let newInput = try AVCaptureDeviceInput(device: newDevice)
        if isConfigured, lens != .front { rearZoom = zoom }

        session.beginConfiguration()
        do {
            leaveCurrentCamera()
            try swapInput(to: newInput)
            try addOutputIfNeeded()
            followRotation(of: newDevice)
            try apply(target, to: newDevice)
        } catch {
            session.commitConfiguration()
            throw error
        }
        session.commitConfiguration()
        // The photo format of a new camera can take effect at commit and reset the zoom.
        try apply(target, to: newDevice)
        configurePhotoSizes(for: newDevice)
        useUprightShape(on: newDevice)
        applyPreviewAngle()
        resetFocus()
        applyTorch()
        publish()
    }

    /// Settles the camera that is about to be removed.
    private func leaveCurrentCamera() {
        guard let device else { return }
        // Do not carry a large photo size over to a camera that may not have it.
        let smallest = device.activeFormat.supportedMaxPhotoDimensions.min {
            Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height)
        }
        if session.outputs.contains(output), let smallest {
            output.maxPhotoDimensions = smallest
        }
        guard device.hasTorch, device.torchMode != .off else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = .off
            device.unlockForConfiguration()
        } catch {
            log.error("Torch failed: \(error.localizedDescription)")
        }
    }

    private func swapInput(to newInput: AVCaptureDeviceInput) throws {
        session.sessionPreset = .photo
        let oldInput = input
        if let oldInput { session.removeInput(oldInput) }
        guard session.canAddInput(newInput) else {
            if let oldInput, session.canAddInput(oldInput) { session.addInput(oldInput) }
            throw CameraError.cannotAddInput
        }
        session.addInput(newInput)
        input = newInput
    }

    private func addOutputIfNeeded() throws {
        guard !session.outputs.contains(output) else { return }
        guard session.canAddOutput(output) else { throw CameraError.cannotAddOutput }
        session.addOutput(output)
        output.maxPhotoQualityPrioritization = .quality
    }

    private func apply(_ target: ZoomTarget, to device: AVCaptureDevice) throws {
        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        let factor = min(max(CGFloat(target.deviceZoom), device.minAvailableVideoZoomFactor),
                         device.maxAvailableVideoZoomFactor)
        device.videoZoomFactor = factor
        lens = target.lens
        let base = cameras.plan.lenses.first { $0.kind == target.lens }?.baseZoom ?? 1
        deviceZoom = Double(factor)
        zoom = base * Double(factor)
    }

    /// Reads what the new camera offers and allows the largest size that can be used.
    private func configurePhotoSizes(for device: AVCaptureDevice) {
        let format = device.activeFormat
        sizes = format.supportedMaxPhotoDimensions.map {
            PixelSize(width: Int($0.width), height: Int($0.height))
        }
        // Deferred delivery finishes photos inside Apple Photos, so it stays off.
        if output.isAutoDeferredPhotoDeliverySupported {
            output.isAutoDeferredPhotoDeliveryEnabled = false
        }
        let options = ResolutionPlan.options(sizes: sizes, deviceZoom: 1)
        if let largest = options.last(where: { $0.availability == .available })?.size {
            output.maxPhotoDimensions = CMVideoDimensions(width: Int32(largest.width),
                                                          height: Int32(largest.height))
        }
        let crops = format.secondaryNativeResolutionZoomFactors.map { Double($0) }
        if lens == .front {
            frontPlan = LensPlan.front(maxDeviceZoom: Double(format.videoMaxZoomFactor))
        } else {
            cameras.plan = cameras.plan.updating(lens, maxDeviceZoom: Double(format.videoMaxZoomFactor),
                                                 nativeCropFactors: crops)
        }
        let offered = sizes.map(\.label).joined(separator: ", ")
        log.info("\(device.localizedName): offers \(offered); native crop zooms \(crops)")
    }

    /// The square front sensor can give an upright or a wide frame. FinalCam is upright.
    private func useUprightShape(on device: AVCaptureDevice) {
        guard device.position == .front,
              device.activeFormat.supportedDynamicAspectRatios.contains(.ratio3x4) else { return }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            let events = log
            device.setDynamicAspectRatio(.ratio3x4) { _, error in
                if let error { events.error("Front camera shape: \(error.localizedDescription)") }
            }
        } catch {
            log.error("Front camera shape: \(error.localizedDescription)")
        }
    }

    func publish() {
        onState?(CameraState(
            facing: lens == .front ? .front : .back,
            lens: lens,
            zoom: zoom,
            deviceZoom: deviceZoom,
            rearPlan: cameras.plan,
            activePlan: activePlan,
            sizes: sizes,
            hasFrontCamera: frontDevice != nil,
            hasFlash: output.supportedFlashModes.contains(.on),
            hasTorch: device?.hasTorch ?? false,
            torchLevel: torchLevel,
            tapFocuses: device?.isFocusPointOfInterestSupported ?? false,
            tapExposes: device?.isExposurePointOfInterestSupported ?? false
        ))
    }

    private func followRotation(of device: AVCaptureDevice) {
        let layer = previewLayer
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: layer)
        rotation = coordinator
        previewAngleObservation = coordinator.observe(
            \.videoRotationAngleForHorizonLevelPreview,
            options: [.initial, .new]
        ) { [weak layer] coordinator, _ in
            let angle = coordinator.videoRotationAngleForHorizonLevelPreview
            if let connection = layer?.connection, connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
        }
    }

    /// The preview's connection to a new camera may only exist once the change is committed.
    private func applyPreviewAngle() {
        guard let rotation, let connection = previewLayer?.connection else { return }
        let angle = rotation.videoRotationAngleForHorizonLevelPreview
        if connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }
    }
}

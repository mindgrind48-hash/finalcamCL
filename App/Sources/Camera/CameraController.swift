import AVFoundation
import FinalCamCore

/// Owns the capture session. Everything that touches it runs on one serial queue.
final class CameraController: @unchecked Sendable {
    let session = AVCaptureSession()

    // Set once, before `start`. Called from background queues.
    var onState: (@Sendable (CameraState) -> Void)?
    var onLensSwitch: (@Sendable (Bool) -> Void)?
    var onProblem: (@Sendable (String?) -> Void)?

    private let queue = DispatchQueue(label: "com.mindgrind.igcam.session")
    private let output = AVCapturePhotoOutput()
    private let log: EventLog

    private var cameras = RearCameras.none
    private var input: AVCaptureDeviceInput?
    private var lens = LensKind.wide
    private var zoom = 1.0
    private var isConfigured = false
    private var wantsRunning = false
    private weak var previewLayer: AVCaptureVideoPreviewLayer?
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var previewAngleObservation: NSKeyValueObservation?
    private var captures: [Int64: PhotoCaptureProcessor] = [:]
    private var observers: [NSObjectProtocol] = []

    private let pinchLock = NSLock()
    private var pendingPinch: Double?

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
            if let device = self.input?.device { self.followRotation(of: device) }
        }
    }

    /// Configures on first use, then runs the session.
    func start(initialZoom: @escaping @Sendable (LensPlan) -> Double,
               completion: @escaping @Sendable (Result<Void, Error>) -> Void) {
        queue.async {
            self.wantsRunning = true
            do {
                if !self.isConfigured { try self.configure(initialZoom: initialZoom) }
                if !self.session.isRunning { self.session.startRunning() }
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
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    // MARK: - Zoom and cameras

    /// A tapped lens button.
    func setZoom(_ value: Double) {
        queue.async { self.move(to: self.cameras.plan.target(for: value)) }
    }

    /// Pinch updates arrive faster than cameras switch, so only the newest one is applied.
    func pinch(to value: Double) {
        pinchLock.lock()
        let isIdle = pendingPinch == nil
        pendingPinch = value
        pinchLock.unlock()
        guard isIdle else { return }
        queue.async {
            self.pinchLock.lock()
            let latest = self.pendingPinch
            self.pendingPinch = nil
            self.pinchLock.unlock()
            guard let latest else { return }
            self.move(to: self.cameras.plan.pinchTarget(for: latest, current: self.lens))
        }
    }

    private func configure(initialZoom: (LensPlan) -> Double) throws {
        cameras = CameraDiscovery.rear()
        guard let target = cameras.plan.target(for: initialZoom(cameras.plan)) else {
            throw CameraError.noCamera
        }
        try use(target)
        isConfigured = true
        log.info("Camera ready with \(cameras.devices.count) rear cameras")
    }

    private func move(to target: ZoomTarget?) {
        guard isConfigured, let target else { return }
        do {
            if target.lens == lens, let device = input?.device {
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

    /// Switches to the target's camera. Input, rotation and zoom change in one transaction,
    /// so the preview never shows a frame at the wrong angle or crop.
    private func use(_ target: ZoomTarget) throws {
        guard let device = cameras.devices[target.lens] else { throw CameraError.noCamera }
        let newInput = try AVCaptureDeviceInput(device: device)
        session.beginConfiguration()
        do {
            try swapInput(to: newInput)
            try addOutputIfNeeded()
            followRotation(of: device)
            try apply(target, to: device)
        } catch {
            session.commitConfiguration()
            throw error
        }
        session.commitConfiguration()
        // The photo format of a new camera can take effect at commit and reset the zoom.
        try apply(target, to: device)
        choosePhotoSize(for: device)
        publish()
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
        zoom = base * Double(factor)
    }

    /// Phase 1 shoots at 12 MP; the resolution menu arrives in phase 2.
    private func choosePhotoSize(for device: AVCaptureDevice) {
        let format = device.activeFormat
        let sizes = format.supportedMaxPhotoDimensions.map {
            PixelSize(width: Int($0.width), height: Int($0.height))
        }
        if let size = PixelSize.closest(to: 12, in: sizes) {
            output.maxPhotoDimensions = CMVideoDimensions(width: Int32(size.width), height: Int32(size.height))
        }
        if output.isAutoDeferredPhotoDeliverySupported {
            output.isAutoDeferredPhotoDeliveryEnabled = false
        }
        let crops = format.secondaryNativeResolutionZoomFactors.map { Double($0) }
        cameras.plan = cameras.plan.updating(lens, maxDeviceZoom: Double(format.videoMaxZoomFactor),
                                             nativeCropFactors: crops)
        let offered = sizes.map(\.label).joined(separator: ", ")
        log.info("\(device.localizedName): offers \(offered); native crop zooms \(crops)")
    }

    private func publish() {
        let size = output.maxPhotoDimensions
        onState?(CameraState(lens: lens, zoom: zoom, plan: cameras.plan,
                             photoSize: PixelSize(width: Int(size.width), height: Int(size.height))))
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

    // MARK: - Capture

    func capture(willCapture: @escaping @Sendable () -> Void,
                 completion: @escaping @Sendable (Result<CapturedPhoto, Error>) -> Void) {
        queue.async {
            guard self.isConfigured, self.session.isRunning,
                  let connection = self.output.connection(with: .video), connection.isActive else {
                completion(.failure(CameraError.notReady))
                return
            }
            guard self.output.availablePhotoCodecTypes.contains(.hevc) else {
                completion(.failure(CameraError.heifUnavailable))
                return
            }
            // Level the photo to how the phone is held, although the interface stays portrait.
            if let angle = self.rotation?.videoRotationAngleForHorizonLevelCapture,
               connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            settings.maxPhotoDimensions = self.output.maxPhotoDimensions
            settings.photoQualityPrioritization = .quality
            let id = settings.uniqueID
            let lens = self.lens
            let zoom = self.zoom
            let processor = PhotoCaptureProcessor(willCapture: willCapture) { [weak self] result in
                completion(result.map { CapturedPhoto(data: $0, lens: lens, zoom: zoom) })
                self?.queue.async { self?.captures[id] = nil }
            }
            self.captures[id] = processor
            self.output.capturePhoto(with: settings, delegate: processor)
        }
    }

    // MARK: - Interruptions and errors

    private func observeSession() {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification,
                               object: session, queue: nil) { [weak self] note in
                self?.recover(from: note.userInfo?[AVCaptureSessionErrorKey] as? AVError)
            },
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification,
                               object: session, queue: nil) { [weak self] note in
                let raw = note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int
                self?.interrupted(raw.flatMap { AVCaptureSession.InterruptionReason(rawValue: $0) })
            },
            center.addObserver(forName: AVCaptureSession.interruptionEndedNotification,
                               object: session, queue: nil) { [weak self] _ in
                self?.log.info("Camera interruption ended")
                self?.onProblem?(nil)
            }
        ]
    }

    private func recover(from error: AVError?) {
        log.error("Camera error: \(error?.localizedDescription ?? "unknown")")
        queue.async {
            if self.wantsRunning, !self.session.isRunning { self.session.startRunning() }
        }
    }

    private func interrupted(_ reason: AVCaptureSession.InterruptionReason?) {
        let text: String
        switch reason {
        case .videoDeviceNotAvailableInBackground?:
            return
        case .videoDeviceInUseByAnotherClient?:
            text = "Another app is using the camera."
        case .videoDeviceNotAvailableDueToSystemPressure?:
            text = "The phone is too hot for the camera. Let it cool."
        default:
            text = "iOS has paused the camera."
        }
        log.error("Camera interrupted: \(text)")
        onProblem?(text)
    }
}

import AVFoundation
import FinalCamCore
import SwiftUI

/// The camera screen's state. All of it lives on the main actor.
@MainActor
final class CameraModel: ObservableObject {
    enum Status: Equatable {
        case starting, ready, denied
        case failed(String)
    }

    /// Where the last tap was, shown for a moment.
    struct FocusMark: Equatable {
        let id = UUID()
        var point: CGPoint
        /// Set when a tap can change brightness but cannot move focus.
        var label: String?
    }

    @Published private(set) var status = Status.starting
    @Published private(set) var state: CameraState?
    @Published private(set) var focusMark: FocusMark?
    @Published private(set) var isSwitchingLens = false
    @Published private(set) var isCapturing = false
    @Published private(set) var shutterClosed = false
    @Published private(set) var message = ""
    @Published private(set) var problem: String?

    @Published var aspect: AspectRatio {
        didSet { settings.lastAspect = aspect }
    }
    @Published var flash: FlashChoice {
        didSet { settings.flash = flash }
    }
    /// The size asked for. `resolution` is what can be used right now.
    @Published var megapixels: Int {
        didSet { settings.lastMegapixels = megapixels }
    }
    @Published var torchBrightness: Double {
        didSet {
            settings.torchBrightness = torchBrightness
            if isTorchOn { controller.setTorch(Float(torchBrightness)) }
        }
    }

    var onSaved: (() -> Void)?
    var session: AVCaptureSession { controller.session }

    private let controller: CameraController
    private let settings: AppSettings
    private let vault: Vault
    private let log: EventLog
    private let saveQueue = DispatchQueue(label: "com.mindgrind.igcam.save", qos: .userInitiated)
    private weak var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasStarted = false
    private var pinchStart: Double?
    private var switchCount = 0

    init(settings: AppSettings, vault: Vault, log: EventLog) {
        self.settings = settings
        self.vault = vault
        self.log = log
        controller = CameraController(log: log)
        // Set the wrappers directly: nothing should be written back while starting up.
        _aspect = Published(wrappedValue: settings.startAspect ?? settings.lastAspect)
        _flash = Published(wrappedValue: settings.flash)
        _megapixels = Published(wrappedValue: settings.startMegapixels ?? settings.lastMegapixels)
        _torchBrightness = Published(wrappedValue: settings.torchBrightness)
        controller.onState = { [weak self] state in
            CameraModel.deliver { [weak self] in self?.update(state) }
        }
        controller.onLensSwitch = { [weak self] switching in
            CameraModel.deliver { [weak self] in self?.lensSwitch(switching) }
        }
        controller.onProblem = { [weak self] text in
            CameraModel.deliver { [weak self] in self?.problem = text }
        }
    }

    /// Runs camera callbacks on the main actor in the order they were sent. Separate tasks
    /// give no such promise, and a lens switch needs "started" to arrive before "finished".
    private nonisolated static func deliver(_ work: @escaping @MainActor @Sendable () -> Void) {
        DispatchQueue.main.async { MainActor.assumeIsolated { work() } }
    }

    // MARK: - What the screen reads

    var plan: LensPlan { state?.rearPlan ?? LensPlan(lenses: []) }
    var zoom: Double { state?.zoom ?? 1 }
    var isFront: Bool { state?.facing == .front }
    var hasFrontCamera: Bool { state?.hasFrontCamera ?? false }
    var hasFlash: Bool { state?.hasFlash ?? false }
    var hasTorch: Bool { state?.hasTorch ?? false }
    var isTorchOn: Bool { state?.torchLevel != nil }

    var resolutionOptions: [ResolutionOption] {
        guard let state else { return [] }
        return ResolutionPlan.options(sizes: state.sizes, deviceZoom: state.deviceZoom)
    }

    /// The size the next shot asks for.
    var resolution: ResolutionOption? {
        ResolutionPlan.effective(wanted: megapixels, options: resolutionOptions)
    }

    /// Why the chosen size is not the one in use, so falling back is never silent.
    var resolutionNote: String? {
        guard let state, let used = resolution, used.megapixels != megapixels else { return nil }
        switch resolutionOptions.first(where: { $0.megapixels == megapixels })?.availability {
        case .needsNativeZoom?:
            return "\(megapixels) MP needs exactly \(ZoomLabel.text(state.zoom / state.deviceZoom))"
        case .needsPhotoLibrary?:
            return "\(megapixels) MP is not available"
        case .available?, nil:
            return "no \(megapixels) MP on this camera"
        }
    }

    /// What the next shot will be, for the line under the viewfinder.
    var captureSummary: String {
        guard let option = resolution else { return "" }
        if let resolutionNote { return "\(option.megapixels) MP · \(resolutionNote)" }
        let upright = PixelSize(width: min(option.size.width, option.size.height),
                                height: max(option.size.width, option.size.height))
        return "\(option.megapixels) MP HEIF · \(aspect.crop(in: upright).size.label)"
    }

    // MARK: - Lifecycle

    /// Safe to call again, for example on returning to the app.
    func start() async {
        if hasStarted {
            resume()
            return
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            status = .denied
            log.error("Camera permission denied")
            return
        }
        hasStarted = true
        let preferred = settings.startStop
        let last = settings.lastZoom
        let openFront = preferred == .front || (preferred == nil && settings.lastWasFront)
        controller.start(openFront: openFront,
                         initialZoom: { $0.startZoom(preferred: preferred, last: last) },
                         completion: { [weak self] result in
            CameraModel.deliver { [weak self] in self?.started(result) }
        })
    }

    func resume() {
        guard hasStarted else { return }
        controller.resume()
    }

    func pause() {
        controller.stop()
    }

    func attach(_ layer: AVCaptureVideoPreviewLayer) {
        previewLayer = layer
        controller.attach(layer)
    }

    private func started(_ result: Result<Void, Error>) {
        switch result {
        case .success:
            status = .ready
        case .failure(let error):
            hasStarted = false
            status = .failed(error.localizedDescription)
        }
    }

    private func update(_ new: CameraState) {
        state = new
        if new.facing == .back { settings.lastZoom = new.zoom }
        settings.lastWasFront = new.facing == .front
    }

    // MARK: - Zoom, cameras, focus and torch

    // Cameras do not change while a photo is being taken, so the shot is not lost.

    func select(_ stop: LensStop) {
        guard stop.isAvailable, !isCapturing else { return }
        controller.setZoom(stop.zoom)
    }

    func showFront() {
        guard !isCapturing else { return }
        controller.showFront()
    }

    func flip() {
        guard !isCapturing else { return }
        controller.flip()
    }

    func pinch(_ magnification: Double) {
        guard status == .ready, !isCapturing, let state else { return }
        let start = pinchStart ?? state.zoom
        pinchStart = start
        controller.pinch(to: state.activePlan.clamp(start * magnification))
    }

    func pinchEnded() {
        pinchStart = nil
    }

    func setTorch(_ isOn: Bool) {
        controller.setTorch(isOn ? Float(torchBrightness) : nil)
    }

    /// A tap on the preview, in the preview's own coordinates.
    func tap(at point: CGPoint) {
        guard status == .ready, let previewLayer, let state,
              state.tapFocuses || state.tapExposes else { return }
        controller.focus(at: previewLayer.captureDevicePointConverted(fromLayerPoint: point))
        let mark = FocusMark(point: point, label: state.tapFocuses ? nil : "AE")
        focusMark = mark
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if focusMark == mark { focusMark = nil }
        }
    }

    private func lensSwitch(_ switching: Bool) {
        if switching {
            switchCount += 1
            isSwitchingLens = true
            focusMark = nil
            return
        }
        let current = switchCount
        Task {
            // Keep the cover up over the first frames of the new camera.
            try? await Task.sleep(for: .milliseconds(250))
            if current == switchCount { isSwitchingLens = false }
        }
    }

    // MARK: - Capture

    func capture() {
        guard status == .ready, !isCapturing, !isSwitchingLens else { return }
        isCapturing = true
        message = "Capturing…"
        // Remember what was asked for at the moment of the press.
        let option = resolution
        let shape = aspect
        let request = CaptureRequest(size: option?.size, flash: flash, mirrorFront: settings.mirrorFront)
        controller.capture(
            request,
            willCapture: { [weak self] in
                CameraModel.deliver { [weak self] in self?.blink() }
            },
            completion: { [weak self] result in
                CameraModel.deliver { [weak self] in
                    self?.save(result, shape: shape, asked: option?.megapixels)
                }
            }
        )
    }

    private func blink() {
        shutterClosed = true
        Task {
            try? await Task.sleep(for: .milliseconds(80))
            shutterClosed = false
        }
    }

    private func save(_ result: Result<CapturedPhoto, Error>, shape: AspectRatio, asked: Int?) {
        switch result {
        case .failure(let error):
            finish("Capture failed: \(error.localizedDescription)", failed: true)
        case .success(let photo):
            message = "Saving…"
            let vault = vault
            saveQueue.async { [weak self] in
                let outcome = Result { try CameraModel.store(photo, shape: shape, in: vault) }
                CameraModel.deliver { [weak self] in
                    self?.stored(outcome, asked: asked, flashFired: photo.flashFired)
                }
            }
        }
    }

    private nonisolated static func store(_ photo: CapturedPhoto, shape: AspectRatio,
                                          in vault: Vault) throws -> CaptureRecord {
        let date = Date()
        let record = CaptureRecord(
            id: CaptureRecord.makeID(date: date),
            capturedAt: date,
            fileName: "original.heic",
            size: ImageFile.orientedSize(of: photo.data) ?? PixelSize(width: 0, height: 0),
            byteCount: photo.data.count,
            lens: photo.lens,
            zoom: photo.zoom,
            appBuild: AppInfo.version,
            aspect: shape == .auto ? nil : shape
        )
        try vault.add(photo.data, as: record)
        return record
    }

    private func stored(_ outcome: Result<CaptureRecord, Error>, asked: Int?, flashFired: Bool) {
        switch outcome {
        case .success(let record):
            let size = record.crop.size.label
            let flashNote = flashFired ? " · flash" : ""
            let got = ResolutionPlan.name(of: record.size)
            if let asked, got < asked {
                // iOS treats the size as a request. Say so when it gave less.
                log.error("Asked for \(asked) MP, iOS returned \(record.size.label)")
                finish("Saved \(got) MP, not \(asked) MP\(flashNote)", failed: false)
            } else {
                finish("Saved \(size) · \(ZoomLabel.text(record.zoom))\(flashNote)", failed: false)
            }
            onSaved?()
        case .failure(let error):
            finish("Could not save: \(error.localizedDescription)", failed: true)
        }
    }

    private func finish(_ text: String, failed: Bool) {
        isCapturing = false
        message = text
        if failed {
            log.error(text)
        } else {
            log.info(text)
        }
    }
}

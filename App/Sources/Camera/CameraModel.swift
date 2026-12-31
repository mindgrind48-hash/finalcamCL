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

    @Published private(set) var status = Status.starting
    @Published private(set) var plan = LensPlan(lenses: [])
    @Published private(set) var zoom = 1.0
    @Published private(set) var photoSize: PixelSize?
    @Published private(set) var isSwitchingLens = false
    @Published private(set) var isCapturing = false
    @Published private(set) var shutterClosed = false
    @Published private(set) var message = ""
    @Published private(set) var problem: String?

    var onSaved: (() -> Void)?
    var session: AVCaptureSession { controller.session }

    private let controller: CameraController
    private let settings: AppSettings
    private let vault: Vault
    private let log: EventLog
    private let saveQueue = DispatchQueue(label: "com.mindgrind.igcam.save", qos: .userInitiated)
    private var hasStarted = false
    private var pinchStart: Double?
    private var switchCount = 0

    init(settings: AppSettings, vault: Vault, log: EventLog) {
        self.settings = settings
        self.vault = vault
        self.log = log
        controller = CameraController(log: log)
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
        controller.start(initialZoom: { $0.startZoom(preferred: preferred, last: last) },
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

    // MARK: - Zoom

    func select(_ stop: LensStop) {
        guard stop.isAvailable else { return }
        controller.setZoom(stop.zoom)
    }

    func pinch(_ magnification: Double) {
        guard status == .ready else { return }
        let start = pinchStart ?? zoom
        pinchStart = start
        controller.pinch(to: plan.clamp(start * magnification))
    }

    func pinchEnded() {
        pinchStart = nil
    }

    private func update(_ state: CameraState) {
        plan = state.plan
        zoom = state.zoom
        photoSize = state.photoSize
        settings.lastZoom = state.zoom
    }

    private func lensSwitch(_ switching: Bool) {
        if switching {
            switchCount += 1
            isSwitchingLens = true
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
        controller.capture(
            willCapture: { [weak self] in
                CameraModel.deliver { [weak self] in self?.blink() }
            },
            completion: { [weak self] result in
                CameraModel.deliver { [weak self] in self?.save(result) }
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

    private func save(_ result: Result<CapturedPhoto, Error>) {
        switch result {
        case .failure(let error):
            finish("Capture failed: \(error.localizedDescription)", failed: true)
        case .success(let photo):
            message = "Saving…"
            let vault = vault
            saveQueue.async { [weak self] in
                let outcome = Result { try CameraModel.store(photo, in: vault) }
                CameraModel.deliver { [weak self] in self?.stored(outcome) }
            }
        }
    }

    private nonisolated static func store(_ photo: CapturedPhoto, in vault: Vault) throws -> CaptureRecord {
        let date = Date()
        let record = CaptureRecord(
            id: CaptureRecord.makeID(date: date),
            capturedAt: date,
            fileName: "original.heic",
            size: ImageFile.orientedSize(of: photo.data) ?? PixelSize(width: 0, height: 0),
            byteCount: photo.data.count,
            lens: photo.lens,
            zoom: photo.zoom,
            appBuild: AppInfo.version
        )
        try vault.add(photo.data, as: record)
        return record
    }

    private func stored(_ outcome: Result<CaptureRecord, Error>) {
        switch outcome {
        case .success(let record):
            finish("Saved \(record.size.label) · \(ZoomLabel.text(record.zoom))", failed: false)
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

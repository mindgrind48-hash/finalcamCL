import FinalCamCore
import SwiftUI

@main
struct FinalCamApp: App {
    @StateObject private var settings: AppSettings
    @StateObject private var gallery: GalleryModel
    @StateObject private var camera: CameraModel
    private let log: EventLog

    init() {
        let support = URL.applicationSupportDirectory
        let log = EventLog(fileURL: support.appending(path: "events.json"))
        let settings = AppSettings()
        log.infoEnabled = settings.loggingEnabled
        log.info("Started FinalCam \(AppInfo.version)")
        let vault = Vault(root: support.appending(path: "Vault", directoryHint: .isDirectory))
        let gallery = GalleryModel(vault: vault, log: log)
        let camera = CameraModel(settings: settings, vault: vault, log: log)
        camera.onSaved = { [weak gallery] in gallery?.reload() }
        self.log = log
        _settings = StateObject(wrappedValue: settings)
        _gallery = StateObject(wrappedValue: gallery)
        _camera = StateObject(wrappedValue: camera)
    }

    var body: some Scene {
        WindowGroup {
            CameraScreen(log: log)
                .environmentObject(settings)
                .environmentObject(gallery)
                .environmentObject(camera)
                .preferredColorScheme(.dark)
        }
    }
}

enum AppInfo {
    /// For example "0.1.0 (12)", where 12 is the build run that produced the app.
    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}

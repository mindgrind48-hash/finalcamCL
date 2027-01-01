import FinalCamCore
import SwiftUI

/// Controls sit above and below the preview; nothing covers the subject.
struct CameraScreen: View {
    enum Panel: String, Identifiable {
        case help, settings, diagnostics
        var id: String { rawValue }
    }

    // Not private: that would also hide the initialiser other files use.
    let log: EventLog
    @EnvironmentObject var camera: CameraModel
    @Environment(\.scenePhase) var scenePhase
    @State var panel: Panel?
    @State var showGallery = false
    @State var showFX = false

    var body: some View {
        VStack(spacing: 0) {
            TopBar(fxOpen: $showFX) { panel = $0 }
            Spacer(minLength: 0)
            Viewfinder()
            StatusStrip()
            Spacer(minLength: 0)
            if showFX {
                FXDrawer()
            }
            LensBar()
            ShutterBar { showGallery = true }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden()
        .task { await camera.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { camera.pause() }
            if phase == .active, !showGallery { Task { await camera.start() } }
        }
        .onChange(of: showGallery) { _, shown in
            if shown { camera.pause() }
        }
        .sheet(item: $panel) { panel in
            switch panel {
            case .help: HelpView()
            case .settings: SettingsView(log: log)
            case .diagnostics: DiagnosticsView(log: log)
            }
        }
        .fullScreenCover(isPresented: $showGallery, onDismiss: { camera.resume() }) {
            GalleryView()
        }
    }
}

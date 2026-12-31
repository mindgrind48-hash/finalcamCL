import SwiftUI
import UIKit

/// The preview at the sensor's 3:4 shape, with nothing drawn over it while it is live.
struct Viewfinder: View {
    @EnvironmentObject private var camera: CameraModel

    var body: some View {
        ZStack {
            CameraPreview(session: camera.session) { camera.attach($0) }
            if camera.isSwitchingLens {
                Rectangle().fill(.ultraThinMaterial).transition(.opacity)
            }
            if camera.shutterClosed {
                Color.black
            }
            notice
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .clipped()
        .contentShape(Rectangle())
        .gesture(
            MagnifyGesture()
                .onChanged { camera.pinch(Double($0.magnification)) }
                .onEnded { _ in camera.pinchEnded() }
        )
        .animation(.easeOut(duration: 0.15), value: camera.isSwitchingLens)
    }

    @ViewBuilder private var notice: some View {
        switch camera.status {
        case .starting:
            ProgressView()
        case .denied:
            PermissionNotice()
        case .failed(let reason):
            Text(reason)
                .multilineTextAlignment(.center)
                .padding()
        case .ready:
            if let problem = camera.problem {
                Text(problem)
                    .multilineTextAlignment(.center)
                    .padding()
                    .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
                    .padding()
            }
        }
    }
}

private struct PermissionNotice: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "camera.fill").font(.largeTitle)
            Text("FinalCam needs the camera").font(.headline)
            Text("Turn on Camera for FinalCam in Settings.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .multilineTextAlignment(.center)
        .padding()
    }
}

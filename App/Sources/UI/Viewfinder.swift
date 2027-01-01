import FinalCamCore
import SwiftUI
import UIKit

/// A 3:4 area holding the preview in the chosen shape. Only passing things are drawn over
/// it: the focus mark, the cover while cameras change and the shutter blink.
struct Viewfinder: View {
    @EnvironmentObject private var camera: CameraModel

    var body: some View {
        ZStack {
            Color.black
            preview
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

    /// The tap, the mark and the picture share one frame, so their coordinates agree.
    private var preview: some View {
        CameraPreview(session: camera.session) { camera.attach($0) }
            .aspectRatio(CGFloat(camera.aspect.screenRatio ?? 3.0 / 4.0), contentMode: .fit)
            .overlay {
                if let mark = camera.focusMark {
                    FocusRing(label: mark.label).position(mark.point)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { camera.tap(at: $0) }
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

private struct FocusRing: View {
    let label: String?

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .stroke(Color.yellow, lineWidth: 1.5)
            .frame(width: 64, height: 64)
            .overlay(alignment: .bottom) {
                if let label {
                    Text(label).font(.caption2.weight(.semibold)).foregroundStyle(.yellow)
                }
            }
            .allowsHitTesting(false)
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

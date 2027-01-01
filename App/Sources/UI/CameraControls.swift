import FinalCamCore
import SwiftUI

struct StatusStrip: View {
    @EnvironmentObject private var camera: CameraModel

    var body: some View {
        HStack(spacing: 6) {
            Text(camera.captureSummary)
                .foregroundStyle(camera.resolutionNote == nil ? Color.secondary : Color.orange)
            Spacer(minLength: 8)
            if camera.isCapturing {
                ProgressView().controlSize(.mini)
            }
            Text(camera.message)
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 16)
        .frame(height: 28)
    }
}

struct LensBar: View {
    @EnvironmentObject private var camera: CameraModel

    var body: some View {
        HStack(spacing: 12) {
            ForEach(camera.plan.stops()) { stop in
                lensButton(stop)
            }
            if camera.hasFrontCamera {
                frontButton
            }
        }
        .frame(height: 52)
    }

    private func lensButton(_ stop: LensStop) -> some View {
        let isActive = !camera.isFront && stop.isAvailable
            && camera.plan.activeStop(for: camera.zoom) == stop.id
        return Button { camera.select(stop) } label: {
            circle(isActive: isActive) {
                Text(isActive ? ZoomLabel.text(camera.zoom) : stop.label)
                if stop.source == .digital {
                    Text("digital").font(.system(size: 8))
                }
            }
        }
        .disabled(!stop.isAvailable)
        .opacity(stop.isAvailable ? 1 : 0.3)
        .accessibilityLabel("\(stop.label) lens")
    }

    private var frontButton: some View {
        Button { camera.showFront() } label: {
            circle(isActive: camera.isFront) {
                Text(camera.isFront && camera.zoom > 1.05 ? ZoomLabel.text(camera.zoom) : "Front")
            }
        }
        .accessibilityLabel("Front camera")
    }

    private func circle<Content: View>(isActive: Bool,
                                       @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .font(.footnote.weight(.semibold).monospacedDigit())
        .foregroundStyle(isActive ? Color.yellow : Color.white)
        .frame(width: 46, height: 46)
        .background(Circle().fill(Color.white.opacity(isActive ? 0.18 : 0.08)))
    }
}

struct ShutterBar: View {
    let openGallery: () -> Void
    @EnvironmentObject var camera: CameraModel
    @EnvironmentObject var gallery: GalleryModel

    var body: some View {
        HStack {
            Button(action: openGallery) { latest }
                .accessibilityLabel("Gallery")
            Spacer()
            shutter
            Spacer()
            flip
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 10)
    }

    private var shutter: some View {
        let isReady = camera.status == .ready && !camera.isCapturing
        return Button { camera.capture() } label: {
            ZStack {
                Circle().stroke(Color.white, lineWidth: 4).frame(width: 72, height: 72)
                Circle().fill(Color.white).frame(width: 60, height: 60)
            }
            .opacity(isReady ? 1 : 0.5)
        }
        .disabled(!isReady)
        .accessibilityLabel("Take photo")
    }

    private var flip: some View {
        Button { camera.flip() } label: {
            Image(systemName: "arrow.triangle.2.circlepath.camera")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Color.white.opacity(0.08)))
        }
        .disabled(!camera.hasFrontCamera)
        .opacity(camera.hasFrontCamera ? 1 : 0.3)
        .accessibilityLabel("Switch between front and back")
    }

    private var latest: some View {
        Group {
            if let record = gallery.records.first {
                ThumbnailView(record: record)
            } else {
                Image(systemName: "photo.on.rectangle")
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.white.opacity(0.08))
            }
        }
        .frame(width: 52, height: 52)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

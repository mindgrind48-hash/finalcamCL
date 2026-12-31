import FinalCamCore
import SwiftUI

struct TopBar: View {
    let open: (CameraScreen.Panel) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Spacer()
            item("info.circle", "Help", .help)
            item("stethoscope", "Diagnostics", .diagnostics)
            item("gearshape", "Settings", .settings)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }

    private func item(_ icon: String, _ label: String, _ panel: CameraScreen.Panel) -> some View {
        Button { open(panel) } label: {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(label)
    }
}

struct StatusStrip: View {
    @EnvironmentObject private var camera: CameraModel

    var body: some View {
        HStack(spacing: 6) {
            if let size = camera.photoSize {
                Text("\(Int(size.megapixels)) MP HEIF")
            }
            Spacer()
            if camera.isCapturing {
                ProgressView().controlSize(.mini)
            }
            Text(camera.message)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .frame(height: 28)
    }
}

struct LensBar: View {
    @EnvironmentObject private var camera: CameraModel

    var body: some View {
        HStack(spacing: 14) {
            ForEach(camera.plan.stops()) { stop in
                lensButton(stop)
            }
        }
        .frame(height: 52)
    }

    private func lensButton(_ stop: LensStop) -> some View {
        let isActive = stop.isAvailable && camera.plan.activeStop(for: camera.zoom) == stop.id
        return Button { camera.select(stop) } label: {
            VStack(spacing: 0) {
                Text(isActive ? ZoomLabel.text(camera.zoom) : stop.label)
                    .font(.footnote.weight(.semibold).monospacedDigit())
                if stop.source == .digital {
                    Text("digital").font(.system(size: 8))
                }
            }
            .foregroundStyle(isActive ? Color.yellow : Color.white)
            .frame(width: 46, height: 46)
            .background(Circle().fill(Color.white.opacity(isActive ? 0.18 : 0.08)))
        }
        .disabled(!stop.isAvailable)
        .opacity(stop.isAvailable ? 1 : 0.3)
        .accessibilityLabel("\(stop.label) lens")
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
            // The front camera flip arrives in phase 2.
            Color.clear.frame(width: 52, height: 52)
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

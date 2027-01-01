import FinalCamCore
import SwiftUI

/// Flash, resolution, shape and the FX drawer on the left; help and setup on the right.
struct TopBar: View {
    // Not private: that would also hide the initialiser other files use.
    @Binding var fxOpen: Bool
    let open: (CameraScreen.Panel) -> Void
    @EnvironmentObject var camera: CameraModel

    var body: some View {
        HStack(spacing: 6) {
            flashMenu
            resolutionMenu
            aspectMenu
            Button { fxOpen.toggle() } label: { chip("FX", colour: fxOpen ? .yellow : .white) }
                .accessibilityLabel("Torch and mirroring")
            Spacer(minLength: 0)
            item("info.circle", "Help", .help)
            item("stethoscope", "Diagnostics", .diagnostics)
            item("gearshape", "Settings", .settings)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }

    /// Faded when the camera in use has no flash.
    private var flashMenu: some View {
        Menu {
            Picker("Flash", selection: $camera.flash) {
                ForEach(FlashChoice.allCases) { choice in
                    Label(choice.label, systemImage: choice.icon).tag(choice)
                }
            }
        } label: {
            Image(systemName: camera.hasFlash ? camera.flash.icon : "bolt.slash")
                .font(.body)
                .foregroundStyle(camera.hasFlash && camera.flash != .off ? Color.yellow : Color.white)
                .frame(width: 40, height: 44)
        }
        .disabled(!camera.hasFlash)
        .opacity(camera.hasFlash ? 1 : 0.35)
        .accessibilityLabel("Flash \(camera.flash.label)")
    }

    private var resolutionMenu: some View {
        Menu {
            ForEach(camera.resolutionOptions) { option in
                Button { camera.megapixels = option.megapixels } label: {
                    if option.megapixels == camera.megapixels {
                        Label("\(option.megapixels) MP", systemImage: "checkmark")
                    } else {
                        Text("\(option.megapixels) MP")
                    }
                    if let why = reason(option.availability) {
                        Text(why)
                    }
                }
                .disabled(option.availability == .needsPhotoLibrary)
            }
        } label: {
            chip("\(camera.resolution?.megapixels ?? ResolutionPlan.standard) MP",
                 colour: camera.resolutionNote == nil ? .white : .orange)
        }
        .accessibilityLabel("Resolution")
    }

    private var aspectMenu: some View {
        Menu {
            Picker("Aspect ratio", selection: $camera.aspect) {
                ForEach(AspectRatio.allCases) { shape in
                    Text(shape.label).tag(shape)
                }
            }
        } label: {
            chip(camera.aspect.label, colour: .white)
        }
        .accessibilityLabel("Aspect ratio")
    }

    private func reason(_ availability: ResolutionOption.Availability) -> String? {
        switch availability {
        case .available: return nil
        case .needsNativeZoom: return "Only at the lens's own zoom"
        case .needsPhotoLibrary: return "iOS only makes it inside Apple Photos"
        }
    }

    private func chip(_ text: String, colour: Color) -> some View {
        Text(text)
            .font(.footnote.weight(.semibold).monospacedDigit())
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(colour)
            .padding(.horizontal, 8)
            .frame(minWidth: 40, minHeight: 28)
            .background(Capsule().fill(Color.white.opacity(0.1)))
            .frame(height: 44)
    }

    private func item(_ icon: String, _ label: String, _ panel: CameraScreen.Panel) -> some View {
        Button { open(panel) } label: {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 38, height: 44)
        }
        .accessibilityLabel(label)
    }
}

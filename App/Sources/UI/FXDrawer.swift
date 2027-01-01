import SwiftUI

/// Quick effects. It sits below the preview, never over it.
struct FXDrawer: View {
    @EnvironmentObject private var camera: CameraModel
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 14) {
                Toggle("Torch", isOn: torch)
                    .fixedSize()
                Slider(value: $camera.torchBrightness, in: 0.1...1)
                    .accessibilityLabel("Torch brightness")
            }
            .disabled(!camera.hasTorch)
            .opacity(camera.hasTorch ? 1 : 0.35)
            Toggle("Mirror front selfies", isOn: $settings.mirrorFront)
        }
        .font(.footnote)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    private var torch: Binding<Bool> {
        Binding(get: { camera.isTorchOn }, set: { camera.setTorch($0) })
    }
}

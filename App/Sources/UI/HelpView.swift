import SwiftUI

/// Plain-English notes for every control that is not obvious.
struct HelpView: View {
    private struct Topic: Identifiable {
        let icon: String
        let title: String
        let text: String
        var id: String { title }
    }

    @Environment(\.dismiss) private var dismiss

    private let topics = [
        Topic(icon: "camera.aperture", title: "Lens buttons",
              text: "0.5×, 1× and 4× each use their own rear camera, and Front uses the selfie camera. The yellow button is the one in use and shows the zoom. A faded button means this iPhone has no such camera."),
        Topic(icon: "crop", title: "8×",
              text: "The centre of the 4× camera's sensor at 12 MP, not a fourth lens. If iOS cannot do that without enlarging pixels, the button says digital."),
        Topic(icon: "arrow.up.left.and.arrow.down.right", title: "Pinch to zoom",
              text: "Pinch on the viewfinder. Between two buttons the picture is cropped from the wider camera. Passing 1× or 4× changes camera, so the view blurs for a moment. On the front camera zooming only enlarges."),
        Topic(icon: "viewfinder", title: "Tap to focus",
              text: "Tap the picture to focus and set brightness on that spot. It goes back to automatic when the scene changes. A ring marked AE means this camera can set brightness there but cannot move focus."),
        Topic(icon: "arrow.triangle.2.circlepath.camera", title: "Switch front and back",
              text: "The button beside the shutter. Going back returns to the rear lens and zoom you were using."),
        Topic(icon: "bolt.fill", title: "Flash",
              text: "Off, Auto or On. It is faded when the camera in use has none."),
        Topic(icon: "square.grid.3x3", title: "Resolution",
              text: "12 MP for everyday shots. 48 MP needs a rear lens at its own zoom (exactly 0.5×, 1× or 4×) and makes much larger files. 24 MP is faded because iOS only finishes it inside Apple Photos, which FinalCam does not use. Orange means your choice cannot be used right now, and the line under the picture says why."),
        Topic(icon: "aspectratio", title: "Aspect ratio",
              text: "Auto keeps the camera's own 3:4 frame. The preview shows exactly what will be kept. The whole frame is still stored with the photo, so nothing is lost."),
        Topic(icon: "slider.horizontal.3", title: "FX",
              text: "Torch is a steady light from the rear LED, with its brightness. It goes off when you leave the camera. Mirror front selfies saves them the way the preview looks; off saves them the way others see you."),
        Topic(icon: "text.alignleft", title: "Line under the viewfinder",
              text: "What the next shot will be on the left: resolution, format and saved size. What happened to your last shot on the right."),
        Topic(icon: "photo.on.rectangle", title: "Gallery",
              text: "Photos are kept privately inside FinalCam. They are not added to Apple Photos yet. Deleting the app deletes them."),
        Topic(icon: "stethoscope", title: "Diagnostics",
              text: "What your cameras can do and what the app has done. The shared report has no location and no photos."),
        Topic(icon: "gearshape", title: "Settings",
              text: "Choose the lens, resolution and aspect ratio FinalCam opens with, mirror front selfies, and turn event logging on or off.")
    ]

    var body: some View {
        NavigationStack {
            List(topics) { topic in
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(topic.title).font(.headline)
                        Text(topic.text).font(.subheadline).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: topic.icon)
                }
            }
            .navigationTitle("Help")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

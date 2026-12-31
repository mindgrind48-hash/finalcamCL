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
              text: "0.5×, 1× and 4× each use their own rear camera. The yellow button shows the current zoom. A faded button means this iPhone has no such camera."),
        Topic(icon: "crop", title: "8×",
              text: "The centre of the 4× camera's sensor at 12 MP, not a fourth lens. If iOS cannot do that without enlarging pixels, the button says digital."),
        Topic(icon: "arrow.up.left.and.arrow.down.right", title: "Pinch to zoom",
              text: "Pinch on the viewfinder. Between two buttons the picture is cropped from the wider camera. Passing 1× or 4× changes camera, so the view blurs for a moment."),
        Topic(icon: "text.alignleft", title: "Line under the viewfinder",
              text: "Photo size and format on the left. What happened to your last shot on the right."),
        Topic(icon: "photo.on.rectangle", title: "Gallery",
              text: "Photos are kept privately inside FinalCam. They are not added to Apple Photos yet. Deleting the app deletes them."),
        Topic(icon: "stethoscope", title: "Diagnostics",
              text: "What your cameras can do and what the app has done. The shared report has no location and no photos."),
        Topic(icon: "gearshape", title: "Settings",
              text: "Choose the lens FinalCam opens with, and turn event logging on or off.")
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

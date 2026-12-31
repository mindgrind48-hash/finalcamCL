import FinalCamCore
import SwiftUI
import UIKit

struct PhotoViewer: View {
    let record: CaptureRecord
    @EnvironmentObject var gallery: GalleryModel
    @Environment(\.dismiss) var dismiss
    @State var image: UIImage?
    @State var confirmDelete = false

    var body: some View {
        VStack(spacing: 8) {
            ZoomableImage(image: image)
                .overlay {
                    if image == nil { ProgressView() }
                }
            Text(details)
                .font(.caption.monospacedDigit())
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Delete")
            }
        }
        .confirmationDialog("Delete this photo?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                gallery.delete(record)
                dismiss()
            }
        } message: {
            Text("The original is removed from FinalCam. This cannot be undone.")
        }
        .task(id: record.id) { image = await gallery.fullImage(for: record) }
    }

    private var details: String {
        let bytes = ByteCountFormatter.string(fromByteCount: Int64(record.byteCount), countStyle: .file)
        let date = record.capturedAt.formatted(date: .abbreviated, time: .standard)
        return "\(record.size.label) · \(ZoomLabel.text(record.zoom)) · HEIF \(bytes)\n\(date)"
    }
}

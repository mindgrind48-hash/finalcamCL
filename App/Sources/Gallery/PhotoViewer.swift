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
            ZoomableImage(image: image, crop: unitCrop)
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

    /// The chosen shape as fractions of the stored photo.
    private var unitCrop: CGRect {
        let full = record.size
        guard full.width > 0, full.height > 0 else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        let crop = record.crop
        return CGRect(x: Double(crop.x) / Double(full.width),
                      y: Double(crop.y) / Double(full.height),
                      width: Double(crop.width) / Double(full.width),
                      height: Double(crop.height) / Double(full.height))
    }

    private var details: String {
        let bytes = ByteCountFormatter.string(fromByteCount: Int64(record.byteCount), countStyle: .file)
        let date = record.capturedAt.formatted(date: .abbreviated, time: .standard)
        var size = record.crop.size.label
        if let shape = record.aspect, record.crop.size != record.size {
            size += " (\(shape.label) of \(record.size.label))"
        }
        let lens = record.lens == .front ? "front" : ZoomLabel.text(record.zoom)
        return "\(size) · \(lens) · HEIF \(bytes)\n\(date)"
    }
}

import FinalCamCore
import SwiftUI
import UIKit

struct GalleryView: View {
    @EnvironmentObject private var gallery: GalleryModel
    @Environment(\.dismiss) private var dismiss
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(gallery.records) { record in
                        NavigationLink {
                            PhotoViewer(record: record)
                        } label: {
                            ThumbnailView(record: record)
                                .aspectRatio(1, contentMode: .fit)
                                .contentShape(Rectangle())
                        }
                    }
                }
            }
            .overlay {
                if gallery.records.isEmpty {
                    ContentUnavailableView("No photos yet", systemImage: "photo.on.rectangle")
                }
            }
            .navigationTitle("Gallery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

struct ThumbnailView: View {
    let record: CaptureRecord
    @EnvironmentObject var gallery: GalleryModel
    @State var image: UIImage?

    var body: some View {
        Color(white: 0.12)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .task(id: record.id) { image = await gallery.thumbnail(for: record) }
    }
}

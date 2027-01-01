import Combine
import FinalCamCore
import UIKit

@MainActor
final class GalleryModel: ObservableObject {
    @Published private(set) var records: [CaptureRecord] = []

    private let vault: Vault
    private let log: EventLog
    private let thumbnails = NSCache<NSString, UIImage>()

    init(vault: Vault, log: EventLog) {
        self.vault = vault
        self.log = log
        reload()
    }

    func reload() {
        records = vault.records()
    }

    func delete(_ record: CaptureRecord) {
        do {
            try vault.delete(id: record.id)
            log.info("Deleted a photo")
        } catch {
            log.error("Could not delete: \(error.localizedDescription)")
        }
        reload()
    }

    func thumbnail(for record: CaptureRecord) async -> UIImage? {
        let key = record.id as NSString
        if let cached = thumbnails.object(forKey: key) { return cached }
        let url = vault.photoURL(record)
        let shape = record.aspect ?? .auto
        let image = await Task.detached(priority: .userInitiated) {
            ImageFile.thumbnail(at: url, maxPixel: 440, shape: shape)
        }.value
        if let image { thumbnails.setObject(image, forKey: key) }
        return image
    }

    func fullImage(for record: CaptureRecord) async -> UIImage? {
        let url = vault.photoURL(record)
        return await Task.detached(priority: .userInitiated) {
            ImageFile.fullImage(at: url)
        }.value
    }
}

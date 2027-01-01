import Foundation

/// What is remembered about one shot, stored next to its untouched original.
public struct CaptureRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var capturedAt: Date
    public var fileName: String
    public var size: PixelSize
    public var byteCount: Int
    public var lens: LensKind
    public var zoom: Double
    public var appBuild: String
    /// The shape chosen when shooting. The original keeps the whole frame; this says which
    /// centred part to show. Nil means all of it, as in every shot made before phase 2.
    public var aspect: AspectRatio?

    public init(id: String, capturedAt: Date, fileName: String, size: PixelSize,
                byteCount: Int, lens: LensKind, zoom: Double, appBuild: String,
                aspect: AspectRatio? = nil) {
        self.id = id
        self.capturedAt = capturedAt
        self.fileName = fileName
        self.size = size
        self.byteCount = byteCount
        self.lens = lens
        self.zoom = zoom
        self.appBuild = appBuild
        self.aspect = aspect
    }

    /// The part of the stored photo that is shown.
    public var crop: CropRect { (aspect ?? .auto).crop(in: size) }

    /// A folder name that sorts by time and that two shots cannot share.
    public static func makeID(date: Date, suffix: String = String(UUID().uuidString.prefix(6))) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter.string(from: date) + "-" + suffix
    }
}

public enum VaultError: Error, Equatable {
    case alreadyExists
    case invalidName
}

/// The private photo store: one folder per shot. Nothing in it is ever overwritten.
public final class Vault: @unchecked Sendable {
    public let root: URL
    private static let recordName = "record.json"
    private var files: FileManager { .default }

    public init(root: URL) {
        self.root = root
    }

    public func add(_ photo: Data, as record: CaptureRecord) throws {
        try Self.check(record.id)
        try Self.check(record.fileName)
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        let destination = folder(record.id)
        guard !files.fileExists(atPath: destination.path) else { throw VaultError.alreadyExists }

        // Build the folder out of sight and move it into place, so a shot is whole or absent.
        let staging = root.appendingPathComponent(".staging-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: staging) }
        try photo.write(to: staging.appendingPathComponent(record.fileName))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        try encoder.encode(record).write(to: staging.appendingPathComponent(Self.recordName))
        try files.moveItem(at: staging, to: destination)
    }

    /// Every readable capture, newest first.
    public func records() -> [CaptureRecord] {
        let names = (try? files.contentsOfDirectory(atPath: root.path)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return names
            .filter { !$0.hasPrefix(".") }
            .compactMap { name -> CaptureRecord? in
                let url = folder(name).appendingPathComponent(Self.recordName)
                guard let data = try? Data(contentsOf: url) else { return nil }
                return try? decoder.decode(CaptureRecord.self, from: data)
            }
            .sorted { $0.capturedAt > $1.capturedAt }
    }

    public func photoURL(_ record: CaptureRecord) -> URL {
        folder(record.id).appendingPathComponent(record.fileName)
    }

    public func delete(id: String) throws {
        try Self.check(id)
        try files.removeItem(at: folder(id))
    }

    private func folder(_ id: String) -> URL {
        root.appendingPathComponent(id, isDirectory: true)
    }

    private static func check(_ name: String) throws {
        guard !name.isEmpty, !name.hasPrefix("."), !name.contains("/") else { throw VaultError.invalidName }
    }
}

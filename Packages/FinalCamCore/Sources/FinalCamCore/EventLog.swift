import Foundation

/// A small persistent log shown on the diagnostics screen. It holds no location or image data.
public final class EventLog: @unchecked Sendable {
    public enum Level: String, Codable, Sendable {
        case info, error
    }

    public struct Entry: Codable, Equatable, Identifiable, Sendable {
        public var id: UUID
        public var date: Date
        public var level: Level
        public var message: String
    }

    private let lock = NSLock()
    private var stored: [Entry] = []
    private var recordsInfo = true
    private let capacity: Int
    private let fileURL: URL?

    public init(capacity: Int = 300, fileURL: URL? = nil) {
        self.capacity = capacity
        self.fileURL = fileURL
        if let fileURL, let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode([Entry].self, from: data) {
            stored = Array(saved.suffix(capacity))
        }
    }

    /// Turning this off stops ordinary events. Errors are always kept.
    public var infoEnabled: Bool {
        get { lock.withLock { recordsInfo } }
        set { lock.withLock { recordsInfo = newValue } }
    }

    public var entries: [Entry] {
        lock.withLock { stored }
    }

    public func info(_ message: String) {
        append(message, level: .info)
    }

    public func error(_ message: String) {
        append(message, level: .error)
    }

    public func clear() {
        lock.withLock {
            stored.removeAll()
            save()
        }
    }

    private func append(_ message: String, level: Level) {
        lock.withLock {
            guard level == .error || recordsInfo else { return }
            stored.append(Entry(id: UUID(), date: Date(), level: level, message: message))
            if stored.count > capacity { stored.removeFirst(stored.count - capacity) }
            save()
        }
    }

    /// Call only while holding the lock.
    private func save() {
        guard let fileURL, let data = try? JSONEncoder().encode(stored) else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}

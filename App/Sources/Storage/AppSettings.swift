import Combine
import FinalCamCore
import Foundation

/// Preferences that survive restarts.
@MainActor
final class AppSettings: ObservableObject {
    private enum Key {
        static let startStop = "startStop"
        static let logging = "loggingEnabled"
        static let lastZoom = "lastZoom"
    }

    private let defaults: UserDefaults

    /// The lens button to open with. Nil means the last zoom used.
    @Published var startStop: LensStop.ID? {
        didSet { defaults.set(startStop?.rawValue, forKey: Key.startStop) }
    }

    @Published var loggingEnabled: Bool {
        didSet { defaults.set(loggingEnabled, forKey: Key.logging) }
    }

    var lastZoom: Double {
        get { defaults.object(forKey: Key.lastZoom) as? Double ?? 1 }
        set { defaults.set(newValue, forKey: Key.lastZoom) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        startStop = defaults.string(forKey: Key.startStop).flatMap { LensStop.ID(rawValue: $0) }
        loggingEnabled = defaults.object(forKey: Key.logging) as? Bool ?? true
    }
}

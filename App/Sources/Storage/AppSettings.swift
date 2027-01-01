import Combine
import FinalCamCore
import Foundation

/// Preferences that survive restarts.
@MainActor
final class AppSettings: ObservableObject {
    private enum Key {
        static let startStop = "startStop"
        static let startAspect = "startAspect"
        static let startMegapixels = "startMegapixels"
        static let mirrorFront = "mirrorFront"
        static let logging = "loggingEnabled"
        static let lastZoom = "lastZoom"
        static let lastWasFront = "lastWasFront"
        static let lastAspect = "lastAspect"
        static let lastMegapixels = "lastMegapixels"
        static let flash = "flash"
        static let torchBrightness = "torchBrightness"
    }

    private let defaults: UserDefaults

    /// The lens button to open with. Nil means the camera and zoom used last.
    @Published var startStop: LensStop.ID? {
        didSet { defaults.set(startStop?.rawValue, forKey: Key.startStop) }
    }

    /// Nil means the shape used last.
    @Published var startAspect: AspectRatio? {
        didSet { defaults.set(startAspect?.rawValue, forKey: Key.startAspect) }
    }

    /// Nil means the resolution used last.
    @Published var startMegapixels: Int? {
        didSet { defaults.set(startMegapixels, forKey: Key.startMegapixels) }
    }

    @Published var mirrorFront: Bool {
        didSet { defaults.set(mirrorFront, forKey: Key.mirrorFront) }
    }

    @Published var loggingEnabled: Bool {
        didSet { defaults.set(loggingEnabled, forKey: Key.logging) }
    }

    var lastZoom: Double {
        get { defaults.object(forKey: Key.lastZoom) as? Double ?? 1 }
        set { defaults.set(newValue, forKey: Key.lastZoom) }
    }

    var lastWasFront: Bool {
        get { defaults.bool(forKey: Key.lastWasFront) }
        set { defaults.set(newValue, forKey: Key.lastWasFront) }
    }

    var lastAspect: AspectRatio {
        get { defaults.string(forKey: Key.lastAspect).flatMap { AspectRatio(rawValue: $0) } ?? .auto }
        set { defaults.set(newValue.rawValue, forKey: Key.lastAspect) }
    }

    var lastMegapixels: Int {
        get { defaults.object(forKey: Key.lastMegapixels) as? Int ?? ResolutionPlan.standard }
        set { defaults.set(newValue, forKey: Key.lastMegapixels) }
    }

    var flash: FlashChoice {
        get { defaults.string(forKey: Key.flash).flatMap { FlashChoice(rawValue: $0) } ?? .off }
        set { defaults.set(newValue.rawValue, forKey: Key.flash) }
    }

    var torchBrightness: Double {
        get { defaults.object(forKey: Key.torchBrightness) as? Double ?? 0.5 }
        set { defaults.set(newValue, forKey: Key.torchBrightness) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        startStop = defaults.string(forKey: Key.startStop).flatMap { LensStop.ID(rawValue: $0) }
        startAspect = defaults.string(forKey: Key.startAspect).flatMap { AspectRatio(rawValue: $0) }
        startMegapixels = defaults.object(forKey: Key.startMegapixels) as? Int
        mirrorFront = defaults.bool(forKey: Key.mirrorFront)
        loggingEnabled = defaults.object(forKey: Key.logging) as? Bool ?? true
    }
}

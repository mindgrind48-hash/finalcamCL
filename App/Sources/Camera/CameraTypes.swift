import AVFoundation
import FinalCamCore
import Foundation

enum CameraError: LocalizedError {
    case noCamera, cannotAddInput, cannotAddOutput, heifUnavailable, notReady, noPhotoData

    var errorDescription: String? {
        switch self {
        case .noCamera: return "No camera was found."
        case .cannotAddInput: return "iOS would not open that camera."
        case .cannotAddOutput: return "iOS would not set up photo capture."
        case .heifUnavailable: return "HEIF capture is not available on this camera."
        case .notReady: return "The camera is not ready."
        case .noPhotoData: return "The camera returned no photo."
        }
    }
}

enum CameraFacing: Sendable {
    case back, front
}

enum FlashChoice: String, CaseIterable, Identifiable, Sendable {
    case off, auto, on

    var id: String { rawValue }

    var label: String {
        switch self {
        case .off: return "Off"
        case .auto: return "Auto"
        case .on: return "On"
        }
    }

    var icon: String {
        switch self {
        case .off: return "bolt.slash.fill"
        case .auto: return "bolt.badge.a.fill"
        case .on: return "bolt.fill"
        }
    }

    var mode: AVCaptureDevice.FlashMode {
        switch self {
        case .off: return .off
        case .auto: return .auto
        case .on: return .on
        }
    }
}

/// What the screen needs to know after the camera changes.
struct CameraState: Sendable {
    var facing: CameraFacing
    var lens: LensKind
    /// Relative to the main camera, as on the lens buttons.
    var zoom: Double
    /// The crop on the camera in use; 1 is the whole lens.
    var deviceZoom: Double
    /// The rear lenses, for the buttons.
    var rearPlan: LensPlan
    /// The camera in use, for pinching.
    var activePlan: LensPlan
    var sizes: [PixelSize]
    var hasFrontCamera: Bool
    var hasFlash: Bool
    var hasTorch: Bool
    /// Nil while the torch is off.
    var torchLevel: Float?
    var tapFocuses: Bool
    var tapExposes: Bool
}

/// How the next photo should be taken.
struct CaptureRequest: Sendable {
    var size: PixelSize?
    var flash: FlashChoice
    var mirrorFront: Bool
}

struct CapturedPhoto: Sendable {
    var data: Data
    var lens: LensKind
    var zoom: Double
    var flashFired: Bool
}

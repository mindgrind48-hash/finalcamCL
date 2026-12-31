import FinalCamCore
import Foundation

enum CameraError: LocalizedError {
    case noCamera, cannotAddInput, cannotAddOutput, heifUnavailable, notReady, noPhotoData

    var errorDescription: String? {
        switch self {
        case .noCamera: return "No rear camera was found."
        case .cannotAddInput: return "iOS would not open that camera."
        case .cannotAddOutput: return "iOS would not set up photo capture."
        case .heifUnavailable: return "HEIF capture is not available on this camera."
        case .notReady: return "The camera is not ready."
        case .noPhotoData: return "The camera returned no photo."
        }
    }
}

/// What the screen needs to know after the camera changes.
struct CameraState: Sendable {
    var lens: LensKind
    var zoom: Double
    var plan: LensPlan
    var photoSize: PixelSize
}

struct CapturedPhoto: Sendable {
    var data: Data
    var lens: LensKind
    var zoom: Double
}

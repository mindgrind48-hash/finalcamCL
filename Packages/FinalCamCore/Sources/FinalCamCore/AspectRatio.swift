import Foundation

/// A rectangle in photo pixels.
public struct CropRect: Equatable, Sendable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var size: PixelSize { PixelSize(width: width, height: height) }
}

/// The shape of a picture, as width to height on the portrait camera screen.
public enum AspectRatio: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto, square, portrait3x4, landscape4x3, portrait9x16, landscape16x9

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .auto: return "Auto"
        case .square: return "1:1"
        case .portrait3x4: return "3:4"
        case .landscape4x3: return "4:3"
        case .portrait9x16: return "9:16"
        case .landscape16x9: return "16:9"
        }
    }

    /// Width over height on screen. Nil keeps the camera's own shape.
    public var screenRatio: Double? {
        switch self {
        case .auto: return nil
        case .square: return 1
        case .portrait3x4: return 3.0 / 4.0
        case .landscape4x3: return 4.0 / 3.0
        case .portrait9x16: return 9.0 / 16.0
        case .landscape16x9: return 16.0 / 9.0
        }
    }

    /// The centred part of a photo that has this shape. `photo` is the size as displayed.
    ///
    /// A photo wider than it is tall was taken with the phone on its side. The screen's
    /// width then runs along the photo's height, so the ratio turns with it.
    public func crop(in photo: PixelSize) -> CropRect {
        let full = CropRect(x: 0, y: 0, width: photo.width, height: photo.height)
        guard let screen = screenRatio, photo.width > 0, photo.height > 0 else { return full }
        let wanted = photo.width > photo.height ? 1 / screen : screen
        if Double(photo.width) / Double(photo.height) > wanted {
            let width = min(photo.width, Int((Double(photo.height) * wanted).rounded()))
            return CropRect(x: (photo.width - width) / 2, y: 0, width: width, height: photo.height)
        }
        let height = min(photo.height, Int((Double(photo.width) / wanted).rounded()))
        return CropRect(x: 0, y: (photo.height - height) / 2, width: photo.width, height: height)
    }
}

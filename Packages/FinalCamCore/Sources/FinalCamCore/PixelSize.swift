import Foundation

public struct PixelSize: Codable, Equatable, Sendable {
    public var width: Int
    public var height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    public var megapixels: Double { Double(width * height) / 1_000_000 }
    public var label: String { "\(width)×\(height)" }

    /// The size nearest to `megapixels`, or nil for an empty list.
    public static func closest(to megapixels: Double, in sizes: [PixelSize]) -> PixelSize? {
        sizes.min { abs($0.megapixels - megapixels) < abs($1.megapixels - megapixels) }
    }

    /// The size as shown once the EXIF orientation is applied (5 to 8 turn it on its side).
    public func oriented(exifOrientation: Int) -> PixelSize {
        (5...8).contains(exifOrientation) ? PixelSize(width: height, height: width) : self
    }
}

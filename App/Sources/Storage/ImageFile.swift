import FinalCamCore
import ImageIO
import UIKit

/// Reads saved photos without changing them.
enum ImageFile {
    /// Pixel size as displayed, with the EXIF orientation applied.
    static func orientedSize(of data: Data) -> PixelSize? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
        return PixelSize(width: width, height: height).oriented(exifOrientation: orientation)
    }

    /// A small copy showing the same part of the photo as the shape chosen when shooting.
    static func thumbnail(at url: URL, maxPixel: Int, shape: AspectRatio) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let crop = shape.crop(in: PixelSize(width: image.width, height: image.height))
        let area = CGRect(x: crop.x, y: crop.y, width: crop.width, height: crop.height)
        return UIImage(cgImage: image.cropping(to: area) ?? image)
    }

    /// The whole photo, keeping its HDR gain map so the viewer matches the file.
    static func fullImage(at url: URL) -> UIImage? {
        var configuration = UIImageReader.Configuration()
        configuration.prefersHighDynamicRange = true
        return UIImageReader(configuration: configuration).image(contentsOf: url)
    }
}

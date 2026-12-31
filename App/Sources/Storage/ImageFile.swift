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

    static func thumbnail(at url: URL, maxPixel: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// The whole photo, keeping its HDR gain map so the viewer matches the file.
    static func fullImage(at url: URL) -> UIImage? {
        var configuration = UIImageReader.Configuration()
        configuration.prefersHighDynamicRange = true
        return UIImageReader(configuration: configuration).image(contentsOf: url)
    }
}

import Foundation

/// A photo resolution the active camera advertises, and whether it can be used now.
public struct ResolutionOption: Equatable, Identifiable, Sendable {
    public enum Availability: Equatable, Sendable {
        case available
        /// Above 12 MP the lens must be at its own zoom, with no cropping.
        case needsNativeZoom
        /// iOS finishes this size only inside Apple Photos, which FinalCam does not use.
        case needsPhotoLibrary
    }

    /// The name on the button, such as 12 or 48.
    public var megapixels: Int
    public var size: PixelSize
    public var availability: Availability

    public var id: Int { megapixels }
}

public enum ResolutionPlan {
    public static let standard = 12
    private static let names = [12, 18, 24, 48]

    /// The usual name of a photo size. 8064×6048 is 48.8 million pixels and is called 48.
    public static func name(of size: PixelSize) -> Int {
        let near = names.first { abs(size.megapixels - Double($0)) <= Double($0) * 0.04 }
        return near ?? Int(size.megapixels.rounded())
    }

    /// One entry for each size from 12 MP up, smallest first.
    public static func options(sizes: [PixelSize], deviceZoom: Double) -> [ResolutionOption] {
        let usual = sizes.filter { name(of: $0) >= standard }
        // A camera with nothing that large still has to offer its best.
        let pool = usual.isEmpty ? Array(sizes.sorted { $0.megapixels < $1.megapixels }.suffix(1)) : usual
        var byName: [Int: PixelSize] = [:]
        for size in pool.sorted(by: { $0.megapixels < $1.megapixels }) {
            byName[name(of: size)] = size
        }
        return byName.sorted { $0.key < $1.key }.map { entry in
            ResolutionOption(megapixels: entry.key, size: entry.value,
                             availability: availability(entry.key, deviceZoom: deviceZoom))
        }
    }

    /// What to shoot with: the wanted size if it works now, otherwise the smallest that does.
    public static func effective(wanted: Int, options: [ResolutionOption]) -> ResolutionOption? {
        let usable = options.filter { $0.availability == .available }
        return usable.first { $0.megapixels == wanted } ?? usable.first
    }

    private static func availability(_ megapixels: Int, deviceZoom: Double) -> ResolutionOption.Availability {
        if megapixels == 24 { return .needsPhotoLibrary }
        if megapixels > standard, deviceZoom > 1.01 { return .needsNativeZoom }
        return .available
    }
}

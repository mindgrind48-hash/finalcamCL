import Foundation

/// The cameras FinalCam can drive.
public enum LensKind: String, Codable, CaseIterable, Sendable {
    case ultraWide, wide, telephoto, front

    /// Used only when iOS does not report how the sensors relate to each other.
    public var nominalZoom: Double {
        switch self {
        case .ultraWide: return 0.5
        case .wide, .front: return 1
        case .telephoto: return 4
        }
    }
}

/// A rear sensor as found on this device.
public struct PhysicalLens: Equatable, Sendable {
    public var kind: LensKind
    /// Zoom relative to the main camera, for example 0.5, 1 or 4.
    public var baseZoom: Double
    /// Largest `videoZoomFactor` the photo format accepts.
    public var maxDeviceZoom: Double
    /// Device zoom factors that crop the sensor without upscaling.
    public var nativeCropFactors: [Double]

    public init(kind: LensKind, baseZoom: Double, maxDeviceZoom: Double, nativeCropFactors: [Double] = []) {
        self.kind = kind
        self.baseZoom = baseZoom
        self.maxDeviceZoom = maxDeviceZoom
        self.nativeCropFactors = nativeCropFactors
    }
}

/// What to ask the hardware for to reach a zoom level.
public struct ZoomTarget: Equatable, Sendable {
    public var lens: LensKind
    public var deviceZoom: Double
    public var displayZoom: Double

    public init(lens: LensKind, deviceZoom: Double, displayZoom: Double) {
        self.lens = lens
        self.deviceZoom = deviceZoom
        self.displayZoom = displayZoom
    }
}

/// One of the buttons under the viewfinder.
public struct LensStop: Equatable, Identifiable, Sendable {
    public enum ID: String, Codable, CaseIterable, Sendable {
        case ultraWide, main, tele, teleCrop, front
    }

    public enum Source: Equatable, Sendable {
        /// A whole sensor behind its own lens.
        case optical
        /// A centre crop that still maps one sensor pixel to one output pixel.
        case sensorCrop
        /// Upscaled.
        case digital
        /// This device has no such camera.
        case unavailable
    }

    public var id: ID
    public var zoom: Double
    public var source: Source

    public init(id: ID, zoom: Double, source: Source) {
        self.id = id
        self.zoom = zoom
        self.source = source
    }

    public var isAvailable: Bool { source != .unavailable }
    public var label: String { ZoomLabel.text(zoom) }
}

public enum ZoomLabel {
    public static func text(_ zoom: Double) -> String {
        if zoom >= 10 { return "\(Int(zoom.rounded()))×" }
        let tenths = (zoom * 10).rounded() / 10
        if tenths == tenths.rounded() { return "\(Int(tenths))×" }
        return String(format: "%.1f", tenths) + "×"
    }
}

/// Maps a zoom level to a camera and a crop.
public struct LensPlan: Equatable, Sendable {
    public static let maxDeviceZoomPerLens = 10.0
    public static let pinchUpMargin = 1.05
    /// The 8× button is this crop of the telephoto.
    public static let teleCropFactor = 2.0
    /// The front camera zooms only by enlarging, so it stops earlier than the rear ones.
    public static let maxFrontZoom = 4.0

    public let lenses: [PhysicalLens]

    public init(lenses: [PhysicalLens]) {
        self.lenses = lenses.sorted { $0.baseZoom < $1.baseZoom }
    }

    /// The front camera is a plan of its own; the four rear buttons never include it.
    public static func front(maxDeviceZoom: Double) -> LensPlan {
        LensPlan(lenses: [PhysicalLens(kind: .front, baseZoom: 1,
                                       maxDeviceZoom: min(maxDeviceZoom, maxFrontZoom))])
    }

    public var minZoom: Double { lenses.first?.baseZoom ?? 1 }

    public var maxZoom: Double {
        guard let longest = lenses.last else { return 1 }
        return longest.baseZoom * deviceLimit(longest)
    }

    public func clamp(_ zoom: Double) -> Double {
        min(max(zoom, minZoom), maxZoom)
    }

    /// For a tapped button or a restored setting: the longest sensor that reaches `zoom`.
    public func target(for zoom: Double) -> ZoomTarget? {
        let wanted = clamp(zoom)
        let lens = lenses.last { $0.baseZoom <= wanted + 0.001 }
        return target(wanted, on: lens ?? lenses.first)
    }

    /// While pinching: stays on the current sensor until a longer one is clearly reached,
    /// so a finger resting on a boundary does not flip between two cameras.
    public func pinchTarget(for zoom: Double, current: LensKind) -> ZoomTarget? {
        guard let now = lenses.first(where: { $0.kind == current }) else { return target(for: zoom) }
        let wanted = clamp(zoom)
        let lens = lenses.last { candidate in
            let margin = candidate.baseZoom > now.baseZoom ? Self.pinchUpMargin : 1
            return candidate.baseZoom * margin <= wanted + 0.001
        }
        return target(wanted, on: lens ?? lenses.first)
    }

    /// Always four buttons; a camera the device lacks is marked unavailable, never faked.
    public func stops() -> [LensStop] {
        func whole(_ id: LensStop.ID, _ kind: LensKind) -> LensStop {
            let lens = lenses.first { $0.kind == kind }
            return LensStop(id: id, zoom: lens?.baseZoom ?? kind.nominalZoom,
                            source: lens == nil ? .unavailable : .optical)
        }
        let tele = lenses.first { $0.kind == .telephoto }
        let cropSource: LensStop.Source
        if let tele {
            let native = tele.nativeCropFactors.contains { abs($0 - Self.teleCropFactor) < 0.01 }
            cropSource = native ? .sensorCrop : .digital
        } else {
            cropSource = .unavailable
        }
        let cropZoom = (tele?.baseZoom ?? LensKind.telephoto.nominalZoom) * Self.teleCropFactor
        return [
            whole(.ultraWide, .ultraWide),
            whole(.main, .wide),
            whole(.tele, .telephoto),
            LensStop(id: .teleCrop, zoom: cropZoom, source: cropSource)
        ]
    }

    /// The button to highlight at a zoom level.
    public func activeStop(for zoom: Double) -> LensStop.ID? {
        let available = stops().filter(\.isAvailable)
        return (available.last { $0.zoom <= zoom + 0.001 } ?? available.first)?.id
    }

    /// The zoom to open with: the preferred button if this device has it, else the last zoom.
    public func startZoom(preferred: LensStop.ID?, last: Double) -> Double {
        let stop = stops().first { $0.id == preferred && $0.isAvailable }
        return clamp(stop?.zoom ?? last)
    }

    /// A copy with one lens's limits replaced by what its live format reports.
    public func updating(_ kind: LensKind, maxDeviceZoom: Double, nativeCropFactors: [Double]) -> LensPlan {
        LensPlan(lenses: lenses.map { lens in
            guard lens.kind == kind else { return lens }
            var copy = lens
            copy.maxDeviceZoom = maxDeviceZoom
            copy.nativeCropFactors = nativeCropFactors
            return copy
        })
    }

    /// Zoom of each constituent camera relative to the main one, worked out from what
    /// the virtual rear camera reports.
    public static func baseZooms(constituents: [LensKind],
                                 switchOverFactors: [Double],
                                 displayMultiplier: Double) -> [LensKind: Double] {
        var result: [LensKind: Double] = [:]
        for (index, kind) in constituents.enumerated() {
            if index == 0 {
                result[kind] = displayMultiplier
            } else if index - 1 < switchOverFactors.count {
                result[kind] = switchOverFactors[index - 1] * displayMultiplier
            }
        }
        return result
    }

    private func deviceLimit(_ lens: PhysicalLens) -> Double {
        max(1, min(lens.maxDeviceZoom, Self.maxDeviceZoomPerLens))
    }

    private func target(_ zoom: Double, on lens: PhysicalLens?) -> ZoomTarget? {
        guard let lens else { return nil }
        let device = min(max(zoom / lens.baseZoom, 1), deviceLimit(lens))
        return ZoomTarget(lens: lens.kind, deviceZoom: device, displayZoom: lens.baseZoom * device)
    }
}

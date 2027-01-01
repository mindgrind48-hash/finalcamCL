import AVFoundation
import FinalCamCore

/// The rear cameras on this device, found at runtime.
struct RearCameras {
    var devices: [LensKind: AVCaptureDevice]
    var plan: LensPlan

    static var none: RearCameras { RearCameras(devices: [:], plan: LensPlan(lenses: [])) }
}

extension LensKind {
    init?(deviceType: AVCaptureDevice.DeviceType) {
        switch deviceType {
        case .builtInUltraWideCamera: self = .ultraWide
        case .builtInWideAngleCamera: self = .wide
        case .builtInTelephotoCamera: self = .telephoto
        default: return nil
        }
    }
}

/// Physical cameras are driven one at a time, so a button always means the sensor it names,
/// and manual controls and Bayer RAW stay possible. A virtual camera is only asked how the
/// sensors relate to each other.
enum CameraDiscovery {
    static func rear() -> RearCameras {
        let physical = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTelephotoCamera],
            mediaType: .video,
            position: .back
        ).devices
        let zooms = baseZooms()
        var devices: [LensKind: AVCaptureDevice] = [:]
        var lenses: [PhysicalLens] = []
        for device in physical {
            guard let kind = LensKind(deviceType: device.deviceType), devices[kind] == nil else { continue }
            devices[kind] = device
            let format = bestPhotoFormat(device)
            lenses.append(PhysicalLens(
                kind: kind,
                baseZoom: zooms[kind] ?? kind.nominalZoom,
                maxDeviceZoom: Double(format?.videoMaxZoomFactor ?? 1),
                nativeCropFactors: format?.secondaryNativeResolutionZoomFactors.map { Double($0) } ?? []
            ))
        }
        return RearCameras(devices: devices, plan: LensPlan(lenses: lenses))
    }

    /// The selfie camera. iPhone 17 lists its square Center Stage sensor as an ultra wide.
    static func front() -> AVCaptureDevice? {
        let types: [AVCaptureDevice.DeviceType] = [
            .builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTrueDepthCamera
        ]
        return AVCaptureDevice.DiscoverySession(
            deviceTypes: types, mediaType: .video, position: .front
        ).devices.first
    }

    /// The format with the largest still photo, preferring those meant for high quality photos.
    static func bestPhotoFormat(_ device: AVCaptureDevice) -> AVCaptureDevice.Format? {
        let preferred = device.formats.filter { $0.isHighestPhotoQualitySupported }
        let formats = preferred.isEmpty ? device.formats : preferred
        return formats.max { largestPhotoArea($0) < largestPhotoArea($1) }
    }

    private static func largestPhotoArea(_ format: AVCaptureDevice.Format) -> Int {
        format.supportedMaxPhotoDimensions.map { Int($0.width) * Int($0.height) }.max() ?? 0
    }

    private static func baseZooms() -> [LensKind: Double] {
        let types: [AVCaptureDevice.DeviceType] = [
            .builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera
        ]
        for type in types {
            guard let virtual = AVCaptureDevice.default(type, for: .video, position: .back) else { continue }
            let kinds = virtual.constituentDevices.compactMap { LensKind(deviceType: $0.deviceType) }
            guard !kinds.isEmpty, kinds.count == virtual.constituentDevices.count else { continue }
            return LensPlan.baseZooms(
                constituents: kinds,
                switchOverFactors: virtual.virtualDeviceSwitchOverVideoZoomFactors.map { $0.doubleValue },
                displayMultiplier: Double(virtual.displayVideoZoomFactorMultiplier)
            )
        }
        return [:]
    }
}

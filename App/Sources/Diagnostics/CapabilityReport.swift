import AVFoundation
import FinalCamCore
import Foundation

struct CapabilitySection: Identifiable {
    let title: String
    let lines: [String]
    let id = UUID()
}

/// Facts read from the hardware at runtime. Nothing about where or what you shoot.
enum CapabilityReport {
    static func sections() -> [CapabilitySection] {
        let types: [AVCaptureDevice.DeviceType] = [
            .builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTelephotoCamera,
            .builtInDualCamera, .builtInDualWideCamera, .builtInTripleCamera,
            .builtInLiDARDepthCamera, .builtInTrueDepthCamera
        ]
        let cameras = AVCaptureDevice.DiscoverySession(
            deviceTypes: types, mediaType: .video, position: .unspecified
        ).devices
        return [phone()] + cameras.map { camera($0) }
    }

    static func text(_ sections: [CapabilitySection], entries: [EventLog.Entry]) -> String {
        var lines = ["FinalCam diagnostics"]
        for section in sections {
            lines.append("")
            lines.append(section.title)
            lines.append(contentsOf: section.lines.map { "  " + $0 })
        }
        lines.append("")
        lines.append("Event log")
        let formatter = ISO8601DateFormatter()
        lines.append(contentsOf: entries.map {
            "  \(formatter.string(from: $0.date)) [\($0.level.rawValue)] \($0.message)"
        })
        return lines.joined(separator: "\n")
    }

    private static func phone() -> CapabilitySection {
        var info = utsname()
        uname(&info)
        let model = withUnsafeBytes(of: &info.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        return CapabilitySection(title: "Device", lines: [
            "Model: \(model)",
            "iOS: \(ProcessInfo.processInfo.operatingSystemVersionString)",
            "FinalCam: \(AppInfo.version)"
        ])
    }

    private static func camera(_ device: AVCaptureDevice) -> CapabilitySection {
        var lines: [String] = []
        if let format = CameraDiscovery.bestPhotoFormat(device) {
            let sizes = format.supportedMaxPhotoDimensions.map { "\($0.width)×\($0.height)" }
            lines.append("Photo sizes: \(sizes.joined(separator: ", "))")
            lines.append("ISO: \(Int(format.minISO)) to \(Int(format.maxISO))")
            let fastest = shutter(format.minExposureDuration)
            let slowest = shutter(format.maxExposureDuration)
            lines.append("Shutter: \(fastest) to \(slowest)")
            lines.append("Max zoom: \(format.videoMaxZoomFactor)")
            lines.append("Native crop zooms: \(format.secondaryNativeResolutionZoomFactors)")
            let shapes = format.supportedDynamicAspectRatios.map(\.rawValue)
            if !shapes.isEmpty {
                lines.append("Shapes from one sensor: \(shapes.joined(separator: ", "))")
            }
        }
        lines.append("Flash: \(yesNo(device.hasFlash)), torch: \(yesNo(device.hasTorch))")
        let focus = yesNo(device.isFocusPointOfInterestSupported)
        lines.append("Tap focus: \(focus), tap exposure: \(yesNo(device.isExposurePointOfInterestSupported))")
        let hasDepth = device.formats.contains { !$0.supportedDepthDataFormats.isEmpty }
        lines.append("Depth formats: \(hasDepth ? "yes" : "no")")
        if !device.constituentDevices.isEmpty {
            let parts = device.constituentDevices.map(\.localizedName).joined(separator: ", ")
            lines.append("Made of: \(parts)")
            lines.append("Switches at: \(device.virtualDeviceSwitchOverVideoZoomFactors)")
            lines.append("Zoom shown to users is multiplied by \(device.displayVideoZoomFactorMultiplier)")
        }
        return CapabilitySection(title: device.localizedName, lines: lines)
    }

    private static func yesNo(_ value: Bool) -> String {
        value ? "yes" : "no"
    }

    private static func shutter(_ time: CMTime) -> String {
        let seconds = CMTimeGetSeconds(time)
        guard seconds > 0 else { return "?" }
        return seconds < 1 ? "1/\(Int((1 / seconds).rounded())) s" : String(format: "%.1f s", seconds)
    }
}

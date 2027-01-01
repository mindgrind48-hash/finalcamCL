import AVFoundation
import FinalCamCore

extension CameraController {
    func capture(_ request: CaptureRequest,
                 willCapture: @escaping @Sendable () -> Void,
                 completion: @escaping @Sendable (Result<CapturedPhoto, Error>) -> Void) {
        queue.async {
            guard self.isConfigured, self.session.isRunning,
                  let connection = self.output.connection(with: .video), connection.isActive else {
                completion(.failure(CameraError.notReady))
                return
            }
            guard self.output.availablePhotoCodecTypes.contains(.hevc) else {
                completion(.failure(CameraError.heifUnavailable))
                return
            }
            // Level the photo to how the phone is held, although the interface stays portrait.
            if let angle = self.rotation?.videoRotationAngleForHorizonLevelCapture,
               connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }
            // The preview mirrors the front camera by itself; the photo only if asked to.
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = self.lens == .front && request.mirrorFront
            }
            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            settings.maxPhotoDimensions = self.dimensions(for: request.size)
            settings.photoQualityPrioritization = .quality
            // Asking for a mode the camera lacks would crash.
            if self.output.supportedFlashModes.contains(request.flash.mode) {
                settings.flashMode = request.flash.mode
            }
            let id = settings.uniqueID
            let lens = self.lens
            let zoom = self.zoom
            let processor = PhotoCaptureProcessor(willCapture: willCapture) { [weak self] result in
                completion(result.map {
                    CapturedPhoto(data: $0.data, lens: lens, zoom: zoom, flashFired: $0.flashFired)
                })
                self?.queue.async { self?.captures[id] = nil }
            }
            self.captures[id] = processor
            self.output.capturePhoto(with: settings, delegate: processor)
        }
    }

    /// A size iOS will accept: one this camera offers, no larger than the output allows.
    private func dimensions(for size: PixelSize?) -> CMVideoDimensions {
        let limit = output.maxPhotoDimensions
        guard let size, sizes.contains(size),
              size.width <= Int(limit.width), size.height <= Int(limit.height) else { return limit }
        return CMVideoDimensions(width: Int32(size.width), height: Int32(size.height))
    }
}

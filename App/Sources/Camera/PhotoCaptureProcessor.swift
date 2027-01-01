import AVFoundation

struct ProcessedPhoto {
    var data: Data
    var flashFired: Bool
}

/// Collects the result of one capture. AVFoundation calls these on its own queue.
final class PhotoCaptureProcessor: NSObject, AVCapturePhotoCaptureDelegate {
    private let willCapture: () -> Void
    private let completion: (Result<ProcessedPhoto, Error>) -> Void
    private var photoData: Data?
    private var processingError: Error?

    init(willCapture: @escaping () -> Void,
         completion: @escaping (Result<ProcessedPhoto, Error>) -> Void) {
        self.willCapture = willCapture
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        willCapture()
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        if let error {
            processingError = error
        } else {
            photoData = photo.fileDataRepresentation()
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
                     error: Error?) {
        if let failure = error ?? processingError {
            completion(.failure(failure))
        } else if let photoData {
            completion(.success(ProcessedPhoto(data: photoData, flashFired: resolvedSettings.isFlashEnabled)))
        } else {
            completion(.failure(CameraError.noPhotoData))
        }
    }
}

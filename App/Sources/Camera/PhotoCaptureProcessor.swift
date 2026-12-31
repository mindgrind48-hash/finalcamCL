import AVFoundation

/// Collects the result of one capture. AVFoundation calls these on its own queue.
final class PhotoCaptureProcessor: NSObject, AVCapturePhotoCaptureDelegate {
    private let willCapture: () -> Void
    private let completion: (Result<Data, Error>) -> Void
    private var photoData: Data?
    private var processingError: Error?

    init(willCapture: @escaping () -> Void, completion: @escaping (Result<Data, Error>) -> Void) {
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
            completion(.success(photoData))
        } else {
            completion(.failure(CameraError.noPhotoData))
        }
    }
}

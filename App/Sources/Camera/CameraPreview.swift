import AVFoundation
import SwiftUI
import UIKit

/// The live viewfinder. It fills its frame, and the frame has the shape of the saved
/// picture, so what is cropped away here is what is cropped away from the photo.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let onReady: (AVCaptureVideoPreviewLayer) -> Void

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.isUserInteractionEnabled = false  // Touches belong to the SwiftUI gestures.
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        view.clipsToBounds = true
        onReady(view.previewLayer)
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    var previewLayer: AVCaptureVideoPreviewLayer {
        guard let layer = layer as? AVCaptureVideoPreviewLayer else {
            fatalError("PreviewView must be backed by a preview layer")
        }
        return layer
    }
}

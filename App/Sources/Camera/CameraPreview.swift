import AVFoundation
import SwiftUI
import UIKit

/// The live viewfinder. Aspect fit, so what you see is what is saved.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let onReady: (AVCaptureVideoPreviewLayer) -> Void

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.isUserInteractionEnabled = false  // Touches belong to the SwiftUI gestures.
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspect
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

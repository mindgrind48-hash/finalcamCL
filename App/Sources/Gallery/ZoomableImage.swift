import SwiftUI
import UIKit

/// Pinch up to 8×, pan, and double-tap for 3×.
struct ZoomableImage: UIViewRepresentable {
    let image: UIImage?
    /// The part of the image to show, as fractions of its width and height.
    let crop: CGRect

    func makeUIView(context: Context) -> ZoomingScrollView {
        ZoomingScrollView()
    }

    func updateUIView(_ view: ZoomingScrollView, context: Context) {
        view.show(image, crop: crop)
    }
}

final class ZoomingScrollView: UIScrollView, UIScrollViewDelegate {
    /// What zooms: the whole visible area.
    private let content = UIView()
    /// Hides what lies outside the chosen shape. The image itself is not changed.
    private let clip = UIView()
    private let imageView = UIImageView()
    private var crop = CGRect(x: 0, y: 0, width: 1, height: 1)

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 8
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        imageView.preferredImageDynamicRange = .high
        clip.clipsToBounds = true
        clip.addSubview(imageView)
        content.addSubview(clip)
        addSubview(content)
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("Not used")
    }

    func show(_ image: UIImage?, crop: CGRect) {
        guard image !== imageView.image || crop != self.crop else { return }
        imageView.image = image
        self.crop = crop
        zoomScale = 1
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard zoomScale == 1 else { return }
        content.frame = CGRect(origin: .zero, size: bounds.size)
        contentSize = bounds.size
        guard let photo = imageView.image?.size, photo.width > 0, photo.height > 0 else { return }
        // Fit the shown part to the screen, then place the whole image behind it.
        let shown = CGSize(width: photo.width * crop.width, height: photo.height * crop.height)
        let scale = min(bounds.width / shown.width, bounds.height / shown.height)
        let size = CGSize(width: shown.width * scale, height: shown.height * scale)
        clip.frame = CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2,
                               width: size.width, height: size.height)
        imageView.frame = CGRect(x: -crop.minX * photo.width * scale, y: -crop.minY * photo.height * scale,
                                 width: photo.width * scale, height: photo.height * scale)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        content
    }

    @objc private func toggleZoom(_ tap: UITapGestureRecognizer) {
        if zoomScale > 1 {
            setZoomScale(1, animated: true)
            return
        }
        let point = tap.location(in: content)
        let size = CGSize(width: bounds.width / 3, height: bounds.height / 3)
        let area = CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                          width: size.width, height: size.height)
        zoom(to: area, animated: true)
    }
}

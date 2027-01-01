import AVFoundation
import FinalCamCore

/// Zoom, front and back, torch and tap to focus.
extension CameraController {
    // MARK: - Zoom and front or back

    /// A tapped rear lens button.
    func setZoom(_ value: Double) {
        queue.async { self.move(to: self.cameras.plan.target(for: value)) }
    }

    func showFront() {
        queue.async { self.move(to: self.frontPlan.target(for: 1)) }
    }

    func flip() {
        queue.async {
            if self.lens == .front {
                self.move(to: self.cameras.plan.target(for: self.rearZoom))
            } else {
                self.move(to: self.frontPlan.target(for: 1))
            }
        }
    }

    /// Pinch updates arrive faster than cameras switch, so only the newest one is applied.
    func pinch(to value: Double) {
        pinchLock.lock()
        let isIdle = pendingPinch == nil
        pendingPinch = value
        pinchLock.unlock()
        guard isIdle else { return }
        queue.async {
            self.pinchLock.lock()
            let latest = self.pendingPinch
            self.pendingPinch = nil
            self.pinchLock.unlock()
            guard let latest else { return }
            self.move(to: self.activePlan.pinchTarget(for: latest, current: self.lens))
        }
    }

    // MARK: - Torch

    /// Nil turns the torch off.
    func setTorch(_ level: Float?) {
        queue.async {
            self.torchLevel = level
            self.applyTorch()
            self.publish()
        }
    }

    func applyTorch() {
        guard let device, device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            if let level = torchLevel, device.isTorchAvailable {
                try device.setTorchModeOn(level: min(max(level, 0.05), 1))
            } else {
                // Also covers a phone too hot for the torch.
                torchLevel = nil
                device.torchMode = .off
            }
        } catch {
            torchLevel = nil
            log.error("Torch failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Focus and exposure

    /// Tap to focus. The point is in the camera's own coordinates, 0 to 1.
    func focus(at point: CGPoint) {
        queue.async {
            self.setFocus(at: point, focus: .autoFocus, exposure: .autoExpose, watching: true)
        }
    }

    /// Back to focusing and exposing on the whole scene. Call on the session queue.
    func resetFocus() {
        setFocus(at: CGPoint(x: 0.5, y: 0.5), focus: .continuousAutoFocus,
                 exposure: .continuousAutoExposure, watching: false)
    }

    private func setFocus(at point: CGPoint, focus: AVCaptureDevice.FocusMode,
                          exposure: AVCaptureDevice.ExposureMode, watching: Bool) {
        guard let device else { return }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            if device.isFocusPointOfInterestSupported, device.isFocusModeSupported(focus) {
                device.focusPointOfInterest = point
                device.focusMode = focus
            }
            if device.isExposurePointOfInterestSupported, device.isExposureModeSupported(exposure) {
                device.exposurePointOfInterest = point
                device.exposureMode = exposure
            }
            // When the scene changes, the camera goes back to automatic.
            device.isSubjectAreaChangeMonitoringEnabled = watching
        } catch {
            log.error("Focus failed: \(error.localizedDescription)")
        }
    }
}

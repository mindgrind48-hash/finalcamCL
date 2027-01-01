import AVFoundation
import FinalCamCore

/// Interruptions, errors and scene changes.
extension CameraController {
    func observeSession() {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: AVCaptureSession.runtimeErrorNotification,
                               object: session, queue: nil) { [weak self] note in
                self?.recover(from: note.userInfo?[AVCaptureSessionErrorKey] as? AVError)
            },
            center.addObserver(forName: AVCaptureSession.wasInterruptedNotification,
                               object: session, queue: nil) { [weak self] note in
                let raw = note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int
                self?.interrupted(raw.flatMap { AVCaptureSession.InterruptionReason(rawValue: $0) })
            },
            center.addObserver(forName: AVCaptureSession.interruptionEndedNotification,
                               object: session, queue: nil) { [weak self] _ in
                self?.log.info("Camera interruption ended")
                self?.onProblem?(nil)
            },
            center.addObserver(forName: AVCaptureDevice.subjectAreaDidChangeNotification,
                               object: nil, queue: nil) { [weak self] note in
                let changed = (note.object as? AVCaptureDevice)?.uniqueID
                self?.queue.async {
                    guard let self, changed == self.device?.uniqueID else { return }
                    self.resetFocus()
                }
            }
        ]
    }

    private func recover(from error: AVError?) {
        log.error("Camera error: \(error?.localizedDescription ?? "unknown")")
        queue.async {
            if self.wantsRunning, !self.session.isRunning { self.session.startRunning() }
        }
    }

    private func interrupted(_ reason: AVCaptureSession.InterruptionReason?) {
        // An interrupted camera turns its torch off; the switch on screen has to follow.
        queue.async {
            guard self.torchLevel != nil else { return }
            self.torchLevel = nil
            self.publish()
        }
        let text: String
        switch reason {
        case .videoDeviceNotAvailableInBackground?:
            return
        case .videoDeviceInUseByAnotherClient?:
            text = "Another app is using the camera."
        case .videoDeviceNotAvailableDueToSystemPressure?:
            text = "The phone is too hot for the camera. Let it cool."
        default:
            text = "iOS has paused the camera."
        }
        log.error("Camera interrupted: \(text)")
        onProblem?(text)
    }
}

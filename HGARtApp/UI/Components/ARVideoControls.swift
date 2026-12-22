import UIKit
import ReplayKit

/// Owns the playback panel and screen recording; the manager supplies play/mute actions.
@MainActor
final class ARVideoControls {

    var onTogglePlay: (() -> Void)?
    var onToggleMute: (() -> Void)?

    private let panel = PlaybackPanelView()
    private let recorder = RPScreenRecorder.shared()
    private weak var view: UIView?

    func setup(view: UIView) {
        self.view = view
        panel.frame = view.bounds
        panel.onTogglePlay = { [weak self] in self?.onTogglePlay?() }
        panel.onToggleMute = { [weak self] in self?.onToggleMute?() }
        panel.onToggleRecord = { [weak self] in self?.toggleRecording() }
        view.addSubview(panel)
    }

    func setControlsVisible(_ visible: Bool) {
        panel.setVisible(visible)
    }

    func updatePlayPauseIcon(isPlaying: Bool) {
        panel.setPlaying(isPlaying)
    }

    func updateMuteIcon(isMuted: Bool) {
        panel.setMuted(isMuted)
    }

    func setAutoplaySoundEnabled(_ enabled: Bool) {
        panel.setAutoplaySoundEnabled(enabled)
    }

    func showAutoplaySoundNotice() {
        guard let controller = view?.window?.rootViewController,
              controller.presentedViewController == nil else { return }

        let alert = UIAlertController(
            title: "Autoplay sound is enabled",
            message: "Disable Autoplay sound in settings to control sound manually.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        controller.present(alert, animated: true)
    }

    private func toggleRecording() {
        if recorder.isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        guard recorder.isAvailable else { return }

        recorder.isMicrophoneEnabled = false
        recorder.startRecording { [weak self] error in
            DispatchQueue.main.async { self?.panel.setRecording(error == nil) }
        }
    }

    private func stopRecording() {
        panel.setRecording(false)
        recorder.stopRecording { [weak self] preview, _ in
            DispatchQueue.main.async {
                guard let self, let preview else { return }

                preview.previewControllerDelegate = self.panel.window?.rootViewController as? RPPreviewViewControllerDelegate
                self.panel.window?.rootViewController?.present(preview, animated: true)
            }
        }
    }
}

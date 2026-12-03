import UIKit
import ReplayKit

/// Owns the playback panel and screen recording; the manager supplies play/mute actions.
@MainActor
final class ARVideoControls {

    var onTogglePlay: (() -> Void)?
    var onToggleMute: (() -> Void)?

    private let panel = PlaybackPanelView()
    private let recorder = RPScreenRecorder.shared()

    func setup(view: UIView) {
        panel.frame = view.bounds
        panel.onTogglePlay = { [weak self] in self?.onTogglePlay?() }
        panel.onToggleMute = { [weak self] in self?.onToggleMute?() }
        panel.onToggleRecord = { [weak self] in self?.toggleRecording() }
        view.addSubview(panel)
    }

    func setInfo(for target: ARTarget) {
        panel.setInfo(title: target.title ?? target.name, subtitle: target.subtitle)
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

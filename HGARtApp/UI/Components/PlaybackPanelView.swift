import UIKit

/// Playback controls; touches pass through elsewhere.
final class PlaybackPanelView: UIView {

    var onTogglePlay: (() -> Void)?
    var onToggleMute: (() -> Void)?
    var onToggleRecord: (() -> Void)?

    private let primary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
    private let recordRed = UIColor(red: 255 / 255, green: 59 / 255, blue: 48 / 255, alpha: 1)
    private let barPause = UIButton(type: .custom)
    private let barMute = UIButton(type: .custom)
    private let recordButton = UIButton(type: .custom)
    private let recordDot = UIView()
    private let controlBar = UIView()
    private var isVisible = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)

        return hit === self ? nil : hit
    }

    func setPlaying(_ playing: Bool) {
        let name = playing ? "pause" : "play.fill"

        setIcon(barPause, name)
    }

    func setMuted(_ muted: Bool) {
        let name = muted ? "speaker.slash" : "speaker.wave.2"

        setIcon(barMute, name)
    }

    func setAutoplaySoundEnabled(_ enabled: Bool) {
        barMute.alpha = enabled ? 0.4 : 1
        barMute.accessibilityHint = enabled ? "Autoplay sound is enabled. Double-tap for details." : nil
    }

    func setRecording(_ recording: Bool) {
        UIView.animate(withDuration: 0.2) {
            self.recordDot.transform = recording ? CGAffineTransform(scaleX: 0.55, y: 0.55) : .identity
            self.recordDot.layer.cornerRadius = recording ? 16 : 28
        }
    }

    func setVisible(_ visible: Bool) {
        isVisible = visible
        isHidden = false
        isUserInteractionEnabled = visible
        UIView.animate(withDuration: 0.4, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction], animations: {
            let offset = self.controlBar.bounds.height + self.safeAreaInsets.bottom + 16
            self.controlBar.transform = visible ? .identity : CGAffineTransform(translationX: 0, y: offset)
        }, completion: { _ in
            self.isHidden = !self.isVisible
        })
    }

    private func setup() {
        isHidden = true
        controlBar.transform = CGAffineTransform(translationX: 0, y: 200)

        setupControlBar()
        setMuted(false)
        setPlaying(true)

        controlBar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(controlBar)

        NSLayoutConstraint.activate([
            controlBar.centerXAnchor.constraint(equalTo: centerXAnchor),
            controlBar.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -16),
            controlBar.widthAnchor.constraint(equalToConstant: 300),
            controlBar.heightAnchor.constraint(equalToConstant: 116)
        ])
    }

    private func setupControlBar() {
        let glass = pinnedGlass(in: controlBar, cornerRadius: 58)

        controlBar.layer.shadowColor = UIColor.black.cgColor
        controlBar.layer.shadowOpacity = 0.3
        controlBar.layer.shadowOffset = CGSize(width: 0, height: 4)
        controlBar.layer.shadowRadius = 12
        _ = glass

        let grabber = UIView()
        grabber.translatesAutoresizingMaskIntoConstraints = false
        grabber.isUserInteractionEnabled = false
        grabber.backgroundColor = UIColor(white: 1, alpha: 0.7)
        grabber.layer.cornerRadius = 2
        controlBar.addSubview(grabber)

        let ring = UIView()
        ring.isUserInteractionEnabled = false
        ring.layer.cornerRadius = 36
        ring.layer.borderWidth = 4
        ring.layer.borderColor = primary.cgColor

        recordDot.isUserInteractionEnabled = false
        recordDot.backgroundColor = recordRed
        recordDot.layer.cornerRadius = 28
        recordDot.layer.borderWidth = 1
        recordDot.layer.borderColor = UIColor(white: 0, alpha: 0.5).cgColor

        recordButton.accessibilityLabel = "Record"
        recordButton.addTarget(self, action: #selector(recordTapped), for: .touchUpInside)
        [ring, recordDot].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            recordButton.addSubview($0)
        }

        barPause.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        barPause.accessibilityLabel = "Pause or play"
        barMute.addTarget(self, action: #selector(muteTapped), for: .touchUpInside)
        barMute.accessibilityLabel = "Mute or unmute"

        [barPause, recordButton, barMute].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            controlBar.addSubview($0)
        }

        NSLayoutConstraint.activate([
            recordButton.centerXAnchor.constraint(equalTo: controlBar.centerXAnchor),
            recordButton.centerYAnchor.constraint(equalTo: controlBar.centerYAnchor, constant: 4),
            recordButton.widthAnchor.constraint(equalToConstant: 72),
            recordButton.heightAnchor.constraint(equalToConstant: 72),
            grabber.centerXAnchor.constraint(equalTo: controlBar.centerXAnchor),
            grabber.topAnchor.constraint(equalTo: controlBar.topAnchor, constant: 10),
            grabber.widthAnchor.constraint(equalToConstant: 36),
            grabber.heightAnchor.constraint(equalToConstant: 4),
            recordDot.centerXAnchor.constraint(equalTo: recordButton.centerXAnchor),
            recordDot.centerYAnchor.constraint(equalTo: recordButton.centerYAnchor),
            recordDot.widthAnchor.constraint(equalToConstant: 56),
            recordDot.heightAnchor.constraint(equalToConstant: 56),
            barPause.centerXAnchor.constraint(equalTo: controlBar.leadingAnchor, constant: 39),
            barPause.centerYAnchor.constraint(equalTo: recordButton.centerYAnchor),
            barMute.centerXAnchor.constraint(equalTo: controlBar.trailingAnchor, constant: -39),
            barMute.centerYAnchor.constraint(equalTo: recordButton.centerYAnchor)
        ])
        NSLayoutConstraint.activate(ring.edgeAnchors(to: recordButton))

        [barPause, barMute].forEach {
            $0.widthAnchor.constraint(equalToConstant: 44).isActive = true
            $0.heightAnchor.constraint(equalToConstant: 44).isActive = true
        }
    }

    private func pinnedGlass(in container: UIView, cornerRadius: CGFloat) -> UIVisualEffectView {
        let glass = CameraGlass.makeBackground(cornerRadius: cornerRadius)
        glass.translatesAutoresizingMaskIntoConstraints = false
        container.insertSubview(glass, at: 0)
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            glass.topAnchor.constraint(equalTo: container.topAnchor),
            glass.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        return glass
    }

    private func setIcon(_ button: UIButton, _ name: String) {
        let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)

        button.setImage(UIImage(systemName: name, withConfiguration: config), for: .normal)
        button.tintColor = primary
    }

    @objc private func playTapped() { onTogglePlay?() }

    @objc private func muteTapped() { onToggleMute?() }

    @objc private func recordTapped() { onToggleRecord?() }
}

private extension UIView {

    func edgeAnchors(to other: UIView) -> [NSLayoutConstraint] {
        [leadingAnchor.constraint(equalTo: other.leadingAnchor),
         trailingAnchor.constraint(equalTo: other.trailingAnchor),
         topAnchor.constraint(equalTo: other.topAnchor),
         bottomAnchor.constraint(equalTo: other.bottomAnchor)]
    }
}

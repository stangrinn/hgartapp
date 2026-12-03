import UIKit

/// Playback chrome: record control bar and "now playing" sheet. Touches pass through elsewhere.
final class PlaybackPanelView: UIView {

    var onTogglePlay: (() -> Void)?
    var onToggleMute: (() -> Void)?
    var onToggleRecord: (() -> Void)?

    private let primary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
    private let recordRed = UIColor(red: 255 / 255, green: 59 / 255, blue: 48 / 255, alpha: 1)
    private let barPause = UIButton(type: .custom)
    private let barMute = UIButton(type: .custom)
    private let sheetPause = UIButton(type: .custom)
    private let sheetMute = UIButton(type: .custom)
    private let recordButton = UIButton(type: .custom)
    private let recordDot = UIView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let controlBar = UIView()
    private let sheet = UIView()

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

    func setInfo(title: String, subtitle: String?) {
        titleLabel.text = title
        subtitleLabel.text = subtitle
        subtitleLabel.isHidden = subtitle == nil
    }

    func setPlaying(_ playing: Bool) {
        let name = playing ? "pause" : "play.fill"

        [barPause, sheetPause].forEach { setIcon($0, name) }
    }

    func setMuted(_ muted: Bool) {
        let name = muted ? "speaker.slash" : "speaker.wave.2"

        [barMute, sheetMute].forEach { setIcon($0, name) }
    }

    func setRecording(_ recording: Bool) {
        UIView.animate(withDuration: 0.2) {
            self.recordDot.transform = recording ? CGAffineTransform(scaleX: 0.55, y: 0.55) : .identity
            self.recordDot.layer.cornerRadius = recording ? 16 : 28
        }
    }

    func setVisible(_ visible: Bool) {
        isHidden = false
        UIView.animate(withDuration: 0.4, animations: {
            self.controlBar.alpha = visible ? 1 : 0
            self.sheet.alpha = visible ? 1 : 0
            self.sheet.transform = visible ? .identity : CGAffineTransform(translationX: 0, y: 40)
        }, completion: { _ in
            self.isHidden = !visible
        })
    }

    private func setup() {
        isHidden = true
        controlBar.alpha = 0
        sheet.alpha = 0

        setupControlBar()
        setupSheet()
        setMuted(false)
        setPlaying(true)

        [controlBar, sheet].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }

        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            sheet.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            sheet.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            sheet.heightAnchor.constraint(equalToConstant: 101),
            controlBar.centerXAnchor.constraint(equalTo: centerXAnchor),
            controlBar.bottomAnchor.constraint(equalTo: sheet.topAnchor, constant: -16),
            controlBar.widthAnchor.constraint(equalToConstant: 300),
            controlBar.heightAnchor.constraint(equalToConstant: 94)
        ])
    }

    private func setupControlBar() {
        let glass = pinnedGlass(in: controlBar, cornerRadius: 47)

        controlBar.layer.shadowColor = UIColor.black.cgColor
        controlBar.layer.shadowOpacity = 0.3
        controlBar.layer.shadowOffset = CGSize(width: 0, height: 4)
        controlBar.layer.shadowRadius = 12
        _ = glass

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
            recordButton.centerYAnchor.constraint(equalTo: controlBar.centerYAnchor),
            recordButton.widthAnchor.constraint(equalToConstant: 72),
            recordButton.heightAnchor.constraint(equalToConstant: 72),
            recordDot.centerXAnchor.constraint(equalTo: recordButton.centerXAnchor),
            recordDot.centerYAnchor.constraint(equalTo: recordButton.centerYAnchor),
            recordDot.widthAnchor.constraint(equalToConstant: 56),
            recordDot.heightAnchor.constraint(equalToConstant: 56),
            barPause.centerXAnchor.constraint(equalTo: controlBar.leadingAnchor, constant: 39),
            barPause.centerYAnchor.constraint(equalTo: controlBar.centerYAnchor),
            barMute.centerXAnchor.constraint(equalTo: controlBar.trailingAnchor, constant: -39),
            barMute.centerYAnchor.constraint(equalTo: controlBar.centerYAnchor)
        ])
        NSLayoutConstraint.activate(ring.edgeAnchors(to: recordButton))

        [barPause, barMute].forEach {
            $0.widthAnchor.constraint(equalToConstant: 44).isActive = true
            $0.heightAnchor.constraint(equalToConstant: 44).isActive = true
        }
    }

    private func setupSheet() {
        _ = pinnedGlass(in: sheet, cornerRadius: 36)

        sheet.layer.shadowColor = UIColor.black.cgColor
        sheet.layer.shadowOpacity = 0.3
        sheet.layer.shadowOffset = CGSize(width: 0, height: 4)
        sheet.layer.shadowRadius = 12

        let handle = UIView()
        handle.backgroundColor = UIColor(white: 1, alpha: 0.35)
        handle.layer.cornerRadius = 2

        let thumb = GradientThumbView()
        thumb.layer.cornerRadius = 8
        thumb.clipsToBounds = true

        let kicker = UILabel()
        kicker.attributedText = NSAttributedString(string: "NOW PLAYING · AR", attributes: [
            .font: UIFont.systemFont(ofSize: 11, weight: .regular),
            .foregroundColor: UIColor(white: 1, alpha: 0.7),
            .kern: 1.8
        ])

        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.textColor = primary
        subtitleLabel.font = .systemFont(ofSize: 13, weight: .regular)
        subtitleLabel.textColor = UIColor(white: 1, alpha: 0.6)

        let texts = UIStackView(arrangedSubviews: [kicker, titleLabel, subtitleLabel])
        texts.axis = .vertical
        texts.spacing = 2

        sheetPause.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        sheetPause.accessibilityLabel = "Pause or play"
        sheetMute.addTarget(self, action: #selector(muteTapped), for: .touchUpInside)
        sheetMute.accessibilityLabel = "Mute or unmute"

        [handle, thumb, texts, sheetPause, sheetMute].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            sheet.addSubview($0)
        }

        NSLayoutConstraint.activate([
            handle.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 8),
            handle.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),
            handle.widthAnchor.constraint(equalToConstant: 36),
            handle.heightAnchor.constraint(equalToConstant: 4),
            thumb.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 17),
            thumb.centerYAnchor.constraint(equalTo: sheet.centerYAnchor, constant: 4),
            thumb.widthAnchor.constraint(equalToConstant: 48),
            thumb.heightAnchor.constraint(equalToConstant: 64),
            texts.leadingAnchor.constraint(equalTo: thumb.trailingAnchor, constant: 12),
            texts.centerYAnchor.constraint(equalTo: thumb.centerYAnchor),
            texts.trailingAnchor.constraint(lessThanOrEqualTo: sheetPause.leadingAnchor, constant: -8),
            sheetMute.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -16),
            sheetMute.centerYAnchor.constraint(equalTo: thumb.centerYAnchor),
            sheetMute.widthAnchor.constraint(equalToConstant: 44),
            sheetMute.heightAnchor.constraint(equalToConstant: 44),
            sheetPause.trailingAnchor.constraint(equalTo: sheetMute.leadingAnchor, constant: 4),
            sheetPause.centerYAnchor.constraint(equalTo: thumb.centerYAnchor),
            sheetPause.widthAnchor.constraint(equalToConstant: 44),
            sheetPause.heightAnchor.constraint(equalToConstant: 44)
        ])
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

/// Dark-to-gold placeholder for the artwork thumbnail.
private final class GradientThumbView: UIView {

    override class var layerClass: AnyClass { CAGradientLayer.self }

    override init(frame: CGRect) {
        super.init(frame: frame)

        let gradient = layer as? CAGradientLayer
        gradient?.colors = [UIColor(red: 0.16, green: 0.15, blue: 0.14, alpha: 1).cgColor,
                            UIColor(red: 0.78, green: 0.62, blue: 0.36, alpha: 1).cgColor]
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

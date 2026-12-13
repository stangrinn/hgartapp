import UIKit

/// Info menu bottom sheet: how it works, replay intro, autoplay sound and artist information.
final class InfoMenuView: UIView {

    private enum Style {
        static let primary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
        static let onPrimary = UIColor(red: 15 / 255, green: 15 / 255, blue: 17 / 255, alpha: 1)
        static let secondary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 0.62)
        static let stroke = UIColor(white: 1, alpha: 0.14)
    }

    var onClose: (() -> Void)?
    var onHowItWorks: (() -> Void)?
    var onReplayIntro: (() -> Void)?
    var onAutoplaySoundChanged: ((Bool) -> Void)?
    var onAbout: (() -> Void)?

    private let sheet = UIView()
    private let soundSwitch = UISwitch()
    private var soundRow: UIButton?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0, alpha: 0.45)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(backdropTapped(_:))))

        sheet.translatesAutoresizingMaskIntoConstraints = false
        sheet.layer.shadowColor = UIColor.black.cgColor
        sheet.layer.shadowOpacity = 0.35
        sheet.layer.shadowOffset = CGSize(width: 0, height: 4)
        sheet.layer.shadowRadius = 10
        addSubview(sheet)

        let glass = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        glass.translatesAutoresizingMaskIntoConstraints = false
        glass.clipsToBounds = true
        glass.layer.cornerRadius = 34
        glass.layer.borderWidth = 1
        glass.layer.borderColor = Style.stroke.cgColor
        glass.contentView.backgroundColor = UIColor(white: 0, alpha: 0.55)
        sheet.addSubview(glass)

        soundSwitch.isUserInteractionEnabled = false
        soundSwitch.onTintColor = Style.primary
        soundSwitch.setOn(AppSettings.autoplaySound, animated: false)
        updateSwitchAppearance()

        let soundRow = makeRow(icon: "IconSound", title: "Autoplay sound", accessory: soundSwitch, action: #selector(soundTapped))
        soundRow.accessibilityValue = soundSwitch.isOn ? "On" : "Off"
        self.soundRow = soundRow

        let list = UIStackView(arrangedSubviews: [
            makeRow(icon: "IconDetails", title: "How it works", accessory: makeArrow(), action: #selector(howTapped)),
            makeRow(icon: "IconReplay", title: "Replay intro", accessory: makeArrow(), action: #selector(replayTapped)),
            soundRow,
            makeRow(icon: "IconExternalLink", title: "About the artist", accessory: makeArrow(), action: #selector(aboutTapped))
        ])
        list.axis = .vertical
        list.isLayoutMarginsRelativeArrangement = true
        list.layoutMargins = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)

        let content = UIStackView(arrangedSubviews: [makeGrabber(), list, makeVersionLabel()])
        content.axis = .vertical
        content.spacing = 16
        content.translatesAutoresizingMaskIntoConstraints = false
        glass.contentView.addSubview(content)

        sheet.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(panned(_:))))

        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            sheet.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            sheet.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            glass.topAnchor.constraint(equalTo: sheet.topAnchor),
            glass.bottomAnchor.constraint(equalTo: sheet.bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            content.topAnchor.constraint(equalTo: glass.contentView.topAnchor),
            content.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor, constant: -34),
            content.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor)
        ])
    }

    private func makeGrabber() -> UIView {
        let area = UIView()
        let grabber = UIView()
        grabber.backgroundColor = UIColor(white: 1, alpha: 0.3)
        grabber.layer.cornerRadius = 2.5
        grabber.translatesAutoresizingMaskIntoConstraints = false
        area.addSubview(grabber)

        NSLayoutConstraint.activate([
            grabber.widthAnchor.constraint(equalToConstant: 36),
            grabber.heightAnchor.constraint(equalToConstant: 5),
            grabber.topAnchor.constraint(equalTo: area.topAnchor, constant: 6),
            grabber.bottomAnchor.constraint(equalTo: area.bottomAnchor, constant: -8),
            grabber.centerXAnchor.constraint(equalTo: area.centerXAnchor)
        ])

        return area
    }

    private func makeVersionLabel() -> UILabel {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let label = UILabel()
        label.text = "HG Art · version \(version)"
        label.textAlignment = .center
        label.textColor = Style.secondary
        label.font = .systemFont(ofSize: 12)

        return label
    }

    private func makeArrow() -> UIView {
        let arrow = UIImageView(image: UIImage(named: "IconArrowRight")?.withRenderingMode(.alwaysTemplate))
        arrow.tintColor = Style.primary
        arrow.contentMode = .scaleAspectFit
        arrow.widthAnchor.constraint(equalToConstant: 18).isActive = true
        arrow.heightAnchor.constraint(equalToConstant: 18).isActive = true

        return arrow
    }

    private func makeRow(icon: String, title: String, accessory: UIView, action: Selector) -> UIButton {
        let button = UIButton(type: .custom)
        button.accessibilityLabel = title
        button.addTarget(self, action: action, for: .touchUpInside)
        button.heightAnchor.constraint(equalToConstant: 52).isActive = true

        let image = UIImageView(image: UIImage(named: icon)?.withRenderingMode(.alwaysTemplate))
        image.tintColor = Style.primary
        image.contentMode = .scaleAspectFit
        image.widthAnchor.constraint(equalToConstant: 24).isActive = true
        image.heightAnchor.constraint(equalToConstant: 24).isActive = true

        let label = UILabel()
        label.text = title
        label.textColor = Style.primary
        label.font = .systemFont(ofSize: 15)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        accessory.setContentHuggingPriority(.required, for: .horizontal)
        accessory.setContentCompressionResistancePriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [image, label, accessory])
        row.spacing = 12
        row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(row)

        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -16),
            row.centerYAnchor.constraint(equalTo: button.centerYAnchor)
        ])

        return button
    }

    private func updateSwitchAppearance() {
        soundSwitch.thumbTintColor = soundSwitch.isOn ? Style.onPrimary : nil
    }

    @objc private func howTapped() { onHowItWorks?() }

    @objc private func replayTapped() { onReplayIntro?() }

    @objc private func aboutTapped() { onAbout?() }

    @objc private func soundTapped() {
        soundSwitch.setOn(!soundSwitch.isOn, animated: true)
        updateSwitchAppearance()
        soundRow?.accessibilityValue = soundSwitch.isOn ? "On" : "Off"
        AppSettings.autoplaySound = soundSwitch.isOn
        onAutoplaySoundChanged?(soundSwitch.isOn)
    }

    @objc private func backdropTapped(_ gesture: UITapGestureRecognizer) {
        guard !sheet.frame.contains(gesture.location(in: self)) else { return }

        onClose?()
    }

    @objc private func panned(_ gesture: UIPanGestureRecognizer) {
        let offset = max(0, gesture.translation(in: self).y)

        switch gesture.state {
        case .changed:
            sheet.transform = CGAffineTransform(translationX: 0, y: offset)
        case .ended, .cancelled:
            if offset > 80 || gesture.velocity(in: self).y > 800 {
                onClose?()
            } else {
                UIView.animate(withDuration: 0.25) { self.sheet.transform = .identity }
            }
        default:
            break
        }
    }

    func dismiss(completion: (() -> Void)? = nil) {
        UIView.animate(withDuration: 0.25, animations: {
            self.alpha = 0
            self.sheet.transform = CGAffineTransform(translationX: 0, y: self.sheet.bounds.height)
        }, completion: { _ in
            self.removeFromSuperview()
            completion?()
        })
    }
}

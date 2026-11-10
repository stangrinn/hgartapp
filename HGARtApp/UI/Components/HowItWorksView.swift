import UIKit

/// "How it works" sheet: three steps and tips over a dimmed backdrop.
final class HowItWorksView: UIView {

    private enum Style {
        static let primary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
        static let onPrimary = UIColor(red: 15 / 255, green: 15 / 255, blue: 17 / 255, alpha: 1)
        static let secondary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 0.62)
        static let stroke = UIColor(white: 1, alpha: 0.14)
        static let controlFill = UIColor(white: 1, alpha: 0.12)
    }

    var onClose: (() -> Void)?
    var onStartScanning: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0, alpha: 0.45)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        let sheet = UIView()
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

        let scroll = UIScrollView()
        scroll.showsVerticalScrollIndicator = false
        scroll.alwaysBounceVertical = false
        let steps = makeSteps()
        steps.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(steps)

        let content = UIStackView(arrangedSubviews: [makeHeader(), scroll, makeCTA()])
        content.axis = .vertical
        content.spacing = 16
        content.translatesAutoresizingMaskIntoConstraints = false
        glass.contentView.addSubview(content)

        // Prefer the full content height; yield to the safe area on small screens.
        let preferredHeight = scroll.heightAnchor.constraint(equalTo: steps.heightAnchor)
        preferredHeight.priority = .defaultHigh

        NSLayoutConstraint.activate([
            preferredHeight,
            steps.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            steps.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            steps.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            steps.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            steps.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            sheet.topAnchor.constraint(greaterThanOrEqualTo: safeAreaLayoutGuide.topAnchor, constant: 8),
            sheet.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            sheet.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            sheet.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
            glass.topAnchor.constraint(equalTo: sheet.topAnchor),
            glass.bottomAnchor.constraint(equalTo: sheet.bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            content.topAnchor.constraint(equalTo: glass.contentView.topAnchor, constant: 6),
            content.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor, constant: -24),
            content.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor)
        ])
    }

    private func makeHeader() -> UIView {
        let grabberArea = UIView()
        let grabber = UIView()
        grabber.backgroundColor = UIColor(white: 1, alpha: 0.3)
        grabber.layer.cornerRadius = 2.5
        grabber.translatesAutoresizingMaskIntoConstraints = false
        grabberArea.addSubview(grabber)

        let back = iconButton("IconChevronDown", label: "Back")
        let close = iconButton("IconClose", label: "Close")
        back.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        close.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        let title = UILabel()
        title.text = "How it works"
        title.textAlignment = .center
        title.textColor = Style.primary
        title.font = UIFont(name: "CormorantGaramond-SemiBold", size: 21) ?? .systemFont(ofSize: 21, weight: .semibold)

        let row = UIStackView(arrangedSubviews: [back, title, close])
        row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)

        let header = UIStackView(arrangedSubviews: [grabberArea, row])
        header.axis = .vertical
        header.spacing = 6

        NSLayoutConstraint.activate([
            grabber.widthAnchor.constraint(equalToConstant: 36),
            grabber.heightAnchor.constraint(equalToConstant: 5),
            grabber.topAnchor.constraint(equalTo: grabberArea.topAnchor),
            grabber.bottomAnchor.constraint(equalTo: grabberArea.bottomAnchor),
            grabber.centerXAnchor.constraint(equalTo: grabberArea.centerXAnchor)
        ])

        return header
    }

    private func iconButton(_ name: String, label: String) -> UIButton {
        let button = UIButton(type: .custom)
        button.accessibilityLabel = label

        let icon = UIImageView(image: UIImage(named: name)?.withRenderingMode(.alwaysTemplate))
        icon.tintColor = Style.primary
        icon.isUserInteractionEnabled = false
        icon.frame = CGRect(x: 10, y: 10, width: 24, height: 24)
        button.addSubview(icon)

        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true

        return button
    }

    private func makeSteps() -> UIView {
        let divider = UIView()
        divider.backgroundColor = Style.stroke
        divider.heightAnchor.constraint(equalToConstant: 1).isActive = true

        let tipsTitle = UILabel()
        tipsTitle.attributedText = NSAttributedString(string: "TIPS FOR BEST RESULTS", attributes: [
            .font: UIFont(name: "Orbitron-Regular", size: 10) ?? UIFont.systemFont(ofSize: 10),
            .foregroundColor: Style.secondary,
            .kern: 2.5
        ])

        let views: [UIView] = [
            step(icon: "IconScan", title: "1  ·  Point", text: "Aim your camera at a Helena Grinshpun painting until the frame locks on."),
            step(icon: "IconSound", title: "2  ·  Watch & listen", text: "The painting comes alive with motion and sound. Pause or mute anytime."),
            step(icon: "IconRecord", title: "3  ·  Record & share", text: "Capture the living artwork and share it — or save it to your Photos."),
            divider,
            tipsTitle,
            tip("Even light — avoid glare on glass frames"),
            tip("Hold the phone 30–60 cm away so the whole painting fits"),
            tip("Works with originals, prints and on-screen images")
        ]

        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 20
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)

        return stack
    }

    private func step(icon: String, title: String, text: String) -> UIView {
        let tile = UIView()
        tile.backgroundColor = Style.controlFill
        tile.layer.cornerRadius = 14
        tile.layer.borderWidth = 1
        tile.layer.borderColor = Style.stroke.cgColor

        let image = UIImageView(image: UIImage(named: icon)?.withRenderingMode(.alwaysTemplate))
        image.tintColor = Style.primary
        image.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(image)

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.textColor = Style.primary
        titleLabel.font = UIFont(name: "CormorantGaramond-SemiBold", size: 21) ?? .systemFont(ofSize: 21, weight: .semibold)

        let body = bodyLabel(text, color: Style.secondary)

        let column = UIStackView(arrangedSubviews: [titleLabel, body])
        column.axis = .vertical
        column.spacing = 4

        let row = UIStackView(arrangedSubviews: [tile, column])
        row.spacing = 16
        row.alignment = .top

        NSLayoutConstraint.activate([
            tile.widthAnchor.constraint(equalToConstant: 48),
            tile.heightAnchor.constraint(equalToConstant: 48),
            image.widthAnchor.constraint(equalToConstant: 24),
            image.heightAnchor.constraint(equalToConstant: 24),
            image.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            image.centerYAnchor.constraint(equalTo: tile.centerYAnchor)
        ])

        return row
    }

    private func tip(_ text: String) -> UIView {
        let icon = UIImageView(image: UIImage(named: "IconSuccess")?.withRenderingMode(.alwaysTemplate))
        icon.tintColor = Style.primary
        icon.contentMode = .scaleAspectFit

        let row = UIStackView(arrangedSubviews: [icon, bodyLabel(text, color: Style.primary)])
        row.spacing = 10
        row.alignment = .top

        icon.widthAnchor.constraint(equalToConstant: 18).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 18).isActive = true

        return row
    }

    private func bodyLabel(_ text: String, color: UIColor) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: color,
            .paragraphStyle: {
                let style = NSMutableParagraphStyle()
                style.minimumLineHeight = 18
                style.maximumLineHeight = 18
                return style
            }()
        ])

        return label
    }

    private func makeCTA() -> UIView {
        let button = UIButton(type: .custom)
        button.backgroundColor = Style.primary
        button.layer.cornerRadius = 25
        button.setAttributedTitle(NSAttributedString(string: "START SCANNING", attributes: [
            .font: UIFont(name: "Orbitron-Medium", size: 12) ?? UIFont(name: "Orbitron-Regular", size: 12) ?? UIFont.systemFont(ofSize: 12),
            .foregroundColor: Style.onPrimary,
            .kern: 2
        ]), for: .normal)
        button.addTarget(self, action: #selector(startTapped), for: .touchUpInside)
        button.heightAnchor.constraint(equalToConstant: 50).isActive = true

        let icon = UIImageView(image: UIImage(named: "IconScan")?.withRenderingMode(.alwaysTemplate))
        icon.tintColor = Style.onPrimary
        icon.isUserInteractionEnabled = false
        icon.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(icon)
        icon.widthAnchor.constraint(equalToConstant: 24).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 24).isActive = true
        icon.centerYAnchor.constraint(equalTo: button.centerYAnchor).isActive = true
        icon.trailingAnchor.constraint(equalTo: button.titleLabel!.leadingAnchor, constant: -8).isActive = true

        let container = UIStackView(arrangedSubviews: [button])
        container.isLayoutMarginsRelativeArrangement = true
        container.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)

        return container
    }

    @objc private func closeTapped() { onClose?() }

    @objc private func startTapped() { onStartScanning?() }

    func dismiss() {
        UIView.animate(withDuration: 0.25, animations: { self.alpha = 0 }, completion: { _ in
            self.removeFromSuperview()
        })
    }
}

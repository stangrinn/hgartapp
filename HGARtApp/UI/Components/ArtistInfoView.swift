import UIKit

/// Artist profile sheet shown from the Info menu or while an AR artwork is displayed.
final class ArtistInfoView: UIView, UIGestureRecognizerDelegate {

    private enum Style {
        static let primary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
        static let onPrimary = UIColor(red: 15 / 255, green: 15 / 255, blue: 17 / 255, alpha: 1)
        static let secondary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 0.62)
        static let stroke = UIColor(white: 1, alpha: 0.14)
    }

    var onBack: (() -> Void)?
    var onOpenWebsite: (() -> Void)?

    private let backdrop = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let sheet = UIView()
    private let glass = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let grabberArea = UIView()
    private let scrollView = UIScrollView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        let backdropTap = UITapGestureRecognizer(target: self, action: #selector(backdropTapped(_:)))
        backdropTap.cancelsTouchesInView = false
        backdropTap.delegate = self
        addGestureRecognizer(backdropTap)

        backdrop.translatesAutoresizingMaskIntoConstraints = false
        backdrop.isUserInteractionEnabled = false
        backdrop.contentView.backgroundColor = UIColor(white: 0, alpha: 0.25)
        addSubview(backdrop)

        sheet.translatesAutoresizingMaskIntoConstraints = false
        sheet.layer.shadowColor = UIColor.black.cgColor
        sheet.layer.shadowOpacity = 0.35
        sheet.layer.shadowOffset = CGSize(width: 0, height: 4)
        sheet.layer.shadowRadius = 20
        addSubview(sheet)

        glass.translatesAutoresizingMaskIntoConstraints = false
        glass.clipsToBounds = true
        glass.layer.cornerRadius = 34
        glass.layer.borderWidth = 1
        glass.layer.borderColor = Style.stroke.cgColor
        glass.contentView.backgroundColor = UIColor(white: 0, alpha: 0.55)
        sheet.addSubview(glass)

        let grabber = UIView()
        grabber.backgroundColor = UIColor(white: 1, alpha: 0.3)
        grabber.layer.cornerRadius = 2.5
        grabber.translatesAutoresizingMaskIntoConstraints = false
        grabberArea.addSubview(grabber)
        grabberArea.translatesAutoresizingMaskIntoConstraints = false
        grabberArea.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(sheetPanned(_:))))

        NSLayoutConstraint.activate([
            grabber.widthAnchor.constraint(equalToConstant: 36),
            grabber.heightAnchor.constraint(equalToConstant: 5),
            grabber.centerXAnchor.constraint(equalTo: grabberArea.centerXAnchor),
            grabber.centerYAnchor.constraint(equalTo: grabberArea.centerYAnchor)
        ])

        let header = makeHeader()
        header.translatesAutoresizingMaskIntoConstraints = false

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        glass.contentView.addSubview(grabberArea)
        glass.contentView.addSubview(header)
        glass.contentView.addSubview(scrollView)

        let content = makeContent()
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)

        NSLayoutConstraint.activate([
            backdrop.topAnchor.constraint(equalTo: topAnchor),
            backdrop.bottomAnchor.constraint(equalTo: bottomAnchor),
            backdrop.leadingAnchor.constraint(equalTo: leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: trailingAnchor),
            sheet.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            sheet.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            sheet.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor),
            sheet.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            glass.topAnchor.constraint(equalTo: sheet.topAnchor),
            glass.bottomAnchor.constraint(equalTo: sheet.bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            grabberArea.topAnchor.constraint(equalTo: glass.contentView.topAnchor),
            grabberArea.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor),
            grabberArea.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor),
            grabberArea.heightAnchor.constraint(equalToConstant: 20),
            header.topAnchor.constraint(equalTo: grabberArea.bottomAnchor),
            header.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: 44),
            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor, constant: -34),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -20),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 14),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -4),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -40)
        ])
    }

    private func makeHeader() -> UIView {
        let header = UIView()
        let backButton = UIButton(type: .custom)
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.accessibilityLabel = "Back to Info"
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)

        let backIcon = UIImageView(image: UIImage(named: "IconArrowRight")?.withRenderingMode(.alwaysTemplate))
        backIcon.tintColor = Style.secondary
        backIcon.contentMode = .scaleAspectFit
        backIcon.transform = CGAffineTransform(rotationAngle: .pi)
        backIcon.translatesAutoresizingMaskIntoConstraints = false
        backButton.addSubview(backIcon)

        NSLayoutConstraint.activate([
            backButton.widthAnchor.constraint(equalToConstant: 44),
            backButton.heightAnchor.constraint(equalToConstant: 44),
            backIcon.widthAnchor.constraint(equalToConstant: 24),
            backIcon.heightAnchor.constraint(equalToConstant: 24),
            backIcon.centerXAnchor.constraint(equalTo: backButton.centerXAnchor),
            backIcon.centerYAnchor.constraint(equalTo: backButton.centerYAnchor)
        ])

        let label = makeOverline("INFO")
        let row = UIStackView(arrangedSubviews: [backButton, label])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 4
        row.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(row)

        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(lessThanOrEqualTo: header.trailingAnchor, constant: -8),
            row.topAnchor.constraint(equalTo: header.topAnchor),
            row.bottomAnchor.constraint(equalTo: header.bottomAnchor)
        ])

        return header
    }

    private func makeContent() -> UIStackView {
        let portrait = UIImageView(image: UIImage(named: "ArtistPortrait"))
        portrait.contentMode = .scaleAspectFill
        portrait.clipsToBounds = true
        portrait.layer.cornerRadius = 20
        portrait.heightAnchor.constraint(equalToConstant: 300).isActive = true
        portrait.accessibilityLabel = "Portrait of Helena Grinshpun"

        let quote = makeBodyLabel(
            "“I create the moment when the familiar world opens, and another reality begins to breathe through it.”",
            font: italicFont(size: 21),
            color: Style.primary
        )

        let biography = makeBodyLabel(
            "A psychologist by education and a digital product designer for over a decade, Helena now creates surreal, emotional artworks — brought to life with AI and AR. Every piece is a part of her soul, shaped by her life, emotions and personal journey.",
            font: .systemFont(ofSize: 13, weight: .medium),
            color: Style.secondary
        )

        let story = makeBodyLabel(
            "It began at five, with a glossy postcard of a white bunny pinned to the wall — and the pure joy of drawing it. That moment planted the seed of what it means to create.",
            font: .systemFont(ofSize: 13, weight: .medium),
            color: Style.secondary
        )

        let divider = UIView()
        divider.backgroundColor = Style.stroke
        divider.heightAnchor.constraint(equalToConstant: 1).isActive = true

        let content = UIStackView(arrangedSubviews: [
            portrait,
            makeOverline("ARTIST · FOUNDER · STORYTELLER"),
            makeTitle("Helena Grinshpun", size: 30, weight: .medium),
            quote,
            biography,
            divider,
            makeOverline("MY STORY"),
            makeTitle("Between the canvas and the unseen", size: 21, weight: .semibold),
            story,
            makeActionButton(title: "Read the full story", style: .outline, icon: "IconExternalLink"),
            makeOverline("SURREAL METAMORPHOSIS"),
            makeArtworkCarousel(),
            makeSocialLinks(),
            makeActionButton(title: "Explore the collection", style: .filled),
            makeBodyLabel("Dreams transformed into reality with Art + AR", font: italicFont(size: 17), color: Style.secondary, alignment: .center)
        ])
        content.axis = .vertical
        content.alignment = .fill
        content.spacing = 14

        return content
    }

    private func makeArtworkCarousel() -> UIScrollView {
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.heightAnchor.constraint(equalToConstant: 138).isActive = true

        let colors: [[UIColor]] = [
            [color(hex: 0x1F6666), color(hex: 0xD94026)],
            [color(hex: 0x1A1A24), color(hex: 0xB28C4D)],
            [color(hex: 0x402633), color(hex: 0xCC998C)],
            [color(hex: 0x143340), color(hex: 0x99B2A6)]
        ]
        let cards = colors.map { GradientArtworkCard(colors: $0) as UIView }
        let stack = UIStackView(arrangedSubviews: cards)
        stack.axis = .horizontal
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])

        return scroll
    }

    private func makeSocialLinks() -> UIStackView {
        let buttons = ["Instagram", "Facebook", "LinkedIn"].map { title -> UIButton in
            let button = UIButton(type: .custom)
            button.setAttributedTitle(
                NSAttributedString(string: title.uppercased(), attributes: [
                    .font: orbitronFont(size: 12, weight: "Orbitron-Medium"),
                    .foregroundColor: Style.primary,
                    .kern: 1.5
                ]),
                for: .normal
            )
            button.backgroundColor = UIColor(white: 1, alpha: 0.12)
            button.layer.cornerRadius = 25
            button.layer.borderWidth = 1
            button.layer.borderColor = Style.stroke.cgColor
            button.heightAnchor.constraint(equalToConstant: 50).isActive = true
            button.isUserInteractionEnabled = false
            button.accessibilityLabel = title
            button.accessibilityTraits = .staticText

            return button
        }
        let stack = UIStackView(arrangedSubviews: buttons)
        stack.axis = .horizontal
        stack.spacing = 8
        stack.distribution = .fillEqually

        return stack
    }

    private func makeActionButton(title: String, style: ActionButtonStyle, icon: String? = nil) -> UIButton {
        let button = UIButton(type: .custom)
        button.heightAnchor.constraint(equalToConstant: 50).isActive = true
        button.layer.cornerRadius = 25
        button.accessibilityLabel = title
        button.addTarget(self, action: #selector(websiteTapped), for: .touchUpInside)

        if style == .filled {
            button.backgroundColor = Style.primary
        } else {
            button.layer.borderWidth = 1
            button.layer.borderColor = Style.stroke.cgColor
        }

        let labelColor = style == .filled ? Style.onPrimary : Style.primary
        let label = UILabel()
        label.attributedText = NSAttributedString(string: title.uppercased(), attributes: [
            .font: orbitronFont(size: 12, weight: "Orbitron-Medium"),
            .foregroundColor: labelColor,
            .kern: 2
        ])

        var arrangedSubviews: [UIView] = []
        if let icon {
            let iconView = UIImageView(image: UIImage(named: icon)?.withRenderingMode(.alwaysTemplate))
            iconView.tintColor = labelColor
            iconView.contentMode = .scaleAspectFit
            iconView.widthAnchor.constraint(equalToConstant: 24).isActive = true
            iconView.heightAnchor.constraint(equalToConstant: 24).isActive = true
            arrangedSubviews.append(iconView)
        }
        arrangedSubviews.append(label)

        let row = UIStackView(arrangedSubviews: arrangedSubviews)
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(row)

        NSLayoutConstraint.activate([
            row.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            row.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            row.leadingAnchor.constraint(greaterThanOrEqualTo: button.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(lessThanOrEqualTo: button.trailingAnchor, constant: -16)
        ])

        return button
    }

    private func makeOverline(_ text: String) -> UILabel {
        let label = UILabel()
        label.attributedText = NSAttributedString(string: text, attributes: [
            .font: orbitronFont(size: 10, weight: "Orbitron-Regular"),
            .foregroundColor: Style.secondary,
            .kern: 2.5
        ])
        label.numberOfLines = 0

        return label
    }

    private func makeTitle(_ text: String, size: CGFloat, weight: UIFont.Weight) -> UILabel {
        let label = UILabel()
        let name = weight == .medium ? "CormorantGaramond-Medium" : "CormorantGaramond-SemiBold"
        label.text = text
        label.textColor = Style.primary
        label.font = UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: weight)
        label.numberOfLines = 0

        return label
    }

    private func makeBodyLabel(_ text: String, font: UIFont, color: UIColor, alignment: NSTextAlignment = .left) -> UILabel {
        let label = UILabel()
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 2
        paragraph.alignment = alignment
        label.attributedText = NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ])
        label.numberOfLines = 0

        return label
    }

    private func orbitronFont(size: CGFloat, weight: String) -> UIFont {
        UIFont(name: weight, size: size)
            ?? UIFont(name: "Orbitron-Regular", size: size)
            ?? .systemFont(ofSize: size, weight: .medium)
    }

    private func italicFont(size: CGFloat) -> UIFont {
        let base = UIFont(name: "CormorantGaramond-Medium", size: size) ?? .systemFont(ofSize: size)
        let traits = base.fontDescriptor.symbolicTraits.union(.traitItalic)
        guard let descriptor = base.fontDescriptor.withSymbolicTraits(traits) else { return base }

        return UIFont(descriptor: descriptor, size: size)
    }

    private func color(hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }

    @objc private func backTapped() {
        onBack?()
    }

    @objc private func websiteTapped() {
        onOpenWebsite?()
    }

    @objc private func backdropTapped(_ gesture: UITapGestureRecognizer) {
        guard !sheet.frame.contains(gesture.location(in: self)) else { return }
        onBack?()
    }

    @objc private func sheetPanned(_ gesture: UIPanGestureRecognizer) {
        let offset = max(0, gesture.translation(in: self).y)

        switch gesture.state {
        case .changed:
            sheet.transform = CGAffineTransform(translationX: 0, y: offset)
        case .ended, .cancelled:
            if offset > 80 || gesture.velocity(in: self).y > 800 {
                onBack?()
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

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        !sheet.frame.contains(touch.location(in: self))
    }
}

private enum ActionButtonStyle {
    case outline
    case filled
}

private final class GradientArtworkCard: UIView {

    private let gradient = CAGradientLayer()

    init(colors: [UIColor]) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 12
        layer.masksToBounds = true
        gradient.colors = colors.map(\.cgColor)
        gradient.startPoint = CGPoint(x: 0.5, y: 0)
        gradient.endPoint = CGPoint(x: 0.5, y: 1)
        layer.addSublayer(gradient)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 104),
            heightAnchor.constraint(equalToConstant: 138)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
    }
}

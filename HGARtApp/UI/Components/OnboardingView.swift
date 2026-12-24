import UIKit

/// Launch onboarding: brand sheet over a dimmed backdrop. Scanning starts only after "Start scanning".
final class OnboardingView: UIView {

    private enum Style {
        static let primary = AppTheme.primary
        static let onPrimary = AppTheme.onPrimary
        static let secondary = AppTheme.secondary
        static let controlFill = AppTheme.controlFill
        static let grabber = AppTheme.grabber
    }

    private struct Page {
        let icon: String
        let title: String
        let message: String
    }

    private let pages: [OnboardingView.Page] = [
        Page(icon: "IconScan", title: "Bring the art to life",
             message: "Point your camera at any Helena Grinshpun artwork. It will start moving and sound — you can record and share the moment."),
        Page(icon: "IconSound", title: "Listen to the story",
             message: "Every artwork has its own soundtrack. Turn off silent mode and turn the sound up — headphones make it even better."),
        Page(icon: "IconRecord", title: "Record & share",
             message: "Tap the red button to film the living artwork, then save it to Photos or share the moment with friends.")
    ]

    private var pageIndex = 0
    private var sheet: UIView?
    private lazy var handle = makeHandle()
    private var isCollapsed = false
    private let illustrationIcon = UIImageView()
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()
    private var dotViews: [UIView] = []
    private var dotWidths: [NSLayoutConstraint] = []

    var onStartScanning: (() -> Void)?
    var onHowItWorks: (() -> Void)?
    var onCollapse: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        addSubview(BackdropView(frame: bounds, autoresizing: true))

        let sheet = makeSheet()
        addSubview(sheet)

        for direction in [UISwipeGestureRecognizer.Direction.left, .right, .up, .down] {
            let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swiped(_:)))
            swipe.direction = direction
            sheet.addGestureRecognizer(swipe)
        }

        let tap = UITapGestureRecognizer(target: self, action: #selector(sheetTapped))
        tap.cancelsTouchesInView = false
        sheet.addGestureRecognizer(tap)
        self.sheet = sheet

        addSubview(handle)

        NSLayoutConstraint.activate([
            handle.leadingAnchor.constraint(equalTo: leadingAnchor),
            handle.trailingAnchor.constraint(equalTo: trailingAnchor),
            handle.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
            handle.heightAnchor.constraint(equalToConstant: 44),
            sheet.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            sheet.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            sheet.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor)
        ])
    }

    private func makeSheet() -> UIView {
        let sheet = UIView()
        sheet.translatesAutoresizingMaskIntoConstraints = false
        sheet.layer.cornerRadius = 34
        sheet.layer.shadowColor = UIColor.black.cgColor
        sheet.layer.shadowOpacity = 0.35
        sheet.layer.shadowOffset = CGSize(width: 0, height: 4)
        sheet.layer.shadowRadius = 10

        let glass = SheetGlassView()
        glass.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(glass)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        glass.contentView.addSubview(scroll)

        let content = UIStackView(arrangedSubviews: [makeGrabber(), makeBody(), makeActions()])
        content.axis = .vertical
        content.spacing = 16
        content.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(content)

        let preferredHeight = scroll.heightAnchor.constraint(equalTo: content.heightAnchor, constant: 30)
        preferredHeight.priority = .defaultHigh

        NSLayoutConstraint.activate([
            sheet.topAnchor.constraint(greaterThanOrEqualTo: safeAreaLayoutGuide.topAnchor, constant: 8),
            glass.topAnchor.constraint(equalTo: sheet.topAnchor),
            glass.bottomAnchor.constraint(equalTo: sheet.bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: glass.contentView.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 6),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
            content.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            preferredHeight
        ])

        return sheet
    }

    private func makeGrabber() -> UIView {
        let area = UIView()
        let grabber = UIView()
        grabber.backgroundColor = Style.grabber
        grabber.layer.cornerRadius = 2.5
        grabber.translatesAutoresizingMaskIntoConstraints = false
        area.addSubview(grabber)

        NSLayoutConstraint.activate([
            grabber.widthAnchor.constraint(equalToConstant: 36),
            grabber.heightAnchor.constraint(equalToConstant: 5),
            grabber.topAnchor.constraint(equalTo: area.topAnchor),
            grabber.bottomAnchor.constraint(equalTo: area.bottomAnchor, constant: -4),
            grabber.centerXAnchor.constraint(equalTo: area.centerXAnchor)
        ])

        return area
    }

    private func makeBody() -> UIView {
        let mark = UIImageView(image: UIImage(named: "LogoMark")?.withRenderingMode(.alwaysTemplate))
        mark.tintColor = Style.primary
        mark.contentMode = .scaleAspectFit

        let wordmark = label("HG ART", font: orbitron("Orbitron-Regular", size: 9.6), color: Style.primary, kern: 4)

        let logo = UIStackView(arrangedSubviews: [mark, wordmark])
        logo.axis = .vertical
        logo.alignment = .center
        logo.spacing = 11.2

        let illustration = SheetBorderView()
        illustration.backgroundColor = Style.controlFill
        illustration.layer.cornerRadius = 28
        illustration.layer.borderWidth = 1

        let scan = illustrationIcon
        scan.image = UIImage(named: pages[0].icon)?.withRenderingMode(.alwaysTemplate)
        scan.tintColor = Style.primary
        scan.translatesAutoresizingMaskIntoConstraints = false
        illustration.addSubview(scan)

        let title = titleLabel
        title.textAlignment = .center
        title.font = UIFont(name: "CormorantGaramond-Medium", size: 30) ?? .systemFont(ofSize: 30, weight: .medium)
        title.textColor = Style.primary
        title.text = pages[0].title

        let message = messageLabel
        message.textAlignment = .center
        message.font = .systemFont(ofSize: 15)
        message.textColor = Style.secondary
        message.numberOfLines = 0
        message.text = pages[0].message

        for page in pages {
            let sizingLabel = UILabel()
            sizingLabel.font = message.font
            sizingLabel.numberOfLines = 0
            sizingLabel.text = page.message
            sizingLabel.isHidden = true
            sizingLabel.translatesAutoresizingMaskIntoConstraints = false
            message.addSubview(sizingLabel)
            NSLayoutConstraint.activate([
                sizingLabel.widthAnchor.constraint(equalTo: message.widthAnchor),
                message.heightAnchor.constraint(greaterThanOrEqualTo: sizingLabel.heightAnchor)
            ])
        }

        let body = UIStackView(arrangedSubviews: [logo, illustration, title, message, makeDots()])
        body.axis = .vertical
        body.alignment = .center
        body.spacing = 16
        body.isLayoutMarginsRelativeArrangement = true
        body.layoutMargins = UIEdgeInsets(top: 8, left: 24, bottom: 0, right: 24)

        NSLayoutConstraint.activate([
            mark.widthAnchor.constraint(equalToConstant: 50.164),
            mark.heightAnchor.constraint(equalToConstant: 23.251),
            illustration.widthAnchor.constraint(equalToConstant: 96),
            illustration.heightAnchor.constraint(equalToConstant: 96),
            scan.widthAnchor.constraint(equalToConstant: 48),
            scan.heightAnchor.constraint(equalToConstant: 48),
            scan.centerXAnchor.constraint(equalTo: illustration.centerXAnchor),
            scan.centerYAnchor.constraint(equalTo: illustration.centerYAnchor),
            message.widthAnchor.constraint(equalTo: body.widthAnchor, constant: -48)
        ])

        return body
    }

    private func makeDots() -> UIView {
        let active = UIView()
        active.backgroundColor = Style.primary
        let dots = [active, UIView(), UIView()]
        dots.dropFirst().forEach { $0.backgroundColor = Style.grabber }

        let stack = UIStackView(arrangedSubviews: dots)
        stack.spacing = 6
        dotViews = dots

        for (index, dot) in dots.enumerated() {
            dot.layer.cornerRadius = 3
            let width = dot.widthAnchor.constraint(equalToConstant: index == 0 ? 20 : 6)
            width.isActive = true
            dotWidths.append(width)
            dot.heightAnchor.constraint(equalToConstant: 6).isActive = true
        }

        return stack
    }

    @objc private func swiped(_ gesture: UISwipeGestureRecognizer) {
        switch gesture.direction {
        case .down: setCollapsed(true)
        case .up: setCollapsed(false)
        default: changePage(by: gesture.direction == .left ? 1 : -1)
        }
    }

    @objc private func sheetTapped() {
        if isCollapsed { setCollapsed(false) }
    }

    // Sheet slides off-screen; only a handle bar stays above the home indicator.
    private func setCollapsed(_ collapsed: Bool) {
        guard let sheet, collapsed != isCollapsed else { return }

        isCollapsed = collapsed
        if collapsed { onCollapse?() }
        let offset = collapsed ? sheet.bounds.height + 40 : 0
        handle.isHidden = false

        UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.9, initialSpringVelocity: 0, options: []) {
            sheet.transform = CGAffineTransform(translationX: 0, y: offset)
            self.handle.alpha = collapsed ? 1 : 0
        } completion: { _ in
            self.handle.isHidden = !self.isCollapsed
        }
    }

    private func makeHandle() -> UIView {
        let area = UIView()
        area.translatesAutoresizingMaskIntoConstraints = false
        area.alpha = 0
        area.isHidden = true

        let bar = UIView()
        bar.backgroundColor = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
        bar.layer.cornerRadius = 2.5
        bar.translatesAutoresizingMaskIntoConstraints = false
        area.addSubview(bar)

        NSLayoutConstraint.activate([
            bar.widthAnchor.constraint(equalToConstant: 134),
            bar.heightAnchor.constraint(equalToConstant: 5),
            bar.centerXAnchor.constraint(equalTo: area.centerXAnchor),
            bar.bottomAnchor.constraint(equalTo: area.bottomAnchor, constant: -8)
        ])

        for direction in [UISwipeGestureRecognizer.Direction.up] {
            let swipe = UISwipeGestureRecognizer(target: self, action: #selector(swiped(_:)))
            swipe.direction = direction
            area.addGestureRecognizer(swipe)
        }

        area.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTapped)))

        return area
    }

    @objc private func handleTapped() { setCollapsed(false) }

    private func changePage(by delta: Int) {
        guard !isCollapsed else { return }

        let next = pageIndex + delta
        guard pages.indices.contains(next) else { return }

        pageIndex = next
        let page = pages[next]

        UIView.transition(with: self, duration: 0.2, options: .transitionCrossDissolve, animations: {
            self.illustrationIcon.image = UIImage(named: page.icon)?.withRenderingMode(.alwaysTemplate)
            self.titleLabel.text = page.title
            self.messageLabel.text = page.message

            for (index, dot) in self.dotViews.enumerated() {
                dot.backgroundColor = index == next ? Style.primary : Style.grabber
                self.dotWidths[index].constant = index == next ? 20 : 6
            }

            self.layoutIfNeeded()
        })
    }

    private func makeActions() -> UIView {
        let start = UIButton(type: .custom)
        start.backgroundColor = Style.primary
        start.layer.cornerRadius = 25
        start.setAttributedTitle(buttonTitle("Start scanning", color: Style.onPrimary), for: .normal)
        start.setImage(UIImage(named: "IconScan")?.withRenderingMode(.alwaysTemplate), for: .normal)
        start.tintColor = Style.onPrimary
        var configuration = start.configuration ?? .plain()
        configuration.imagePadding = 8
        start.configuration = configuration
        start.addTarget(self, action: #selector(startTapped), for: .touchUpInside)

        let how = UIButton(type: .custom)
        how.setAttributedTitle(buttonTitle("How it works", color: Style.primary), for: .normal)
        how.addTarget(self, action: #selector(howTapped), for: .touchUpInside)

        let caption = label("Camera & microphone are used only while scanning.",
                            font: .systemFont(ofSize: 12), color: Style.secondary, kern: 0)
        caption.numberOfLines = 0

        let actions = UIStackView(arrangedSubviews: [start, how, caption])
        actions.axis = .vertical
        actions.spacing = 4
        actions.isLayoutMarginsRelativeArrangement = true
        actions.layoutMargins = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)

        start.heightAnchor.constraint(equalToConstant: 50).isActive = true
        how.heightAnchor.constraint(equalToConstant: 50).isActive = true

        return actions
    }

    private func buttonTitle(_ text: String, color: UIColor) -> NSAttributedString {
        NSAttributedString(string: text.uppercased(), attributes: [
            .font: orbitron("Orbitron-Medium", size: 12),
            .foregroundColor: color,
            .kern: 2
        ])
    }

    private func orbitron(_ name: String, size: CGFloat) -> UIFont {
        UIFont(name: name, size: size) ?? UIFont(name: "Orbitron-Regular", size: size) ?? .systemFont(ofSize: size)
    }

    private func label(_ text: String, font: UIFont, color: UIColor, kern: CGFloat) -> UILabel {
        let label = UILabel()
        label.textAlignment = .center
        label.attributedText = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .kern: kern])

        return label
    }

    @objc private func startTapped() { onStartScanning?() }

    @objc private func howTapped() { onHowItWorks?() }

    func present() {
        layoutIfNeeded()
        guard let sheet else { return }
        sheet.transform = CGAffineTransform(translationX: 0, y: sheet.bounds.height + 40)
        UIView.animate(withDuration: 0.3) { sheet.transform = .identity }
    }

    func dismiss() {
        UIView.animate(withDuration: 0.3, animations: {
            self.alpha = 0
            if let sheet = self.sheet {
                sheet.transform = CGAffineTransform(translationX: 0, y: sheet.bounds.height + 40)
            }
        }, completion: { _ in
            self.removeFromSuperview()
        })
    }
}

/// Dark warm gradient plus scrim; stands in for the blurred camera feed because camera access is not granted yet.
private final class BackdropView: UIView {

    override class var layerClass: AnyClass { CAGradientLayer.self }

    init(frame: CGRect, autoresizing: Bool) {
        super.init(frame: frame)

        if autoresizing { autoresizingMask = [.flexibleWidth, .flexibleHeight] }

        let gradient = layer as! CAGradientLayer
        gradient.colors = [
            UIColor(red: 0x52 / 255, green: 0x4d / 255, blue: 0x47 / 255, alpha: 1).cgColor,
            UIColor(red: 0x33 / 255, green: 0x30 / 255, blue: 0x2e / 255, alpha: 1).cgColor,
            UIColor(red: 0x1f / 255, green: 0x1c / 255, blue: 0x1a / 255, alpha: 1).cgColor
        ]
        gradient.locations = [0, 0.7, 1]

        let scrim = UIView(frame: bounds)
        scrim.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scrim.backgroundColor = UIColor(white: 0, alpha: 0.45)
        addSubview(scrim)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

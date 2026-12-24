import UIKit
import AVFoundation
import ImageIO

private struct ArtworkDescriptionResponse: Decodable {
    struct Data: Decodable {
        struct Product: Decodable {
            let description: String
        }
        let product: Product?
    }
    let data: Data?
    let errors: [GraphQLError]?

    struct GraphQLError: Decodable {
        let message: String
    }
}

private final class ArtworkSheetView: UIView {
    private var shadowBounds = CGRect.null

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds != shadowBounds else { return }
        shadowBounds = bounds
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 34).cgPath
    }
}

final class ArtworkInfoView: UIView, UIGestureRecognizerDelegate {
    private enum Style {
        static let primary = AppTheme.primary
        static let secondary = AppTheme.secondary
        static let stroke = AppTheme.stroke
    }

    var onClose: (() -> Void)?
    var onExpand: ((String) -> Void)?
    var onCollapse: (() -> Void)?
    var onSave: ((ARTarget) -> Void)?
    var onShare: ((ARTarget, UIView) -> Void)?
    var onWebsite: (() -> Void)?
    var onProduct: ((ARTarget) -> Void)?
    var onAbout: ((ARTarget) -> Void)?
    var onHowItWorks: (() -> Void)?
    var onReplayIntro: (() -> Void)?
    var onAutoplaySoundChanged: (() -> Void)?

    private let sheet = ArtworkSheetView()
    private let scrollView = UIScrollView()
    private let topStack = UIStackView()
    private let thumbnail = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let slider = UISlider()
    private let elapsedLabel = UILabel()
    private let durationLabel = UILabel()
    private let soundSwitch = UISwitch()
    private let saveButton = UIButton(type: .custom)
    private var saveIcon: UIImageView?
    private var saveLabel: UILabel?
    private let shareButton = UIButton(type: .custom)
    private var shareLabel: UILabel?
    private let productButton = UIButton(type: .custom)
    private let productRow = UIButton(type: .custom)
    private var heightConstraint: NSLayoutConstraint!
    private var player: AVQueuePlayer?
    private var timeObserver: Any?
    private var descriptionTask: Task<Void, Never>?
    private var target: ARTarget
    private var expanded = false
    private var measuredWidth: CGFloat = 0
    private var mediumHeight: CGFloat = 0
    private var dragHeight: CGFloat?
    private var isSaved = false
    private var isSaving = false
    private var isPreparingShare = false

    init(frame: CGRect, target: ARTarget, player: AVQueuePlayer, imageURL: URL?) {
        self.target = target
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0, alpha: 0.45)
        setup()
        updateArtwork(target, player: player, imageURL: imageURL)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        let backdrop = UITapGestureRecognizer(target: self, action: #selector(backdropTapped(_:)))
        backdrop.delegate = self
        addGestureRecognizer(backdrop)

        sheet.translatesAutoresizingMaskIntoConstraints = false
        sheet.layer.shadowColor = UIColor.black.cgColor
        sheet.layer.shadowOpacity = 0.35
        sheet.layer.shadowOffset = CGSize(width: 0, height: 4)
        sheet.layer.shadowRadius = 20
        addSubview(sheet)

        let glass = SheetGlassView()
        glass.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(glass)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.isScrollEnabled = false
        glass.contentView.addSubview(scrollView)

        topStack.axis = .vertical
        topStack.spacing = 12
        topStack.addArrangedSubview(makeGrabber())
        topStack.addArrangedSubview(makeHeader())
        topStack.addArrangedSubview(makeProgress())
        topStack.addArrangedSubview(makeActions())
        topStack.addArrangedSubview(inset(productButton, horizontal: 16))
        configureProductButton()

        let content = UIStackView(arrangedSubviews: [
            topStack,
            makeDivider(),
            inset(makeOverline("ABOUT THIS ARTWORK"), horizontal: 20),
            inset(descriptionLabel, horizontal: 20),
            makeRow(icon: "IconExternalLink", title: "About the artist", action: #selector(aboutTapped)),
            productRow,
            makeDivider(),
            inset(makeOverline("APP"), horizontal: 20),
            makeRow(icon: "IconDetails", title: "How it works", action: #selector(howTapped)),
            makeRow(icon: "IconReplay", title: "Replay intro", action: #selector(replayTapped)),
            makeSoundRow(),
            makeVersionLabel()
        ])
        content.axis = .vertical
        content.spacing = 12
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)

        descriptionLabel.font = .systemFont(ofSize: 15)
        descriptionLabel.textColor = Style.secondary
        descriptionLabel.numberOfLines = 0
        configureRow(productRow, icon: "IconExternalLink", title: "View on website", action: #selector(productTapped))

        let pan = UIPanGestureRecognizer(target: self, action: #selector(sheetPanned(_:)))
        pan.delegate = self
        sheet.addGestureRecognizer(pan)
        scrollView.panGestureRecognizer.require(toFail: pan)

        heightConstraint = sheet.heightAnchor.constraint(equalToConstant: 360)
        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            sheet.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            sheet.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            heightConstraint,
            glass.topAnchor.constraint(equalTo: sheet.topAnchor),
            glass.bottomAnchor.constraint(equalTo: sheet.bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: glass.contentView.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: glass.contentView.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: glass.contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: glass.contentView.trailingAnchor),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -34),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor)
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 16 else { return }
        let availableHeight = max(0, bounds.height - safeAreaInsets.top - 10)
        let width = bounds.width - 16
        if measuredWidth != width {
            let size = CGSize(width: width, height: UIView.layoutFittingCompressedSize.height)
            mediumHeight = topStack.systemLayoutSizeFitting(
                size, withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
            ).height + 34
            measuredWidth = width
        }
        let desiredHeight = min(availableHeight, dragHeight ?? (expanded ? availableHeight : mediumHeight))
        if abs(heightConstraint.constant - desiredHeight) > 0.5 {
            heightConstraint.constant = desiredHeight
        }
    }

    func updateArtwork(_ target: ARTarget, player: AVQueuePlayer, imageURL: URL?) {
        if self.player === player, self.target.id == target.id { return }
        removeTimeObserver()
        descriptionTask?.cancel()
        self.target = target
        self.player = player
        titleLabel.text = target.title ?? target.name
        subtitleLabel.text = target.subtitle
        subtitleLabel.isHidden = target.subtitle?.isEmpty != false
        measuredWidth = 0
        setNeedsLayout()
        isSaved = AppSettings.isArtworkSaved(target.id)
        updateTransferControls()
        let hasProduct = target.productURL != nil
        productButton.isEnabled = hasProduct
        productRow.isEnabled = hasProduct
        productButton.alpha = hasProduct ? 1 : 0.4
        productRow.alpha = hasProduct ? 1 : 0.4
        loadThumbnail(imageURL, targetID: target.id)
        loadDescription(for: target)
        updateProgress()
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
        ) { [weak self] _ in
            self?.updateProgress()
        }
    }

    func setSavingVideo(_ saving: Bool) {
        isSaving = saving
        updateTransferControls()
    }

    func setPreparingShare(_ preparing: Bool) {
        isPreparingShare = preparing
        updateTransferControls()
    }

    func artworkSaved(_ targetID: String) {
        guard target.id == targetID else { return }
        isSaved = true
        updateTransferControls()
    }

    private func updateTransferControls() {
        let busy = isSaving || isPreparingShare
        saveButton.isEnabled = !busy && !isSaved
        saveButton.alpha = busy && !isSaved ? 0.6 : 1
        saveIcon?.image = UIImage(named: isSaved ? "IconFavoriteFilled" : "IconFavorite")?.withRenderingMode(.alwaysTemplate)
        saveLabel?.text = isSaving ? "Saving…" : "Save"
        saveButton.accessibilityValue = isSaving ? "Saving video" : (isSaved ? "Saved" : "Not saved")
        shareButton.isEnabled = !busy
        shareButton.alpha = busy ? 0.6 : 1
        shareLabel?.text = isPreparingShare ? "Preparing…" : "Share"
        shareButton.accessibilityValue = isPreparingShare ? "Preparing video" : nil
    }

    private func makeGrabber() -> UIView {
        let area = UIView()
        area.heightAnchor.constraint(equalToConstant: 20).isActive = true
        let grabber = UIView()
        grabber.backgroundColor = AppTheme.grabber
        grabber.layer.cornerRadius = 2.5
        grabber.translatesAutoresizingMaskIntoConstraints = false
        area.addSubview(grabber)
        NSLayoutConstraint.activate([
            grabber.widthAnchor.constraint(equalToConstant: 36),
            grabber.heightAnchor.constraint(equalToConstant: 5),
            grabber.centerXAnchor.constraint(equalTo: area.centerXAnchor),
            grabber.topAnchor.constraint(equalTo: area.topAnchor, constant: 6)
        ])
        return area
    }

    private func makeHeader() -> UIView {
        thumbnail.backgroundColor = AppTheme.controlFill
        thumbnail.contentMode = .scaleAspectFill
        thumbnail.clipsToBounds = true
        thumbnail.layer.cornerRadius = 8
        thumbnail.widthAnchor.constraint(equalToConstant: 48).isActive = true
        thumbnail.heightAnchor.constraint(equalToConstant: 64).isActive = true

        titleLabel.font = UIFont(name: "CormorantGaramond-SemiBold", size: 21) ?? .systemFont(ofSize: 21, weight: .semibold)
        titleLabel.textColor = Style.primary
        subtitleLabel.font = .systemFont(ofSize: 12)
        subtitleLabel.textColor = Style.secondary
        let labels = UIStackView(arrangedSubviews: [makeOverline("NOW PLAYING · AR"), titleLabel, subtitleLabel])
        labels.axis = .vertical
        labels.spacing = 2
        let row = UIStackView(arrangedSubviews: [thumbnail, labels])
        row.alignment = .center
        row.spacing = 14
        return inset(row, horizontal: 20)
    }

    private func makeProgress() -> UIView {
        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.minimumTrackTintColor = Style.primary
        slider.maximumTrackTintColor = AppTheme.grabber
        slider.thumbTintColor = .white
        let thumb = UIGraphicsImageRenderer(size: CGSize(width: 12, height: 12)).image { _ in
            UIColor.white.setFill()
            UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: 12, height: 12)).fill()
        }
        slider.setThumbImage(thumb, for: .normal)
        slider.accessibilityLabel = "Video position"
        slider.addTarget(self, action: #selector(progressChanged), for: .valueChanged)
        for label in [elapsedLabel, durationLabel] {
            label.font = .systemFont(ofSize: 12)
            label.textColor = Style.secondary
            label.text = "0:00"
        }
        let times = UIStackView(arrangedSubviews: [elapsedLabel, durationLabel])
        times.distribution = .equalSpacing
        let stack = UIStackView(arrangedSubviews: [slider, times])
        stack.axis = .vertical
        stack.spacing = 0
        return inset(stack, horizontal: 20)
    }

    private func makeActions() -> UIView {
        configureTile(saveButton, title: "Save", iconName: "IconFavorite", action: #selector(saveTapped))
        configureTile(shareButton, title: "Share", iconName: "IconShare", action: #selector(shareTapped))
        let website = makeTile(title: "Website", iconName: "IconExternalLink", action: #selector(websiteTapped))
        let row = UIStackView(arrangedSubviews: [saveButton, shareButton, website])
        row.spacing = 8
        row.distribution = .fillEqually
        return inset(row, horizontal: 16)
    }

    private func makeTile(title: String, iconName: String, action: Selector) -> UIButton {
        let button = UIButton(type: .custom)
        configureTile(button, title: title, iconName: iconName, action: action)
        return button
    }

    private func configureTile(_ button: UIButton, title: String, iconName: String, action: Selector) {
        button.backgroundColor = AppTheme.controlFill
        button.layer.cornerRadius = 12
        button.heightAnchor.constraint(equalToConstant: 72).isActive = true
        button.accessibilityLabel = title
        button.addTarget(self, action: action, for: .touchUpInside)
        let icon = UIImageView(image: UIImage(named: iconName)?.withRenderingMode(.alwaysTemplate))
        icon.tintColor = Style.primary
        icon.contentMode = .scaleAspectFit
        icon.heightAnchor.constraint(equalToConstant: 24).isActive = true
        icon.widthAnchor.constraint(equalToConstant: 24).isActive = true
        let label = UILabel()
        label.text = title
        label.textColor = Style.primary
        label.font = .systemFont(ofSize: 12)
        if button === saveButton {
            saveIcon = icon
            saveLabel = label
        } else if button === shareButton {
            shareLabel = label
        }
        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 6
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: button.centerYAnchor)
        ])
    }

    private func configureProductButton() {
        productButton.backgroundColor = Style.primary
        productButton.layer.cornerRadius = 25
        productButton.heightAnchor.constraint(equalToConstant: 50).isActive = true
        productButton.setAttributedTitle(NSAttributedString(string: "REGISTER INTEREST", attributes: [
            .font: UIFont(name: "Orbitron-Medium", size: 12) ?? UIFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: AppTheme.onPrimary,
            .kern: 2
        ]), for: .normal)
        productButton.addTarget(self, action: #selector(productTapped), for: .touchUpInside)
    }

    private func makeRow(icon: String, title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .custom)
        configureRow(button, icon: icon, title: title, action: action)
        return button
    }

    private func configureRow(_ button: UIButton, icon: String, title: String, action: Selector, accessory: UIView? = nil) {
        button.accessibilityLabel = title
        button.heightAnchor.constraint(equalToConstant: 52).isActive = true
        button.addTarget(self, action: action, for: .touchUpInside)
        let image = UIImageView(image: UIImage(named: icon)?.withRenderingMode(.alwaysTemplate))
        image.tintColor = Style.primary
        image.contentMode = .scaleAspectFit
        image.widthAnchor.constraint(equalToConstant: 24).isActive = true
        image.heightAnchor.constraint(equalToConstant: 24).isActive = true
        let label = UILabel()
        label.text = title
        label.textColor = Style.primary
        label.font = .systemFont(ofSize: 15)
        let arrow = UIImageView(image: UIImage(named: "IconArrowRight")?.withRenderingMode(.alwaysTemplate))
        arrow.tintColor = Style.primary
        arrow.contentMode = .scaleAspectFit
        arrow.widthAnchor.constraint(equalToConstant: 18).isActive = true
        arrow.heightAnchor.constraint(equalToConstant: 18).isActive = true
        let row = UIStackView(arrangedSubviews: [image, label, accessory ?? arrow])
        row.spacing = 12
        row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 26),
            row.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -26),
            row.centerYAnchor.constraint(equalTo: button.centerYAnchor)
        ])
    }

    private func makeSoundRow() -> UIView {
        soundSwitch.isUserInteractionEnabled = false
        soundSwitch.onTintColor = Style.primary
        soundSwitch.setOn(AppSettings.autoplaySound, animated: false)
        soundSwitch.thumbTintColor = soundSwitch.isOn ? AppTheme.onPrimary : nil
        let row = UIButton(type: .custom)
        configureRow(row, icon: "IconSound", title: "Autoplay sound", action: #selector(soundTapped), accessory: soundSwitch)
        row.accessibilityValue = soundSwitch.isOn ? "On" : "Off"
        return row
    }

    private func makeOverline(_ text: String) -> UILabel {
        let label = UILabel()
        label.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont(name: "Orbitron-Regular", size: 10) ?? UIFont.systemFont(ofSize: 10),
            .foregroundColor: Style.secondary,
            .kern: 2.5
        ])
        return label
    }

    private func makeDivider() -> UIView {
        let line = UIView()
        line.backgroundColor = Style.stroke
        line.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return inset(line, horizontal: 20)
    }

    private func makeVersionLabel() -> UILabel {
        let label = UILabel()
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        label.text = "HG Art · version \(version)"
        label.textAlignment = .center
        label.textColor = Style.secondary
        label.font = .systemFont(ofSize: 12)
        return label
    }

    private func inset(_ view: UIView, horizontal: CGFloat) -> UIView {
        let container = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: horizontal),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -horizontal),
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        return container
    }

    private func loadThumbnail(_ url: URL?, targetID: String) {
        thumbnail.image = nil
        guard let url else { return }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 192
            ]
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return }
            DispatchQueue.main.async {
                guard let self, self.target.id == targetID else { return }
                self.thumbnail.image = UIImage(cgImage: image)
            }
        }
    }

    private func loadDescription(for target: ARTarget) {
        guard let productURL = target.productURL,
              let apiURL = URL(string: "/shop-api/", relativeTo: productURL)?.absoluteURL else {
            descriptionLabel.text = "Artwork details are unavailable."
            return
        }
        descriptionLabel.text = "Loading artwork details…"
        descriptionTask = Task { [weak self] in
            do {
                var request = URLRequest(url: apiURL)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: [
                    "query": "query Artwork($slug: String!) { product(slug: $slug) { description } }",
                    "variables": ["slug": productURL.lastPathComponent]
                ])
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw URLError(.badServerResponse)
                }
                let result = try JSONDecoder().decode(ArtworkDescriptionResponse.self, from: data)
                guard result.errors?.isEmpty != false, let html = result.data?.product?.description else {
                    throw URLError(.cannotParseResponse)
                }
                let (text, decoded) = try await Task.detached(priority: .userInitiated) {
                    let text = html
                        .replacingOccurrences(of: "(?i)<br\\s*/?>|</p\\s*>", with: "\n", options: .regularExpression)
                        .replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
                    guard text.contains("&") else { return (text, text) }
                    let entities = [
                        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'",
                        "nbsp": "\u{00a0}", "mdash": "—", "ndash": "–", "hellip": "…",
                        "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”",
                        "copy": "©", "trade": "™"
                    ]
                    let regex = try NSRegularExpression(pattern: "&(#(?:[xX][0-9a-fA-F]+|[0-9]+)|[a-zA-Z][a-zA-Z0-9]+);")
                    let original = text as NSString
                    let decoded = NSMutableString(string: text)
                    let matches = regex.matches(in: text, range: NSRange(location: 0, length: original.length))
                    for match in matches.reversed() {
                        let name = original.substring(with: match.range(at: 1))
                        var replacement = entities[name]
                        if name.hasPrefix("#") {
                            let hex = name.hasPrefix("#x") || name.hasPrefix("#X")
                            let digits = name.dropFirst(hex ? 2 : 1)
                            if let value = UInt32(digits, radix: hex ? 16 : 10),
                               value > 0, !(0x80...0x9f).contains(value),
                               let scalar = UnicodeScalar(value) {
                                replacement = String(scalar)
                            }
                        }
                        if let replacement {
                            decoded.replaceCharacters(in: match.range, with: replacement)
                        }
                    }
                    return (text, decoded as String)
                }.value
                guard !Task.isCancelled, self?.target.id == target.id else { return }
                let description: String
                if decoded.range(of: "&(?:[a-zA-Z][a-zA-Z0-9]+|#[0-9]+|#[xX][0-9a-fA-F]+);?", options: .regularExpression) != nil {
                    let attributed = try NSAttributedString(
                        data: Data(text.utf8),
                        options: [.documentType: NSAttributedString.DocumentType.html, .characterEncoding: String.Encoding.utf8.rawValue],
                        documentAttributes: nil
                    )
                    description = attributed.string.trimmingCharacters(in: .whitespacesAndNewlines)
                } else {
                    description = decoded.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                self?.descriptionLabel.text = description.isEmpty ? "Artwork details are unavailable." : description
            } catch {
                guard !Task.isCancelled, self?.target.id == target.id else { return }
                self?.descriptionLabel.text = "Artwork details are unavailable. Check your connection."
            }
        }
    }

    private func updateProgress() {
        guard let player else { return }
        let current = CMTimeGetSeconds(player.currentTime())
        let duration = player.currentItem.map { CMTimeGetSeconds($0.duration) } ?? .nan
        let validDuration = duration.isFinite && duration > 0
        slider.isEnabled = validDuration
        if !slider.isTracking {
            slider.value = validDuration && current.isFinite ? Float(max(0, min(1, current / duration))) : 0
        }
        elapsedLabel.text = formatTime(current)
        durationLabel.text = formatTime(duration)
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0, seconds < Double(Int.max) else { return "0:00" }
        let value = Int(seconds)
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    private func removeTimeObserver() {
        if let timeObserver, let player { player.removeTimeObserver(timeObserver) }
        timeObserver = nil
    }

    @objc private func progressChanged() {
        guard let player, let item = player.currentItem else { return }
        let duration = CMTimeGetSeconds(item.duration)
        guard duration.isFinite, duration > 0 else { return }
        player.seek(to: CMTime(seconds: duration * Double(slider.value), preferredTimescale: 600))
    }

    @objc private func saveTapped() { onSave?(target) }
    @objc private func shareTapped() { onShare?(target, shareButton) }
    @objc private func websiteTapped() { onWebsite?() }
    @objc private func productTapped() { onProduct?(target) }
    @objc private func aboutTapped() { onAbout?(target) }
    @objc private func howTapped() { onHowItWorks?() }
    @objc private func replayTapped() { onReplayIntro?() }

    @objc private func soundTapped(_ sender: UIButton) {
        soundSwitch.setOn(!soundSwitch.isOn, animated: true)
        soundSwitch.thumbTintColor = soundSwitch.isOn ? AppTheme.onPrimary : nil
        sender.accessibilityValue = soundSwitch.isOn ? "On" : "Off"
        AppSettings.autoplaySound = soundSwitch.isOn
        onAutoplaySoundChanged?()
    }

    @objc private func backdropTapped(_ gesture: UITapGestureRecognizer) {
        guard !sheet.frame.contains(gesture.location(in: self)) else { return }
        onClose?()
    }

    @objc private func sheetPanned(_ gesture: UIPanGestureRecognizer) {
        let offset = gesture.translation(in: self).y
        switch gesture.state {
        case .began:
            layoutIfNeeded()
        case .changed:
            if !expanded {
                let availableHeight = max(0, bounds.height - safeAreaInsets.top - 10)
                let height = min(availableHeight, mediumHeight + max(0, -offset))
                dragHeight = height
                heightConstraint.constant = height
                layoutIfNeeded()
            }
            sheet.transform = CGAffineTransform(translationX: 0, y: max(0, offset))
        case .ended:
            let velocity = gesture.velocity(in: self).y
            if offset > 80 || velocity > 800 {
                if expanded {
                    expanded = false
                    scrollView.isScrollEnabled = false
                    scrollView.setContentOffset(.zero, animated: false)
                    onCollapse?()
                } else {
                    onClose?()
                    return
                }
            } else if !expanded && (offset < -60 || velocity < -800) {
                expanded = true
                scrollView.isScrollEnabled = true
                onExpand?(target.id)
            }
            dragHeight = nil
            setNeedsLayout()
            UIView.animate(withDuration: 0.25) {
                self.sheet.transform = .identity
                self.layoutIfNeeded()
            }
        case .cancelled, .failed:
            dragHeight = nil
            setNeedsLayout()
            UIView.animate(withDuration: 0.25) {
                self.sheet.transform = .identity
                self.layoutIfNeeded()
            }
        default:
            break
        }
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: sheet)
        guard abs(velocity.y) > abs(velocity.x) else { return false }
        return !expanded || (velocity.y > 0 && scrollView.contentOffset.y <= 0)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer is UITapGestureRecognizer else { return true }
        return !sheet.frame.contains(touch.location(in: self))
    }

    func dismiss(completion: (() -> Void)? = nil) {
        descriptionTask?.cancel()
        removeTimeObserver()
        UIView.animate(withDuration: 0.25, animations: {
            self.alpha = 0
            self.sheet.transform = CGAffineTransform(translationX: 0, y: self.sheet.bounds.height)
        }, completion: { _ in
            self.removeFromSuperview()
            completion?()
        })
    }

    func present() {
        layoutIfNeeded()
        sheet.transform = CGAffineTransform(translationX: 0, y: sheet.bounds.height)
        alpha = 0
        UIView.animate(withDuration: 0.25) {
            self.alpha = 1
            self.sheet.transform = .identity
        }
    }

    deinit {
        descriptionTask?.cancel()
        removeTimeObserver()
    }
}

import UIKit

private struct ArtistCollectionResponse: Decodable {
    struct Data: Decodable {
        struct Product: Decodable {
            struct Collection: Decodable {
                let id: String
                let name: String
                let slug: String
            }
            let collections: [Collection]
        }
        let product: Product?
    }
    let data: Data?
    let errors: [GraphQLError]?
}

private struct ArtistSearchResponse: Decodable {
    struct Data: Decodable {
        struct Search: Decodable {
            struct Item: Decodable {
                struct Asset: Decodable { let preview: URL }
                let productName: String
                let slug: String
                let productAsset: Asset?
            }
            let totalItems: Int
            let items: [Item]
        }
        let search: Search
    }
    let data: Data?
    let errors: [GraphQLError]?
}

private struct GraphQLError: Decodable {
    let message: String
}

/// Artist profile sheet shown from the Info menu or while an AR artwork is displayed.
final class ArtistInfoView: UIView, UIGestureRecognizerDelegate {

    private enum Style {
        static let primary = AppTheme.primary
        static let onPrimary = AppTheme.onPrimary
        static let secondary = AppTheme.secondary
        static let stroke = AppTheme.stroke
    }

    var onBack: (() -> Void)?
    var onOpenURL: ((URL) -> Void)?

    private let backdrop = UIView()
    private let sheet = UIView()
    private let glass = SheetGlassView()
    private let grabberArea = UIView()
    private let scrollView = UIScrollView()
    private let artworkStack = UIStackView()
    private let artworkStatus = UILabel()
    private let collectionTitle = UILabel()
    private lazy var collectionButton = makeActionButton(
        title: "Explore the collection", style: .filled, action: #selector(collectionTapped)
    )
    private var collectionURL: URL?
    private var artworkTask: Task<Void, Never>?
    private var target: ARTarget?
    private let returnToArtwork: Bool

    init(frame: CGRect, target: ARTarget?, returnToArtwork: Bool) {
        self.target = target
        self.returnToArtwork = returnToArtwork
        super.init(frame: frame)
        backgroundColor = .clear
        setup()
        loadArtworks()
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
        backdrop.backgroundColor = UIColor(white: 0, alpha: 0.25)
        addSubview(backdrop)

        sheet.translatesAutoresizingMaskIntoConstraints = false
        sheet.layer.shadowColor = UIColor.black.cgColor
        sheet.layer.shadowOpacity = 0.35
        sheet.layer.shadowOffset = CGSize(width: 0, height: 4)
        sheet.layer.shadowRadius = 20
        addSubview(sheet)

        glass.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(glass)

        let grabber = UIView()
        grabber.backgroundColor = AppTheme.grabber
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
        backButton.accessibilityLabel = returnToArtwork ? "Back to Artwork" : "Back to Info"
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)

        let backIcon = UIImageView(image: UIImage(systemName: "arrow.left"))
        backIcon.tintColor = Style.primary
        backIcon.contentMode = .scaleAspectFit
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

        let label = makeOverline(returnToArtwork ? "ARTWORK" : "INFO")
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
            makeActionButton(title: "Read the full story", style: .outline, icon: "IconExternalLink", action: #selector(storyTapped)),
            collectionTitle,
            makeArtworkCarousel(),
            makeSocialLinks(),
            collectionButton,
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

        let stack = artworkStack
        stack.axis = .horizontal
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        artworkStatus.font = .systemFont(ofSize: 13)
        artworkStatus.textColor = Style.secondary
        artworkStatus.numberOfLines = 0
        artworkStatus.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(artworkStatus)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            artworkStatus.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor),
            artworkStatus.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor),
            artworkStatus.centerYAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerYAnchor)
        ])

        return scroll
    }

    private func makeSocialLinks() -> UIStackView {
        let buttons = ["Instagram"].map { title -> UIButton in
            let button = SheetBorderButton(type: .custom)
            button.setAttributedTitle(
                NSAttributedString(string: title.uppercased(), attributes: [
                    .font: orbitronFont(size: 12, weight: "Orbitron-Medium"),
                    .foregroundColor: Style.primary,
                    .kern: 1.5
                ]),
                for: .normal
            )
            button.backgroundColor = AppTheme.controlFill
            button.layer.cornerRadius = 25
            button.layer.borderWidth = 1
            button.heightAnchor.constraint(equalToConstant: 50).isActive = true
            button.addTarget(self, action: #selector(instagramTapped), for: .touchUpInside)
            button.accessibilityLabel = title

            return button
        }
        let stack = UIStackView(arrangedSubviews: buttons)
        stack.axis = .horizontal
        stack.spacing = 8
        stack.distribution = .fillEqually

        return stack
    }

    private func makeActionButton(title: String, style: ActionButtonStyle, icon: String? = nil, action: Selector) -> UIButton {
        let button = SheetBorderButton(type: .custom)
        button.heightAnchor.constraint(equalToConstant: 50).isActive = true
        button.layer.cornerRadius = 25
        button.accessibilityLabel = title
        button.addTarget(self, action: action, for: .touchUpInside)

        if style == .filled {
            button.backgroundColor = Style.primary
        } else {
            button.layer.borderWidth = 1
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

    private func loadArtworks() {
        collectionURL = nil
        collectionButton.isEnabled = false
        collectionButton.alpha = 0.5
        collectionButton.accessibilityHint = "The artwork's collection is not available."
        guard let productURL = target?.productURL,
              let apiURL = URL(string: "/shop-api/", relativeTo: productURL)?.absoluteURL else {
            artworkStatus.text = "Artwork not recognised."
            return
        }
        artworkStatus.text = "Loading artworks…"
        artworkTask = Task { [weak self] in
            do {
                let collection: ArtistCollectionResponse = try await Self.query(
                    apiURL, query: "query ArtworkCollection($slug: String!) { product(slug: $slug) { collections { id name slug } } }",
                    variables: ["slug": productURL.lastPathComponent]
                )
                guard collection.errors?.isEmpty != false,
                      let collections = collection.data?.product?.collections else {
                    throw URLError(.cannotParseResponse)
                }
                guard collections.count == 1, let selected = collections.first else {
                    guard !Task.isCancelled else { return }
                    self?.artworkStatus.text = collections.isEmpty
                        ? "This artwork has no collection."
                        : "This artwork has multiple collections."
                    return
                }
                guard !selected.slug.isEmpty,
                      let categoryBase = URL(string: "/category/", relativeTo: productURL)?.absoluteURL else {
                    throw URLError(.cannotParseResponse)
                }
                guard !Task.isCancelled else { return }
                self?.collectionURL = categoryBase.appendingPathComponent(selected.slug)
                self?.collectionButton.isEnabled = true
                self?.collectionButton.alpha = 1
                self?.collectionButton.accessibilityHint = nil
                var items: [ArtistSearchResponse.Data.Search.Item] = []
                repeat {
                    let result: ArtistSearchResponse = try await Self.query(
                        apiURL,
                        query: "query CollectionArtworks($id: ID!, $skip: Int!) { search(input: { collectionId: $id, groupByProduct: true, take: 100, skip: $skip }) { totalItems items { productName slug productAsset { preview } } } }",
                        variables: ["id": selected.id, "skip": items.count]
                    )
                    guard result.errors?.isEmpty != false, let search = result.data?.search else {
                        throw URLError(.cannotParseResponse)
                    }
                    items.append(contentsOf: search.items)
                    if items.count >= search.totalItems || search.items.isEmpty { break }
                } while !Task.isCancelled
                guard !Task.isCancelled, let self else { return }
                let title = self.makeOverline(selected.name.uppercased())
                self.collectionTitle.attributedText = title.attributedText
                self.artworkStatus.text = items.isEmpty ? "No artworks available in this collection." : nil
                for item in items {
                    let url = productURL.deletingLastPathComponent().appendingPathComponent(item.slug)
                    let card = ArtworkCard(name: item.productName, imageURL: item.productAsset?.preview) { [weak self] in
                        self?.onOpenURL?(url)
                    }
                    self.artworkStack.addArrangedSubview(card)
                }
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.artworkStatus.text = "Artworks are unavailable. Check your connection."
            }
        }
    }

    func updateArtwork(_ target: ARTarget) {
        guard self.target?.id != target.id else { return }
        artworkTask?.cancel()
        self.target = target
        collectionTitle.attributedText = nil
        for card in artworkStack.arrangedSubviews {
            artworkStack.removeArrangedSubview(card)
            card.removeFromSuperview()
        }
        loadArtworks()
    }

    private static func query<Response: Decodable>(_ url: URL, query: String, variables: [String: Any]) async throws -> Response {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["query": query, "variables": variables])
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(Response.self, from: data)
    }

    @objc private func backTapped() {
        onBack?()
    }

    @objc private func storyTapped() {
        onOpenURL?(AppSettings.websiteURL.appendingPathComponent("about"))
    }

    @objc private func collectionTapped() {
        guard let collectionURL else { return }
        onOpenURL?(collectionURL)
    }

    @objc private func instagramTapped() {
        onOpenURL?(AppSettings.instagramURL)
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
        artworkTask?.cancel()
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
        artworkTask?.cancel()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        !sheet.frame.contains(touch.location(in: self))
    }
}

private enum ActionButtonStyle {
    case outline
    case filled
}

private final class ArtworkCard: UIButton {
    private var imageTask: Task<Void, Never>?
    private let action: () -> Void

    init(name: String, imageURL: URL?, action: @escaping () -> Void) {
        self.action = action
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 12
        layer.masksToBounds = true
        backgroundColor = AppTheme.controlFill
        accessibilityLabel = name
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
        let image = UIImageView()
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.translatesAutoresizingMaskIntoConstraints = false
        addSubview(image)
        let fallback = UILabel()
        fallback.text = name
        fallback.textColor = AppTheme.secondary
        fallback.font = .systemFont(ofSize: 12)
        fallback.textAlignment = .center
        fallback.numberOfLines = 0
        fallback.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fallback)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 104),
            heightAnchor.constraint(equalToConstant: 138),
            image.topAnchor.constraint(equalTo: topAnchor),
            image.bottomAnchor.constraint(equalTo: bottomAnchor),
            image.leadingAnchor.constraint(equalTo: leadingAnchor),
            image.trailingAnchor.constraint(equalTo: trailingAnchor),
            fallback.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            fallback.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            fallback.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        if let imageURL {
            imageTask = Task { [weak image, weak fallback] in
                do {
                    let (data, response) = try await URLSession.shared.data(from: imageURL)
                    guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                          let artwork = UIImage(data: data) else { throw URLError(.cannotDecodeContentData) }
                    guard !Task.isCancelled else { return }
                    image?.image = artwork
                    fallback?.isHidden = true
                } catch {
                    guard !Task.isCancelled else { return }
                    fallback?.text = "\(name)\nImage unavailable"
                }
            }
        } else {
            fallback.text = "\(name)\nImage unavailable"
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func tapped() {
        action()
    }

    deinit {
        imageTask?.cancel()
    }
}

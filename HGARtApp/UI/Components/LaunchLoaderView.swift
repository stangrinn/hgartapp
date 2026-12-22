import UIKit

/// Full-screen launch loader: brand mark, wordmark and a determinate progress bar.
final class LaunchLoaderView: UIView {

    private enum Style {
        static let background = AppTheme.canvas
        static let primary = AppTheme.primary
        static let track = AppTheme.grabber
        static let markSize = CGSize(width: 75.245, height: 34.876)
        static let barSize = CGSize(width: 120, height: 3)
    }

    private let fillLayer = CALayer()
    private let barContainer = UIView()
    private var percentLabel: UILabel?
    private(set) var currentProgress: Float = 0.0

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        backgroundColor = Style.background
        isAccessibilityElement = true
        accessibilityLabel = "Loading"

        let mark = UIImageView(image: UIImage(named: "LogoMark"))
        mark.tintColor = Style.primary
        mark.contentMode = .scaleAspectFit

        let wordmark = makeLabel(text: "helena grinshpun art", size: 14.4, kern: 4)

        let logo = UIStackView(arrangedSubviews: [mark, wordmark])
        logo.axis = .vertical
        logo.alignment = .center
        logo.spacing = 16.8
        logo.translatesAutoresizingMaskIntoConstraints = false

        let overline = makeLabel(text: "augmented art", size: 10, kern: 2.5)
        overline.translatesAutoresizingMaskIntoConstraints = false

        barContainer.backgroundColor = Style.track
        barContainer.layer.cornerRadius = Style.barSize.height / 2
        barContainer.clipsToBounds = true
        barContainer.translatesAutoresizingMaskIntoConstraints = false

        fillLayer.backgroundColor = Style.primary.resolvedColor(with: traitCollection).cgColor
        fillLayer.cornerRadius = Style.barSize.height / 2
        fillLayer.frame = CGRect(x: 0, y: 0, width: 0, height: Style.barSize.height)
        barContainer.layer.addSublayer(fillLayer)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: LaunchLoaderView, _) in
            view.fillLayer.backgroundColor = Style.primary.resolvedColor(with: view.traitCollection).cgColor
        }

        let percent = makeLabel(text: "0%", size: 9, kern: 1.5)
        percent.translatesAutoresizingMaskIntoConstraints = false
        percent.textColor = AppTheme.secondary
        percent.textAlignment = .center
        percentLabel = percent

        [logo, overline, barContainer, percent].forEach(addSubview)

        // Offsets from the vertical centre mirror LaunchScreen.storyboard, so there is no jump on handover.
        NSLayoutConstraint.activate([
            mark.widthAnchor.constraint(equalToConstant: Style.markSize.width),
            mark.heightAnchor.constraint(equalToConstant: Style.markSize.height),
            logo.centerXAnchor.constraint(equalTo: centerXAnchor),
            logo.topAnchor.constraint(equalTo: centerYAnchor, constant: -86),
            overline.leadingAnchor.constraint(equalTo: centerXAnchor, constant: -55.5),
            overline.topAnchor.constraint(equalTo: centerYAnchor, constant: 11.667),
            overline.heightAnchor.constraint(equalToConstant: 14),
            barContainer.widthAnchor.constraint(equalToConstant: Style.barSize.width),
            barContainer.heightAnchor.constraint(equalToConstant: Style.barSize.height),
            barContainer.centerXAnchor.constraint(equalTo: centerXAnchor),
            barContainer.topAnchor.constraint(equalTo: centerYAnchor, constant: 51.667),
            percent.centerXAnchor.constraint(equalTo: centerXAnchor),
            percent.topAnchor.constraint(equalTo: barContainer.bottomAnchor, constant: 10)
        ])
    }

    private func makeLabel(text: String, size: CGFloat, kern: CGFloat) -> UILabel {
        let font = UIFont(name: "Orbitron-Regular", size: size)
            ?? UIFont(name: "Orbitron", size: size)
            ?? UIFont.systemFont(ofSize: size)

        let label = UILabel()
        label.attributedText = NSAttributedString(string: text.uppercased(), attributes: [
            .font: font,
            .foregroundColor: Style.primary,
            .kern: kern
        ])
        label.isAccessibilityElement = false

        return label
    }

    func setProgress(_ progress: Float, animated: Bool = true) {
        let clamped = max(0.0, min(1.0, progress))
        currentProgress = clamped
        let targetWidth = Style.barSize.width * CGFloat(clamped)

        if animated {
            CATransaction.begin()
            CATransaction.setAnimationDuration(0.2)
            CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
            fillLayer.frame = CGRect(x: 0, y: 0, width: targetWidth, height: Style.barSize.height)
            CATransaction.commit()
        } else {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            fillLayer.frame = CGRect(x: 0, y: 0, width: targetWidth, height: Style.barSize.height)
            CATransaction.commit()
        }

        let percent = Int(round(clamped * 100))
        percentLabel?.attributedText = NSAttributedString(
            string: "\(percent)%",
            attributes: [
                .font: UIFont(name: "Orbitron-Regular", size: 9)
                    ?? UIFont(name: "Orbitron", size: 9)
                    ?? UIFont.systemFont(ofSize: 9),
                .foregroundColor: AppTheme.secondary,
                .kern: 1.5
            ]
        )
    }

    func dismiss(minimumVisibleSince start: Date, minimumDuration: TimeInterval = 0.3) {
        let delay = max(0, minimumDuration - Date().timeIntervalSince(start))

        UIView.animate(withDuration: 0.25, delay: delay, options: [.curveEaseInOut], animations: {
            self.alpha = 0
        }, completion: { _ in
            self.removeFromSuperview()
        })
    }
}

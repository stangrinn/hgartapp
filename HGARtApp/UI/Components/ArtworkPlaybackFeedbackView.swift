import UIKit

final class ArtworkPlaybackFeedbackView: UIView {
    private let pausedHint = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private var isPaused = false
    private var isImmersive = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        autoresizingMask = [.flexibleWidth, .flexibleHeight]

        pausedHint.translatesAutoresizingMaskIntoConstraints = false
        pausedHint.clipsToBounds = true
        pausedHint.layer.cornerRadius = 19
        pausedHint.layer.borderWidth = 1
        pausedHint.layer.borderColor = UIColor(white: 1, alpha: 0.28).cgColor
        pausedHint.contentView.backgroundColor = UIColor(white: 0.04, alpha: 0.58)
        pausedHint.alpha = 0
        addSubview(pausedHint)

        let icon = UIImageView(image: UIImage(systemName: "pause.fill"))
        icon.tintColor = .white
        icon.contentMode = .center
        icon.widthAnchor.constraint(equalToConstant: 20).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 20).isActive = true

        let label = UILabel()
        label.text = "Paused · tap to play"
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white

        let content = UIStackView(arrangedSubviews: [icon, label])
        content.translatesAutoresizingMaskIntoConstraints = false
        content.spacing = 8
        content.alignment = .center
        pausedHint.contentView.addSubview(content)

        NSLayoutConstraint.activate([
            pausedHint.centerXAnchor.constraint(equalTo: centerXAnchor),
            pausedHint.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -28),
            content.leadingAnchor.constraint(equalTo: pausedHint.contentView.leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(equalTo: pausedHint.contentView.trailingAnchor, constant: -16),
            content.topAnchor.constraint(equalTo: pausedHint.contentView.topAnchor, constant: 10),
            content.bottomAnchor.constraint(equalTo: pausedHint.contentView.bottomAnchor, constant: -10)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        updateHint()
    }

    func setImmersive(_ immersive: Bool) {
        isImmersive = immersive
        updateHint()
    }

    private func updateHint() {
        UIView.animate(withDuration: 0.2) {
            self.pausedHint.alpha = self.isPaused && self.isImmersive ? 1 : 0
        }
    }

    func showFeedback(at point: CGPoint, paused: Bool) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        let symbol = UIImageView(image: UIImage(
            systemName: paused ? "pause.fill" : "play.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 48, weight: .regular)
        ))
        symbol.tintColor = UIColor(white: 1, alpha: 0.6)
        symbol.contentMode = .center
        symbol.frame = CGRect(x: bounds.midX - 36, y: bounds.midY - 36, width: 72, height: 72)
        symbol.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin]
        addSubview(symbol)

        if !UIAccessibility.isReduceMotionEnabled {
            let glow = CAGradientLayer()
            glow.type = .radial
            glow.colors = [UIColor(white: 1, alpha: 0.6).cgColor, UIColor.clear.cgColor]
            glow.startPoint = CGPoint(x: 0.5, y: 0.5)
            glow.endPoint = CGPoint(x: 1, y: 1)
            glow.bounds = CGRect(x: 0, y: 0, width: 180, height: 180)
            glow.position = point
            layer.addSublayer(glow)

            let animation = CAAnimationGroup()
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.0 / 3.0
            scale.toValue = 1
            let opacity = CABasicAnimation(keyPath: "opacity")
            opacity.fromValue = 1
            opacity.toValue = 0
            animation.animations = [scale, opacity]
            animation.duration = 0.4
            animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
            glow.add(animation, forKey: "glow")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { glow.removeFromSuperlayer() }
            symbol.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        }

        UIView.animate(withDuration: 0.2, animations: {
            symbol.transform = .identity
        }, completion: { _ in
            UIView.animate(withDuration: 0.25, delay: 0.15, options: [], animations: {
                symbol.alpha = 0
            }, completion: { _ in symbol.removeFromSuperview() })
        })
    }
}

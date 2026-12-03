import UIKit

/// Searching state: viewfinder corners, animated scan line and a guidance pill.
final class TargetScannerOverlay: UIView {

    private enum Style {
        static let viewfinderSize = CGSize(width: 300, height: 400)
        static let cornerLength: CGFloat = 36
        static let cornerRadius: CGFloat = 8
        static let lineWidth: CGFloat = 5
    }

    private let viewfinder = UIView()
    private let scanLine = CAGradientLayer()
    private let hint = UIView()
    private let hintIcon = UIImageView()
    private let hintLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        isUserInteractionEnabled = false
        setupViewfinder()
        setupHint()

        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        // Design places the frame 51pt above the vertical centre.
        viewfinder.frame = CGRect(x: (bounds.width - Style.viewfinderSize.width) / 2,
                                  y: bounds.midY - 51 - Style.viewfinderSize.height / 2,
                                  width: Style.viewfinderSize.width,
                                  height: Style.viewfinderSize.height)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil, !isHidden {
            startScanAnimation()
        } else {
            stopScanning()
        }
    }

    func startScanAnimation() {
        guard scanLine.animation(forKey: "scan") == nil else { return }

        let animation = CABasicAnimation(keyPath: "position.y")
        animation.fromValue = 20
        animation.toValue = Style.viewfinderSize.height - 20
        animation.duration = 1.0
        animation.repeatCount = .infinity
        animation.autoreverses = true
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        scanLine.add(animation, forKey: "scan")
    }

    func stopScanning() {
        DispatchQueue.main.async {
            self.scanLine.removeAnimation(forKey: "scan")
        }
    }

    func hideScanner(animated: Bool = true) {
        DispatchQueue.main.async {
            self.stopScanning()

            if animated {
                UIView.animate(withDuration: 0.2, animations: { self.alpha = 0 }, completion: { _ in
                    self.isHidden = true
                })
            } else {
                self.isHidden = true
            }
        }
    }

    func showScanner(animated: Bool = true) {
        DispatchQueue.main.async {
            self.applyHint(recognised: false)
            self.isHidden = false

            if animated {
                self.alpha = 0
                UIView.animate(withDuration: 0.2, animations: { self.alpha = 1 }, completion: { _ in
                    self.startScanAnimation()
                })
            } else {
                self.alpha = 1
                self.startScanAnimation()
            }
        }
    }

    /// Artwork found and its video is loading: frame stays locked, scan line stops, pill confirms.
    func showRecognised() {
        DispatchQueue.main.async {
            self.stopScanning()
            self.applyHint(recognised: true)
            self.isHidden = false
            self.alpha = 1
        }
    }

    private func applyHint(recognised: Bool) {
        scanLine.isHidden = recognised
        hintLabel.text = recognised ? "Artwork recognised" : "Point the camera at an artwork"
        hintIcon.image = recognised
            ? UIImage(systemName: "checkmark.circle")
            : UIImage(named: "IconScan")?.withRenderingMode(.alwaysTemplate)
        hintIcon.tintColor = recognised ? UIColor(red: 52 / 255, green: 199 / 255, blue: 89 / 255, alpha: 1) : .white
    }

    @objc private func appDidBecomeActive() {
        if !isHidden { startScanAnimation() }
    }

    private func setupViewfinder() {
        addSubview(viewfinder)

        let size = Style.viewfinderSize
        let length = Style.cornerLength
        let radius = Style.cornerRadius
        let corners = CAShapeLayer()
        let path = UIBezierPath()

        path.move(to: CGPoint(x: 0, y: length))
        path.addLine(to: CGPoint(x: 0, y: radius))
        path.addArc(withCenter: CGPoint(x: radius, y: radius), radius: radius, startAngle: .pi, endAngle: 1.5 * .pi, clockwise: true)
        path.addLine(to: CGPoint(x: length, y: 0))

        path.move(to: CGPoint(x: size.width - length, y: 0))
        path.addLine(to: CGPoint(x: size.width - radius, y: 0))
        path.addArc(withCenter: CGPoint(x: size.width - radius, y: radius), radius: radius, startAngle: 1.5 * .pi, endAngle: 0, clockwise: true)
        path.addLine(to: CGPoint(x: size.width, y: length))

        path.move(to: CGPoint(x: size.width, y: size.height - length))
        path.addLine(to: CGPoint(x: size.width, y: size.height - radius))
        path.addArc(withCenter: CGPoint(x: size.width - radius, y: size.height - radius), radius: radius, startAngle: 0, endAngle: .pi / 2, clockwise: true)
        path.addLine(to: CGPoint(x: size.width - length, y: size.height))

        path.move(to: CGPoint(x: length, y: size.height))
        path.addLine(to: CGPoint(x: radius, y: size.height))
        path.addArc(withCenter: CGPoint(x: radius, y: size.height - radius), radius: radius, startAngle: .pi / 2, endAngle: .pi, clockwise: true)
        path.addLine(to: CGPoint(x: 0, y: size.height - length))

        corners.path = path.cgPath
        corners.fillColor = nil
        corners.strokeColor = UIColor(white: 1, alpha: 0.7).cgColor
        corners.lineWidth = Style.lineWidth
        corners.lineCap = .round
        corners.shadowColor = UIColor.black.cgColor
        corners.shadowOpacity = 0.65
        corners.shadowOffset = CGSize(width: 0, height: 1)
        corners.shadowRadius = 4
        viewfinder.layer.addSublayer(corners)

        scanLine.colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor(white: 1, alpha: 0.9).cgColor, UIColor(white: 1, alpha: 0).cgColor]
        scanLine.startPoint = CGPoint(x: 0, y: 0.5)
        scanLine.endPoint = CGPoint(x: 1, y: 0.5)
        scanLine.bounds = CGRect(x: 0, y: 0, width: 260, height: 2)
        scanLine.position = CGPoint(x: size.width / 2, y: 20)
        scanLine.cornerRadius = 1
        viewfinder.layer.addSublayer(scanLine)
    }

    private func setupHint() {
        hint.translatesAutoresizingMaskIntoConstraints = false
        hint.layer.shadowColor = UIColor.black.cgColor
        hint.layer.shadowOpacity = 0.3
        hint.layer.shadowOffset = CGSize(width: 0, height: 2)
        hint.layer.shadowRadius = 6

        let glass = CameraGlass.makeBackground(cornerRadius: 20)
        glass.translatesAutoresizingMaskIntoConstraints = false
        hint.addSubview(glass)

        let icon = hintIcon
        icon.image = UIImage(named: "IconScan")?.withRenderingMode(.alwaysTemplate)
        icon.tintColor = .white

        let label = hintLabel
        label.text = "Point the camera at an artwork"
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white

        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.spacing = 8
        stack.alignment = .center
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        hint.addSubview(stack)
        addSubview(hint)

        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 20),
            icon.heightAnchor.constraint(equalToConstant: 20),
            stack.topAnchor.constraint(equalTo: hint.topAnchor),
            stack.bottomAnchor.constraint(equalTo: hint.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: hint.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: hint.trailingAnchor),
            glass.topAnchor.constraint(equalTo: hint.topAnchor),
            glass.bottomAnchor.constraint(equalTo: hint.bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: hint.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: hint.trailingAnchor),
            hint.centerXAnchor.constraint(equalTo: centerXAnchor),
            hint.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -92)
        ])
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

/// Dark glass used by on-camera chrome (hint pill, round buttons).
enum CameraGlass {

    static func makeBackground(cornerRadius: CGFloat) -> UIVisualEffectView {
        let view = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        view.isUserInteractionEnabled = false
        view.clipsToBounds = true
        view.layer.cornerRadius = cornerRadius
        view.layer.borderWidth = 1
        view.layer.borderColor = UIColor(white: 1, alpha: 0.28).cgColor
        view.contentView.backgroundColor = UIColor(red: 10 / 255, green: 10 / 255, blue: 13 / 255, alpha: 0.58)

        return view
    }
}

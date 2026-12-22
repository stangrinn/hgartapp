import UIKit
import AVFoundation

/// On-camera chrome for scanning: info button, brand logo and flash toggle. Touches pass through elsewhere.
final class ScanChromeView: UIView {

    var onInfo: (() -> Void)?

    private static let iconTag = 101
    private lazy var flashButton = makeButton(icon: "IconFlash")
    private let primary = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
    private var topControls: [UIView] = []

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

    func setInterfaceHidden(_ hidden: Bool) {
        isUserInteractionEnabled = !hidden
        accessibilityElementsHidden = hidden

        let topOffset = safeAreaInsets.top + 100
        let bottomOffset = max(bounds.width, bounds.height) + 100
        UIView.animate(withDuration: 0.25, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            for element in self.subviews {
                let offset: CGFloat
                if self.topControls.contains(where: { $0 === element }) {
                    offset = -topOffset
                } else if element is PlaybackPanelView {
                    offset = self.safeAreaInsets.bottom + 160
                } else {
                    offset = bottomOffset
                }
                element.transform = hidden ? CGAffineTransform(translationX: 0, y: offset) : .identity
            }
        }
    }

    private func setup() {
        let info = makeButton(icon: "IconInfo")
        info.addTarget(self, action: #selector(infoTapped), for: .touchUpInside)
        info.accessibilityLabel = "Info"

        configureFlash()
        flashButton.addTarget(self, action: #selector(flashTapped), for: .touchUpInside)

        let logo = makeLogo()

        topControls = [info, flashButton, logo]
        topControls.forEach(addSubview)

        NSLayoutConstraint.activate([
            info.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            info.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 3),
            flashButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            flashButton.topAnchor.constraint(equalTo: info.topAnchor),
            logo.centerXAnchor.constraint(equalTo: centerXAnchor),
            logo.topAnchor.constraint(equalTo: info.topAnchor)
        ])
    }

    private func makeButton(icon: String) -> UIButton {
        let button = UIButton(type: .custom)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.layer.cornerRadius = 22
        button.layer.shadowColor = UIColor.black.cgColor
        button.layer.shadowOpacity = 0.3
        button.layer.shadowOffset = CGSize(width: 0, height: 2)
        button.layer.shadowRadius = 6

        let glass = CameraGlass.makeBackground(cornerRadius: 22)
        glass.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
        button.insertSubview(glass, at: 0)

        let iconView = UIImageView(image: UIImage(named: icon)?.withRenderingMode(.alwaysTemplate))
        iconView.tag = Self.iconTag
        iconView.tintColor = primary
        iconView.isUserInteractionEnabled = false
        iconView.frame = CGRect(x: 10, y: 10, width: 24, height: 24)
        button.addSubview(iconView)

        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 44),
            button.heightAnchor.constraint(equalToConstant: 44)
        ])

        return button
    }

    private func configureFlash() {
        flashButton.accessibilityLabel = "Flash"
        updateFlashAppearance(isOn: false)
    }

    private func updateFlashAppearance(isOn: Bool) {
        flashButton.viewWithTag(Self.iconTag)?.tintColor = isOn ? UIColor(red: 15 / 255, green: 15 / 255, blue: 17 / 255, alpha: 1) : primary
        flashButton.backgroundColor = isOn ? primary : .clear
        flashButton.accessibilityValue = isOn ? "On" : "Off"
    }

    private func makeLogo() -> UIView {
        let mark = UIImageView(image: UIImage(named: "LogoMark")?.withRenderingMode(.alwaysTemplate))
        mark.tintColor = primary
        mark.contentMode = .scaleAspectFit

        let text = UILabel()
        text.attributedText = NSAttributedString(string: "HG ART", attributes: [
            .font: UIFont(name: "Orbitron-Regular", size: 9) ?? UIFont.systemFont(ofSize: 9),
            .foregroundColor: primary,
            .kern: 4
        ])

        let logo = UIStackView(arrangedSubviews: [mark, text])
        logo.axis = .vertical
        logo.alignment = .center
        logo.spacing = 10.5
        logo.translatesAutoresizingMaskIntoConstraints = false
        logo.isUserInteractionEnabled = false
        logo.layer.shadowColor = UIColor.black.cgColor
        logo.layer.shadowOpacity = 0.65
        logo.layer.shadowOffset = CGSize(width: 0, height: 0.75)
        logo.layer.shadowRadius = 3

        NSLayoutConstraint.activate([
            mark.widthAnchor.constraint(equalToConstant: 47.028),
            mark.heightAnchor.constraint(equalToConstant: 21.798)
        ])

        return logo
    }

    @objc private func infoTapped() { onInfo?() }

    @objc private func flashTapped() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }

        let turnOn = device.torchMode != .on

        do {
            try device.lockForConfiguration()
            device.torchMode = turnOn ? .on : .off
            device.unlockForConfiguration()
            updateFlashAppearance(isOn: turnOn)
        } catch {
            updateFlashAppearance(isOn: device.torchMode == .on)
        }
    }
}

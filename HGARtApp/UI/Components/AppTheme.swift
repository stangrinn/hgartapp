import UIKit

enum AppTheme {
    private static func color(light: UIColor, dark: UIColor) -> UIColor {
        UIColor { traits in traits.userInterfaceStyle == .dark ? dark : light }
    }

    static let primary = color(
        light: UIColor(red: 15 / 255, green: 15 / 255, blue: 16 / 255, alpha: 1),
        dark: UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
    )
    static let onPrimary = color(
        light: .white,
        dark: UIColor(red: 15 / 255, green: 15 / 255, blue: 17 / 255, alpha: 1)
    )
    static let secondary = color(
        light: UIColor(red: 15 / 255, green: 15 / 255, blue: 16 / 255, alpha: 0.6),
        dark: UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 0.62)
    )
    static let canvas = color(
        light: UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1),
        dark: UIColor(red: 15 / 255, green: 15 / 255, blue: 16 / 255, alpha: 1)
    )
    static let glassFill = color(
        light: UIColor(white: 1, alpha: 0.62),
        dark: UIColor(white: 0, alpha: 0.55)
    )
    static let stroke = color(
        light: UIColor(red: 15 / 255, green: 15 / 255, blue: 18 / 255, alpha: 0.1),
        dark: UIColor(white: 1, alpha: 0.14)
    )
    static let controlFill = color(
        light: UIColor(red: 15 / 255, green: 15 / 255, blue: 16 / 255, alpha: 0.06),
        dark: UIColor(white: 1, alpha: 0.12)
    )
    static let grabber = color(
        light: UIColor(red: 15 / 255, green: 15 / 255, blue: 16 / 255, alpha: 0.2),
        dark: UIColor(white: 1, alpha: 0.3)
    )
}

final class SheetGlassView: UIVisualEffectView {
    init() {
        super.init(effect: UIBlurEffect(style: .systemUltraThinMaterial))
        clipsToBounds = true
        layer.cornerRadius = 34
        layer.borderWidth = 1
        contentView.backgroundColor = AppTheme.glassFill
        updateBorder()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: SheetGlassView, _) in
            view.updateBorder()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func updateBorder() {
        layer.borderColor = AppTheme.stroke.resolvedColor(with: traitCollection).cgColor
    }
}

final class SheetBorderView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: SheetBorderView, _) in
            view.setNeedsLayout()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.borderColor = AppTheme.stroke.resolvedColor(with: traitCollection).cgColor
    }
}

final class SheetBorderButton: UIButton {
    override init(frame: CGRect) {
        super.init(frame: frame)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (button: SheetBorderButton, _) in
            button.setNeedsLayout()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.borderColor = AppTheme.stroke.resolvedColor(with: traitCollection).cgColor
    }
}

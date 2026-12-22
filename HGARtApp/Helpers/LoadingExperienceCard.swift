import SpriteKit
import UIKit

/// Glass card drawn on the artwork plane while its video buffers. Y grows downwards: the plane texture is flipped.
final class LoadingExperienceCard: SKNode {

    private let title = SKSpriteNode()
    private let percent = SKSpriteNode()
    private let fill = SKShapeNode()
    private let track: SKShapeNode
    private let barSize: CGSize
    private let barY: CGFloat
    private let font: UIFont

    init(sceneWidth: CGFloat) {
        // Proportions follow the Figma card (278x66 over a 279pt-wide painting).
        let cardSize = CGSize(width: sceneWidth * 0.96, height: sceneWidth * 0.236)
        let padding = cardSize.width * 0.075
        barSize = CGSize(width: cardSize.width - padding * 2, height: sceneWidth * 0.0116)
        barY = sceneWidth * 0.056
        font = .systemFont(ofSize: sceneWidth * 0.0466, weight: .medium)
        track = SKShapeNode(rect: CGRect(x: -barSize.width / 2, y: barY - barSize.height / 2,
                                         width: barSize.width, height: barSize.height),
                            cornerRadius: barSize.height / 2)
        super.init()

        let background = SKShapeNode(rect: CGRect(x: -cardSize.width / 2, y: -cardSize.height / 2,
                                                  width: cardSize.width, height: cardSize.height),
                                     cornerRadius: sceneWidth * 0.07)
        background.fillColor = UIColor(white: 0.06, alpha: 0.6)
        background.strokeColor = UIColor(white: 1, alpha: 0.25)
        background.lineWidth = sceneWidth * 0.003
        addChild(background)

        track.fillColor = UIColor(white: 1, alpha: 0.2)
        track.strokeColor = .clear
        track.zPosition = 1
        addChild(track)

        fill.fillColor = UIColor(red: 247 / 255, green: 247 / 255, blue: 245 / 255, alpha: 1)
        fill.strokeColor = .clear
        fill.zPosition = 2
        addChild(fill)

        let textY = -sceneWidth * 0.027

        // Texture flipped vertically, like the rest of the plane content.
        [title, percent].forEach {
            $0.yScale = -1
            $0.zPosition = 1
            addChild($0)
        }

        title.anchorPoint = CGPoint(x: 0, y: 0.5)
        title.position = CGPoint(x: -barSize.width / 2, y: textY)
        percent.anchorPoint = CGPoint(x: 1, y: 0.5)
        percent.position = CGPoint(x: barSize.width / 2, y: textY)

        showLoading()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // Textures stay retained: freeing one the render thread still binds crashes in set_fragment_texture.
    private var textureCache: [String: (SKTexture, CGSize)] = [:]

    private func setText(_ node: SKSpriteNode, _ text: String, color: UIColor) {
        let key = "\(color.hashValue)|\(text)"
        let entry: (SKTexture, CGSize)

        if let cached = textureCache[key] {
            entry = cached
        } else {
            let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
            let size = attributed.size()
            let image = UIGraphicsImageRenderer(size: size).image { _ in attributed.draw(at: .zero) }

            entry = (SKTexture(image: image), size)
            textureCache[key] = entry
        }

        guard node.texture !== entry.0 else { return }

        node.texture = entry.0
        node.size = entry.1
    }

    func showLoading() {
        setText(title, "Loading experience…", color: .white)
        track.isHidden = false
        percent.isHidden = false
        setProgress(0)
    }

    func showFailure() {
        setText(title, "Connection error", color: UIColor(red: 1, green: 0.42, blue: 0.42, alpha: 1))
        track.isHidden = true
        fill.isHidden = true
        percent.isHidden = true
    }

    func setProgress(_ value: Double) {
        let progress = CGFloat(min(max(value, 0), 1))

        setText(percent, "\(Int((progress * 100).rounded()))%", color: .white)
        fill.isHidden = progress <= 0
        fill.path = UIBezierPath(roundedRect: CGRect(x: -barSize.width / 2, y: barY - barSize.height / 2,
                                                     width: barSize.width * progress, height: barSize.height),
                                 cornerRadius: barSize.height / 2).cgPath
    }
}

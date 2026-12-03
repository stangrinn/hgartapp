import ARKit
import AVFoundation
import SceneKit
import SpriteKit

@MainActor
class ARSceneVideoOverlay: NSObject {
    private var observers: [String: PlayerObserver] = [:]
    private var loopers: [String: AVPlayerLooper] = [:]
    private var looperObservations: [String: NSKeyValueObservation] = [:]
    private var stateHandlers: [String: (PlayerObserver.State) -> Void] = [:]
    private var players: [String: AVQueuePlayer] = [:]
    private var targetsByName: [String: ARTarget] = [:]
    private var videoNodes: [String: SKVideoNode] = [:]
    private var playbackURLsByName: [String: URL] = [:]
    private var cacheTasks: [String: Task<Void, Never>] = [:]

    var onStateChange: ((PlayerObserver.State) -> Void)?

    private func playbackURL(for target: ARTarget) -> URL? {
        guard let remoteURL = URL(string: target.videoUrl),
              remoteURL.scheme == "https", remoteURL.host != nil else {
            return nil
        }

        return ARVideoCache.cachedURL(for: remoteURL, revision: target.videoRevision) ?? remoteURL
    }

    private func makePlaybackItem(for url: URL) -> AVPlayerItem {
        let item: AVPlayerItem = AVPlayerItem(asset: AVURLAsset(url: url))
        item.preferredForwardBufferDuration = 3
        item.canUseNetworkResourcesForLiveStreamingWhilePaused = false
        return item
    }

    private func cacheVideoAfterPlaybackStarts(for target: ARTarget, name: String) {
        guard let remoteURL = URL(string: target.videoUrl),
              remoteURL.scheme == "https", remoteURL.host != nil,
              ARVideoCache.cachedURL(for: remoteURL, revision: target.videoRevision) == nil,
              cacheTasks[name] == nil else {
            return
        }

        cacheTasks[name] = Task { [weak self] in
            defer { self?.cacheTasks.removeValue(forKey: name) }

            do {
                try await ARVideoCache.download(remoteURL, revision: target.videoRevision)
            } catch {
                NSLog("Unable to cache AR video for %@: %@", name, error.localizedDescription)
            }
        }
    }

    @MainActor
    func createMainOverlayAsync(for imageAnchor: ARImageAnchor, targets: [ARTarget],
                                parentNode: SCNNode) async -> AVQueuePlayer? {
        guard let name = imageAnchor.referenceImage.name,
              let target = targets.first(where: { $0.id == name }),
              let playbackURL = playbackURL(for: target),
              let plane = parentNode.childNodes.first?.geometry as? SCNPlane else { return nil }
        let player: AVQueuePlayer
        if let existing = players[name] {
            player = existing
        } else {
            player = AVQueuePlayer()
            player.automaticallyWaitsToMinimizeStalling = true
            installLoop(name: name, player: player, item: makePlaybackItem(for: playbackURL), playbackURL: playbackURL)
            players[name] = player
        }
        targetsByName[name] = target
        // The scene matches the plane's aspect so the card is not stretched.
        let sceneSize: CGSize = CGSize(width: 1080, height: 1080 * plane.height / plane.width)
        let scene: SKScene = SKScene(size: sceneSize)
        scene.backgroundColor = .clear
        scene.scaleMode = .aspectFit
        let node: SKVideoNode = SKVideoNode(avPlayer: player)
        node.yScale = -1
        node.position = CGPoint(x: sceneSize.width / 2, y: sceneSize.height / 2)
        node.size = sceneSize
        scene.addChild(node)
        videoNodes[name] = node

        let card: LoadingExperienceCard = LoadingExperienceCard(sceneWidth: sceneSize.width)
        card.position = node.position
        card.zPosition = 1
        scene.addChild(card)

        observers[name]?.stopObserving()
        let observer: PlayerObserver = PlayerObserver(player: player)
        let handleState: (PlayerObserver.State) -> Void = { [weak self, weak card = card] state in
            switch state {
            case .playing:
                card?.setProgress(1)
                card?.isHidden = true
                if let self, let target = self.targetsByName[name] {
                    self.cacheVideoAfterPlaybackStarts(for: target, name: name)
                }
            case .buffering:
                card?.showLoading()
                card?.isHidden = false
            case .failed:
                card?.showFailure()
                card?.isHidden = false
            case .paused:
                break
            }
            self?.onStateChange?(state)
        }
        stateHandlers[name] = handleState
        observer.stateDidChange = handleState
        observer.bufferProgressDidChange = { [weak card = card] progress in card?.setProgress(progress) }
        observers[name] = observer
        plane.firstMaterial?.diffuse.contents = scene
        plane.firstMaterial?.diffuse.contentsTransform = SCNMatrix4Identity
        // Neither the scene nor the observer autoplays: the manager checks tracking/foreground.
        return player
    }

    @MainActor
    func prepareToPlay(_ player: AVQueuePlayer) {
        guard let name = players.first(where: { $0.value === player })?.key,
              let target: ARTarget = targetsByName[name],
              let playbackURL = playbackURL(for: target) else { return }
        if let existing: AVPlayerLooper = loopers[name] {
            if existing.status != .failed {
                guard playbackURLsByName[name] != playbackURL,
                      player.timeControlStatus != .playing,
                      player.timeControlStatus != .waitingToPlayAtSpecifiedRate else {
                    return
                }
            }
            existing.disableLooping()
            player.removeAllItems()
        }
        installLoop(name: name, player: player, item: makePlaybackItem(for: playbackURL), playbackURL: playbackURL)
    }

    @MainActor
    private func installLoop(name: String, player: AVQueuePlayer, item: AVPlayerItem, playbackURL: URL) {
        let looper = AVPlayerLooper(player: player, templateItem: item)
        loopers[name] = looper
        playbackURLsByName[name] = playbackURL
        // The looper may fail before inserting its first item (for example, HTTP 404).
        looperObservations[name] = looper.observe(\.status, options: [.initial, .new]) { [weak self] looper, _ in
            guard looper.status == .failed else { return }
            DispatchQueue.main.async { [weak self, weak looper] in
                guard let self, let looper, self.loopers[name] === looper else { return }
                self.stateHandlers[name]?(.failed)
            }
        }
    }

    @MainActor
    func suspendStreams() {
        loopers.values.forEach { $0.disableLooping() }
        loopers.removeAll()
        looperObservations.removeAll()
        for player in players.values {
            player.pause()
            player.removeAllItems()
        }
    }
}

import UIKit
import AVFoundation
import SceneKit
import ARKit

@MainActor
class ARSceneVideoManager {
    private var trackedAnchors: Set<UUID> = []
    private var experienceActive = true

    func setExperienceActive(_ active: Bool) {
        experienceActive = active
        if !active {
            trackedAnchors.removeAll()
            playersByAnchor.values.forEach { $0.pause() }
            arVideoOverlay.suspendStreams()
            clearCurrentAnchor()
        }
    }

    func updateTracking(_ isTracked: Bool, for anchorID: UUID) {
        if isTracked && experienceActive {
            trackedAnchors.insert(anchorID)
        } else {
            trackedAnchors.remove(anchorID)
        }
    }

    func isTracking(_ anchorID: UUID) -> Bool {
        experienceActive && trackedAnchors.contains(anchorID)
    }

    var hasTrackedAnchors: Bool { experienceActive && !trackedAnchors.isEmpty }

    var isDisplayingArtwork: Bool {
        experienceActive && (!trackedAnchors.isEmpty || currentAnchorID != nil)
    }
    
    private var playersByAnchor: [UUID: AVQueuePlayer] = [:]

    private var targetsByAnchor: [UUID: ARTarget] = [:]
    
    private var currentAnchorID: UUID?
    
    private var isPlaying: Bool {
        
        guard let currentAnchorID = currentAnchorID, let player = playersByAnchor[currentAnchorID] else { return false }
        
        return player.timeControlStatus == .playing
    }
    
    private var isMuted: Bool? = nil
    
    private weak var view: UIView?
    
    private var controls: ARVideoControls
    
    private var arVideoOverlay: ARSceneVideoOverlay 

    var onPlaybackStateChange: ((PlayerObserver.State) -> Void)?

    init(view: UIView) {
        self.view = view
        
        self.controls = ARVideoControls()
        
        self.arVideoOverlay = ARSceneVideoOverlay()
        
        self.controls.setup(view: self.view!)
        self.controls.onTogglePlay = { [weak self] in self?.togglePlayPause() }
        self.controls.onToggleMute = { [weak self] in self?.toggleMute() }

        self.arVideoOverlay.onStateChange = { [weak self] state in self?.onPlaybackStateChange?(state) }
    }
    
    // Open the URL directly; AVFoundation prepares and buffers the stream.
    func createOverlayVideoPlaneAsync(for anchor: ARImageAnchor,
                                      targets: [ARTarget],
                                      parentNode: SCNNode) async -> Bool {
        
        await prepareVideo(for: anchor.identifier) {
            if let name = anchor.referenceImage.name, let target = targets.first(where: { $0.id == name }) {
                self.targetsByAnchor[anchor.identifier] = target
            }
            return await self.arVideoOverlay.createMainOverlayAsync(
                for: anchor, targets: targets, parentNode: parentNode
            )
        }
    }

    /// Loading can finish after tracking changes; decide playback only after the await.
    func prepareVideo(for anchorID: UUID, loadPlayer: () async -> AVQueuePlayer?) async -> Bool {
        if playersByAnchor[anchorID] != nil {
            startVideo(for: anchorID)
            return true
        }
        guard let player = await loadPlayer() else {
            if currentAnchorID == nil { controls.setControlsVisible(false) }
            return false
        }
        playersByAnchor[anchorID] = player
        player.isMuted = isMuted ?? !AppSettings.autoplaySound
        if isTracking(anchorID) {
            controls.updateMuteIcon(isMuted: player.isMuted)
            startVideo(for: anchorID)
        } else {
            player.pause()
            if !experienceActive { arVideoOverlay.suspendStreams() }
        }
        return true
    }

    @MainActor
    func stopVideo(for anchorID: UUID) {
        
        if let player: AVPlayer = playersByAnchor[anchorID] {
            
            player.pause()
            
            player.seek(to: .zero)
            
            print("👋 Video is not Playing")
        }
        
        if currentAnchorID == anchorID { clearCurrentAnchor() }
        
    
    }
    
    @MainActor
    func startVideo(for anchorID: UUID) {
        
        guard isTracking(anchorID), let player = playersByAnchor[anchorID] else { return }
        
        if player.timeControlStatus == .playing  || player.timeControlStatus == .waitingToPlayAtSpecifiedRate { return }
        
        print("✅ StartVideo player is playing")
        
        arVideoOverlay.prepareToPlay(player)
        
        if let previousID = currentAnchorID, previousID != anchorID {
            playersByAnchor[previousID]?.pause()
        }
        
        player.play()
        
        currentAnchorID = anchorID
        
        if let target = targetsByAnchor[anchorID] { controls.setInfo(for: target) }
        
        controls.updatePlayPauseIcon(isPlaying: true)
        
        self.controls.setControlsVisible(true)
        
    }
    
    @MainActor
    private func clearCurrentAnchor() {
        
        currentAnchorID = nil
        
        self.controls.setControlsVisible(false)
    }

    
    @objc private func togglePlayPause() {
        guard let currentAnchorID = currentAnchorID,
              let player = playersByAnchor[currentAnchorID] else { return }
        
        let willPlay = !isPlaying
        
        if willPlay {
            player.play()
        } else {
            player.pause()
        }
        
        controls.updatePlayPauseIcon(isPlaying: willPlay)
    }
    
    @MainActor
    func applyAutoplaySound() {
        let muted = !AppSettings.autoplaySound

        isMuted = muted
        playersByAnchor.values.forEach { $0.isMuted = muted }
        controls.updateMuteIcon(isMuted: muted)
    }

    @objc private func toggleMute() {
        guard let currentAnchorID = currentAnchorID, let player = playersByAnchor[currentAnchorID] else { return }
        
        player.isMuted = !player.isMuted
        
        isMuted = player.isMuted
        
        self.controls.updateMuteIcon(isMuted: player.isMuted)
    }

}

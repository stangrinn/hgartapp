import UIKit
import AVFoundation
import SceneKit
import ARKit

@MainActor
class ARSceneVideoManager {
    private var trackedAnchors: Set<UUID> = []
    private var isManuallyPaused = false
    private var pausedTargetID: String?
    private var menuPausedTargetID: String?
    private var shouldResumeAfterArtworkInfo = false
    private var experienceActive = true

    func pauseForArtworkInfo(targetID: String) {
        guard !isManuallyPaused, lastActiveTargetID == targetID else { return }

        menuPausedTargetID = targetID
        if let anchorID = currentAnchorID, targetsByAnchor[anchorID]?.id == targetID,
           let player = playersByAnchor[anchorID] {
            shouldResumeAfterArtworkInfo = player.timeControlStatus != .paused
            player.pause()
        } else {
            shouldResumeAfterArtworkInfo = false
        }
        controls.updatePlayPauseIcon(isPlaying: false)
    }

    func resumeAfterArtworkInfo() {
        guard let targetID = menuPausedTargetID else { return }
        menuPausedTargetID = nil
        let shouldResume = shouldResumeAfterArtworkInfo
        shouldResumeAfterArtworkInfo = false
        guard shouldResume, !isManuallyPaused, let anchorID = currentAnchorID,
              isTracking(anchorID), targetsByAnchor[anchorID]?.id == targetID,
              let player = playersByAnchor[anchorID] else { return }

        if player.items().isEmpty { arVideoOverlay.prepareToPlay(player) }
        player.play()
        controls.updatePlayPauseIcon(isPlaying: true)
    }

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

    private var lastActiveTargetID: String?

    private weak var view: UIView?
    
    private var controls: ARVideoControls
    
    private var arVideoOverlay: ARSceneVideoOverlay 

    var onPlaybackStateChange: ((PlayerObserver.State) -> Void)?
    var onArtworkChanged: ((ARTarget, AVQueuePlayer) -> Void)?
    var onManualPauseChanged: ((Bool) -> Void)?

    var currentArtwork: (ARTarget, AVQueuePlayer)? {
        guard let id = currentAnchorID, let target = targetsByAnchor[id],
              let player = playersByAnchor[id] else { return nil }
        return (target, player)
    }

    init(view: UIView) {
        self.view = view
        
        self.controls = ARVideoControls()
        
        self.arVideoOverlay = ARSceneVideoOverlay()
        
        self.controls.setup(view: self.view!)
        self.controls.onTogglePlay = { [weak self] in self?.togglePlayPause() }
        self.controls.onToggleMute = { [weak self] in self?.toggleMute() }
        self.controls.updateMuteIcon(isMuted: !AppSettings.autoplaySound)
        self.controls.setAutoplaySoundEnabled(AppSettings.autoplaySound)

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
        let isExistingPlayer = playersByAnchor.values.contains { $0 === player }
        playersByAnchor[anchorID] = player
        if !isExistingPlayer { player.isMuted = !AppSettings.autoplaySound }
        if isTracking(anchorID) {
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
            
            if !isManuallyPaused && (menuPausedTargetID == nil
                || targetsByAnchor[anchorID]?.id != menuPausedTargetID) {
                player.seek(to: .zero)
            }
            
            print("👋 Video is not Playing")
        }
        
        if currentAnchorID == anchorID { clearCurrentAnchor() }
        
    
    }
    
    @MainActor
    func startVideo(for anchorID: UUID) {
        
        guard isTracking(anchorID), let player = playersByAnchor[anchorID] else { return }

        let isNewTarget = isManuallyPaused
            && pausedTargetID != nil
            && targetsByAnchor[anchorID].map { $0.id != pausedTargetID } == true
        if isNewTarget {
            isManuallyPaused = false
            pausedTargetID = nil
        }

        let isNewMenuTarget = menuPausedTargetID != nil
            && targetsByAnchor[anchorID].map { $0.id != menuPausedTargetID } == true
        if isNewMenuTarget {
            menuPausedTargetID = nil
            shouldResumeAfterArtworkInfo = false
        }
        let isPausedForMenu = menuPausedTargetID != nil
            && targetsByAnchor[anchorID]?.id == menuPausedTargetID

        if isManuallyPaused || isPausedForMenu {
            if player.timeControlStatus != .paused { player.pause() }
            if currentAnchorID == anchorID { return }
            if let currentAnchorID, isTracking(currentAnchorID) { return }
            if let previousID = currentAnchorID, previousID != anchorID,
               playersByAnchor[previousID] !== player {
                playersByAnchor[previousID]?.pause()
            }
            activateTarget(for: anchorID, player: player)
            controls.updatePlayPauseIcon(isPlaying: false)
            controls.setControlsVisible(true)
            return
        }

        if !isNewTarget, !isNewMenuTarget, let currentAnchorID, currentAnchorID != anchorID,
           isTracking(currentAnchorID) { return }
        
        if currentAnchorID == anchorID,
           player.timeControlStatus == .playing || player.timeControlStatus == .waitingToPlayAtSpecifiedRate { return }
        
        print("✅ StartVideo player is playing")
        
        arVideoOverlay.prepareToPlay(player)
        
        if let previousID = currentAnchorID, previousID != anchorID,
           playersByAnchor[previousID] !== player {
            playersByAnchor[previousID]?.pause()
        }

        activateTarget(for: anchorID, player: player)
        
        player.play()
        
        controls.updatePlayPauseIcon(isPlaying: true)
        
        self.controls.setControlsVisible(true)
        
    }

    private func activateTarget(for anchorID: UUID, player: AVQueuePlayer) {
        if let target = targetsByAnchor[anchorID] {
            if let lastActiveTargetID, lastActiveTargetID != target.id {
                player.isMuted = !AppSettings.autoplaySound
            }
            lastActiveTargetID = target.id
        }
        currentAnchorID = anchorID
        onManualPauseChanged?(isManuallyPaused)
        controls.updateMuteIcon(isMuted: player.isMuted)
        if let target = targetsByAnchor[anchorID] {
            onArtworkChanged?(target, player)
        }
    }
    
    @MainActor
    private func clearCurrentAnchor() {
        
        currentAnchorID = nil
        onManualPauseChanged?(false)
        
        self.controls.setControlsVisible(false)
    }

    
    func togglePlayPause(for anchorID: UUID) -> Bool? {
        guard currentAnchorID == anchorID, isTracking(anchorID) else { return nil }
        togglePlayPause()
        return isManuallyPaused
    }

    private func togglePlayPause() {
        guard let currentAnchorID = currentAnchorID,
              let player = playersByAnchor[currentAnchorID] else { return }
        
        isManuallyPaused.toggle()
        
        if isManuallyPaused {
            pausedTargetID = targetsByAnchor[currentAnchorID]?.id
            playersByAnchor.values.forEach { $0.pause() }
        } else {
            pausedTargetID = nil
            if isTracking(currentAnchorID) {
                if player.items().isEmpty { arVideoOverlay.prepareToPlay(player) }
                player.play()
            }
        }
        
        controls.updatePlayPauseIcon(isPlaying: !isManuallyPaused)
        onManualPauseChanged?(isManuallyPaused)
    }
    
    @MainActor
    func applyAutoplaySound() {
        let muted = !AppSettings.autoplaySound

        playersByAnchor.values.forEach { $0.isMuted = muted }
        controls.updateMuteIcon(isMuted: muted)
        controls.setAutoplaySoundEnabled(AppSettings.autoplaySound)
    }

    @objc private func toggleMute() {
        guard !AppSettings.autoplaySound else {
            controls.showAutoplaySoundNotice()
            return
        }
        guard let currentAnchorID = currentAnchorID, let player = playersByAnchor[currentAnchorID] else { return }
        
        player.isMuted = !player.isMuted

        self.controls.updateMuteIcon(isMuted: player.isMuted)
    }

}

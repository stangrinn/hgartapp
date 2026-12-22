import UIKit
import ARKit
import SceneKit
import ReplayKit
import Photos
import AVFoundation

class ViewController: UIViewController {

    private var arSceneManager: ARSceneManager?
    private var arCoreManager: ARSceneCoreManager?
    private var sceneView: ARSCNView?
    private var scanChrome: ScanChromeView?
    private var playbackFeedback: ArtworkPlaybackFeedbackView?
    private var isScanChromeHidden = false
    private var hideChromeGesture: UISwipeGestureRecognizer?
    private var showChromeGesture: UISwipeGestureRecognizer?
    private var loadedTargets: [ARTarget] = []
    private var launchLoader: LaunchLoaderView?
    private var launchLoaderShownAt: Date = Date()
    private var onboarding: OnboardingView?
    private var howItWorks: HowItWorksView?
    private var infoMenu: InfoMenuView?
    private var artworkInfo: ArtworkInfoView?
    private var artistInfo: ArtistInfoView?
    private var isSavingArtworkVideo = false
    private var isPreparingArtworkShare = false
    private var pendingArtworkShareURL: URL?
    private weak var pendingArtworkShareSource: UIView?
    private var pendingArtworkMessage: (title: String, message: String)?
    private var hasStartedScanning: Bool = false
    private var isReplayingIntro: Bool = false
    private var isTargetsLoading: Bool = false
    private var pipelineProgress: Float = 0.0
    private static let onboardingCollapsedKey: String = "onboardingCollapsed"

    override var preferredStatusBarStyle: UIStatusBarStyle {
        launchLoader != nil && traitCollection.userInterfaceStyle == .light ? .darkContent : .lightContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (controller: ViewController, _) in
            controller.setNeedsStatusBarAppearanceUpdate()
        }
        showLaunchLoader()
        launchLoader?.setProgress(0.0, animated: false)

        NotificationCenter.default.addObserver(self, selector: #selector(pauseExperience),
            name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(resumeExperience),
            name: UIApplication.didBecomeActiveNotification, object: nil)

        startInitializationPipeline()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        resumeExperience()
    }

    private func showOnboarding() {
        guard onboarding == nil else { return }

        let onboarding = OnboardingView(frame: view.bounds)
        onboarding.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        onboarding.layer.zPosition = 998
        onboarding.onStartScanning = { [weak self] in self?.requestStartScanningFromOnboarding() }
        onboarding.onHowItWorks = { [weak self] in self?.presentHowItWorks() }
        onboarding.onCollapse = { [weak self] in
            UserDefaults.standard.set(true, forKey: ViewController.onboardingCollapsedKey)
            if self?.isReplayingIntro == true {
                self?.finishReplayingIntro()
            } else {
                self?.requestStartScanningFromOnboarding()
            }
        }
        view.addSubview(onboarding)
        self.onboarding = onboarding
    }

    private func requestStartScanningFromOnboarding() {
        if isReplayingIntro {
            finishReplayingIntro()
            return
        }

        startScanning()
    }

    private func updatePipelineProgress(_ progress: Float, animated: Bool = true) {
        pipelineProgress = progress
        launchLoader?.setProgress(progress, animated: animated)
    }

    private func startInitializationPipeline() {
        isTargetsLoading = true
        updatePipelineProgress(0.0, animated: false)

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            self.updatePipelineProgress(0.08)

            self.setupSceneView()
            if let sceneView = self.sceneView {
                self.arCoreManager = ARSceneCoreManager(sceneView: sceneView)
            }

            self.updatePipelineProgress(0.18)

            self.loadTargets()
        }
    }

    private func replayIntro() {
        guard onboarding == nil else { return }

        isReplayingIntro = true
        pauseExperience()
        showOnboarding()
    }

    private func finishReplayingIntro() {
        isReplayingIntro = false
        onboarding?.dismiss()
        onboarding = nil
        resumeExperience()
    }

    private func startScanning() {
        if isReplayingIntro {
            finishReplayingIntro()
            return
        }

        guard !hasStartedScanning else { return }

        hasStartedScanning = true
        onboarding?.dismiss()
        onboarding = nil
        showScanChrome()
        setupManagers()
    }

    private func showScanChrome() {
        let chrome = ScanChromeView(frame: view.bounds)
        chrome.onInfo = { [weak self] in self?.presentContextualInfo() }
        view.addSubview(chrome)
        scanChrome = chrome

        let feedback = ArtworkPlaybackFeedbackView(frame: view.bounds)
        view.addSubview(feedback)
        playbackFeedback = feedback

        let hide = UISwipeGestureRecognizer(target: self, action: #selector(hideScanChrome))
        hide.direction = .down
        hide.delegate = self
        view.addGestureRecognizer(hide)
        hideChromeGesture = hide

        let show = UISwipeGestureRecognizer(target: self, action: #selector(handleScanSwipeUp))
        show.direction = .up
        show.delegate = self
        view.addGestureRecognizer(show)
        showChromeGesture = show
    }

    @objc private func hideScanChrome() {
        setScanChromeHidden(true)
    }

    @objc private func handleScanSwipeUp() {
        if isScanChromeHidden {
            setScanChromeHidden(false)
        } else if let (target, player) = arSceneManager?.currentArtwork {
            presentArtworkInfo(target: target, player: player)
        }
    }

    private func setScanChromeHidden(_ hidden: Bool) {
        guard let scanChrome else { return }

        isScanChromeHidden = hidden
        scanChrome.setInterfaceHidden(hidden)
        playbackFeedback?.setImmersive(hidden)
    }

    private func presentContextualInfo() {
        if let (target, player) = arSceneManager?.currentArtwork {
            presentArtworkInfo(target: target, player: player)
        } else {
            presentInfoMenu()
        }
    }

    private func presentArtworkInfo(target: ARTarget, player: AVQueuePlayer) {
        guard artworkInfo == nil else { return }

        let menu = ArtworkInfoView(
            frame: view.bounds, target: target, player: player,
            imageURL: arCoreManager?.referenceImageURL(for: target)
        )
        menu.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        menu.layer.zPosition = 1000
        menu.onClose = { [weak self] in self?.dismissArtworkInfo() }
        menu.onExpand = { [weak self] targetID in
            self?.arSceneManager?.pauseForArtworkInfo(targetID: targetID)
        }
        menu.onCollapse = { [weak self] in self?.arSceneManager?.resumeAfterArtworkInfo() }
        menu.onSave = { [weak self] target in self?.saveArtworkVideo(target) }
        menu.onShare = { [weak self] target, source in self?.shareArtwork(target, source: source) }
        menu.onWebsite = { [weak self] in self?.openURL(AppSettings.websiteURL) }
        menu.onProduct = { [weak self] target in
            guard let url = target.productURL else { return }
            self?.openURL(url)
        }
        menu.onAbout = { [weak self] in
            self?.dismissArtworkInfo { [weak self] in self?.presentArtistInfo(returnToArtwork: true) }
        }
        menu.onHowItWorks = { [weak self] in
            self?.dismissArtworkInfo { [weak self] in self?.presentHowItWorks() }
        }
        menu.onReplayIntro = { [weak self] in
            self?.dismissArtworkInfo { [weak self] in self?.replayIntro() }
        }
        menu.onAutoplaySoundChanged = { [weak self] in self?.arSceneManager?.applyAutoplaySound() }
        menu.setSavingVideo(isSavingArtworkVideo)
        menu.setPreparingShare(isPreparingArtworkShare)
        menu.alpha = 0
        view.addSubview(menu)
        UIView.animate(withDuration: 0.25) { menu.alpha = 1 }
        artworkInfo = menu
    }

    private func dismissArtworkInfo(completion: (() -> Void)? = nil) {
        guard let menu = artworkInfo else {
            completion?()
            return
        }
        artworkInfo = nil
        menu.dismiss { [weak self] in
            self?.arSceneManager?.resumeAfterArtworkInfo()
            completion?()
        }
    }

    private func saveArtworkVideo(_ target: ARTarget) {
        guard !isSavingArtworkVideo, !isPreparingArtworkShare, !AppSettings.isArtworkSaved(target.id) else { return }
        guard let remoteURL = URL(string: target.videoUrl),
              remoteURL.scheme == "https", remoteURL.host != nil else {
            showArtworkMessage(title: "Could not save video", message: "The artwork video URL is invalid.")
            return
        }
        isSavingArtworkVideo = true
        artworkInfo?.setSavingVideo(true)
        Task { [weak self] in
            guard let self else { return }
            defer {
                self.isSavingArtworkVideo = false
                self.artworkInfo?.setSavingVideo(false)
            }
            let authorization = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard authorization == .authorized || authorization == .limited else {
                self.showArtworkMessage(title: "Photos access needed", message: "Allow adding photos in Settings to save artwork videos.")
                return
            }
            do {
                let localURL = try await ARVideoCache.localURL(for: remoteURL, revision: target.videoRevision)
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: localURL, options: nil)
                }
                AppSettings.markArtworkSaved(target.id)
                self.artworkInfo?.artworkSaved(target.id)
                self.showArtworkMessage(title: "Video saved", message: "The artwork video was added to Photos.")
            } catch {
                self.showArtworkMessage(title: "Could not save video", message: error.localizedDescription)
            }
        }
    }

    private func shareArtwork(_ target: ARTarget, source: UIView) {
        guard !isSavingArtworkVideo, !isPreparingArtworkShare else { return }
        guard let remoteURL = URL(string: target.videoUrl),
              remoteURL.scheme == "https", remoteURL.host != nil else {
            showArtworkMessage(title: "Could not share video", message: "The artwork video URL is invalid.")
            return
        }
        isPreparingArtworkShare = true
        artworkInfo?.setPreparingShare(true)
        Task { [weak self, weak source] in
            guard let self else { return }
            defer {
                self.isPreparingArtworkShare = false
                self.artworkInfo?.setPreparingShare(false)
            }
            do {
                let localURL = try await ARVideoCache.localURL(for: remoteURL, revision: target.videoRevision)
                let asset = AVURLAsset(url: localURL)
                let playable = try await asset.load(.isPlayable)
                let tracks = try await asset.loadTracks(withMediaType: .video)
                guard playable, !tracks.isEmpty else {
                    throw URLError(.cannotDecodeContentData)
                }
                self.presentArtworkShare(localURL, source: source)
            } catch {
                self.showArtworkMessage(title: "Could not share video", message: error.localizedDescription)
            }
        }
    }

    private func presentArtworkShare(_ url: URL, source: UIView?) {
        guard isViewLoaded, view.window != nil, UIApplication.shared.applicationState == .active else {
            pendingArtworkShareURL = url
            pendingArtworkShareSource = source
            return
        }
        guard FileManager.default.fileExists(atPath: url.path) else {
            showArtworkMessage(title: "Could not share video", message: "The downloaded video is unavailable. Please try again.")
            return
        }
        let presenter = presentedViewController ?? self
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let source, source.window != nil, presenter === self {
            activity.popoverPresentationController?.sourceView = source
            activity.popoverPresentationController?.sourceRect = source.bounds
        } else {
            activity.popoverPresentationController?.sourceView = presenter.view
            activity.popoverPresentationController?.sourceRect = CGRect(
                x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1
            )
        }
        presenter.present(activity, animated: true)
    }

    private func openURL(_ url: URL) {
        UIApplication.shared.open(url) { [weak self] opened in
            if !opened {
                self?.showArtworkMessage(title: "Could not open website", message: "Please try again.")
            }
        }
    }

    private func showArtworkMessage(title: String, message: String) {
        guard isViewLoaded, view.window != nil, UIApplication.shared.applicationState == .active else {
            pendingArtworkMessage = (title, message)
            return
        }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        (presentedViewController ?? self).present(alert, animated: true)
    }

    private func presentInfoMenu() {
        guard infoMenu == nil else { return }

        let menu = InfoMenuView(frame: view.bounds)
        menu.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        menu.layer.zPosition = 1000
        menu.onClose = { [weak self] in self?.dismissInfoMenu() }
        menu.onHowItWorks = { [weak self] in
            self?.dismissInfoMenu()
            self?.presentHowItWorks()
        }
        menu.onReplayIntro = { [weak self] in
            self?.dismissInfoMenu()
            self?.replayIntro()
        }
        menu.onAutoplaySoundChanged = { [weak self] _ in self?.arSceneManager?.applyAutoplaySound() }
        menu.onAbout = { [weak self] in
            self?.dismissInfoMenu { [weak self] in self?.presentArtistInfo() }
        }
        menu.alpha = 0
        view.addSubview(menu)
        UIView.animate(withDuration: 0.25) { menu.alpha = 1 }
        infoMenu = menu
    }

    private func dismissInfoMenu(completion: (() -> Void)? = nil) {
        guard let menu = infoMenu else {
            completion?()
            return
        }

        infoMenu = nil
        menu.dismiss(completion: completion)
    }

    private func presentArtistInfo(returnToArtwork: Bool = false) {
        guard artistInfo == nil else { return }

        let sheet = ArtistInfoView(frame: view.bounds)
        sheet.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sheet.layer.zPosition = 1000
        sheet.onBack = { [weak self, weak sheet] in
            guard let self, let sheet, self.artistInfo === sheet else { return }
            self.dismissArtistInfo { [weak self] in
                if returnToArtwork {
                    self?.presentContextualInfo()
                } else {
                    self?.presentInfoMenu()
                }
            }
        }
        sheet.onOpenWebsite = {
            UIApplication.shared.open(AppSettings.websiteURL)
        }
        sheet.alpha = 0
        view.addSubview(sheet)
        UIView.animate(withDuration: 0.25) { sheet.alpha = 1 }
        artistInfo = sheet
    }

    private func dismissArtistInfo(completion: (() -> Void)? = nil) {
        guard let sheet = artistInfo else {
            completion?()
            return
        }

        artistInfo = nil
        sheet.dismiss(completion: completion)
    }

    private func presentHowItWorks() {
        guard howItWorks == nil else { return }

        let sheet = HowItWorksView(frame: view.bounds)
        sheet.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sheet.layer.zPosition = 1000
        sheet.onClose = { [weak self] in self?.dismissHowItWorks() }
        sheet.onStartScanning = { [weak self] in
            self?.dismissHowItWorks()
            self?.startScanning()
        }
        sheet.alpha = 0
        view.addSubview(sheet)
        UIView.animate(withDuration: 0.25) { sheet.alpha = 1 }
        howItWorks = sheet
    }

    private func dismissHowItWorks() {
        howItWorks?.dismiss()
        howItWorks = nil
    }

    private func showLaunchLoader() {
        guard launchLoader == nil else { return }

        launchLoaderShownAt = Date()
        let loader = LaunchLoaderView(frame: view.bounds)
        loader.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        loader.layer.zPosition = 999
        view.addSubview(loader)
        launchLoader = loader
        setNeedsStatusBarAppearanceUpdate()
    }

    private func hideLaunchLoader() {
        launchLoader?.dismiss(minimumVisibleSince: launchLoaderShownAt)
        launchLoader = nil
        setNeedsStatusBarAppearanceUpdate()
    }
    
    private func setupSceneView() {
        guard sceneView == nil else { return }

        let scene = ARSCNView(frame: view.bounds)
        scene.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.insertSubview(scene, at: 0)
        scene.scene = SCNScene()
        scene.antialiasingMode = .multisampling4X
        scene.preferredFramesPerSecond = 60
        scene.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(artworkVideoTapped(_:))))
        self.sceneView = scene
    }

    @objc private func artworkVideoTapped(_ gesture: UITapGestureRecognizer) {
        guard let sceneView, let hit = sceneView.hitTest(gesture.location(in: sceneView), options: nil).first else {
            return
        }
        var node: SCNNode? = hit.node
        while let current = node {
            if let anchor = sceneView.anchor(for: current) {
                guard let paused = arSceneManager?.togglePlayback(for: anchor.identifier) else { return }
                playbackFeedback?.showFeedback(at: gesture.location(in: view), paused: paused)
                return
            }
            node = current.parent
        }
    }
    
    private func setupManagers() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
       
        if status == .denied || status == .restricted {
            return
        } else if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.setupManagers()
                    }
                }
            }
            return
        } else {
            if arSceneManager == nil {
                guard let scanChrome else { return }
                arSceneManager = ARSceneManager(view: scanChrome)
                arSceneManager?.onManualPauseChanged = { [weak self] paused in
                    self?.playbackFeedback?.setPaused(paused)
                }
                arSceneManager?.onArtworkChanged = { [weak self] target, player in
                    guard let self else { return }
                    self.artworkInfo?.updateArtwork(
                        target, player: player, imageURL: self.arCoreManager?.referenceImageURL(for: target)
                    )
                }
                sceneView?.delegate = arSceneManager
            }
            arSceneManager?.setTargets(loadedTargets)
            arCoreManager?.startARSession()
            if UIApplication.shared.applicationState != .active || view.window == nil {
                pauseExperience()
            }
        }
    }
    
    private func loadTargets() {
        arCoreManager?.loadTargets(progress: { [weak self] targetRatio in
            guard let self else { return }
            let progress = 0.18 + (targetRatio * 0.72)
            self.updatePipelineProgress(progress)
        }) { [weak self] result in
            guard let self else { return }
            self.isTargetsLoading = false

            switch result {
            case .success(let loadedTargets):
                self.loadedTargets = loadedTargets
                self.updatePipelineProgress(0.95)

                self.updatePipelineProgress(1.0)
                self.hideLaunchLoader()

                if UserDefaults.standard.bool(forKey: Self.onboardingCollapsedKey) {
                    self.startScanning()
                } else {
                    self.showOnboarding()
                }
            case .failure:
                self.hideLaunchLoader()
                self.presentTargetsLoadingFailure()
            }
        }
    }
    
    private func presentTargetsLoadingFailure() {
        guard presentedViewController == nil else { return }
        
        let alert = UIAlertController(title: "Could not load AR content",
                                      message: "Check your internet connection and try again.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Retry", style: .default) { [weak self] _ in
            self?.showLaunchLoader()
            self?.updatePipelineProgress(0.18, animated: false)
            self?.loadTargets()
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        pauseExperience()
    }

    @objc private func pauseExperience() {
        arSceneManager?.setExperienceActive(false)
        sceneView?.session.pause()
    }

    @objc private func resumeExperience() {
        guard isViewLoaded, view.window != nil, UIApplication.shared.applicationState == .active else { return }
        arSceneManager?.setExperienceActive(true)
        if let configuration = sceneView?.session.configuration {
            sceneView?.session.run(configuration)
        }
        if let url = pendingArtworkShareURL {
            let source = pendingArtworkShareSource
            pendingArtworkShareURL = nil
            pendingArtworkShareSource = nil
            presentArtworkShare(url, source: source)
        }
        if let message = pendingArtworkMessage {
            pendingArtworkMessage = nil
            showArtworkMessage(title: message.title, message: message.message)
        }
    }

    deinit { NotificationCenter.default.removeObserver(self) }

}

extension ViewController: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard hasStartedScanning, onboarding == nil, howItWorks == nil, infoMenu == nil, artworkInfo == nil,
              artistInfo == nil, launchLoader == nil, presentedViewController == nil else { return false }

        if gestureRecognizer === showChromeGesture {
            if isScanChromeHidden {
                return touch.location(in: view).y >= view.bounds.maxY - 160
            }
            guard arSceneManager?.currentArtwork != nil else { return false }
        }
        if gestureRecognizer === hideChromeGesture || gestureRecognizer === showChromeGesture {
            guard !isScanChromeHidden else { return false }
            var touchedView = touch.view
            while let current = touchedView {
                if current is PlaybackPanelView { return true }
                touchedView = current.superview
            }
        }
        return false
    }
}

extension ViewController: RPPreviewViewControllerDelegate {
    func previewControllerDidFinish(_ previewController: RPPreviewViewController) {
        print("ViewController: previewControllerDidFinish")
        dismiss(animated: true, completion: nil)
    }
}

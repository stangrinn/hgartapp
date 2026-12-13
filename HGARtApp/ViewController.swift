import UIKit
import ARKit
import SceneKit
import ReplayKit

class ViewController: UIViewController {

    private var arSceneManager: ARSceneManager?
    private var arCoreManager: ARSceneCoreManager?
    private var sceneView: ARSCNView?
    private var loadedTargets: [ARTarget] = []
    private var launchLoader: LaunchLoaderView?
    private var launchLoaderShownAt: Date = Date()
    private var onboarding: OnboardingView?
    private var howItWorks: HowItWorksView?
    private var infoMenu: InfoMenuView?
    private var artistInfo: ArtistInfoView?
    private var hasStartedScanning: Bool = false
    private var isReplayingIntro: Bool = false
    private var isTargetsLoading: Bool = false
    private var pipelineProgress: Float = 0.0
    private static let onboardingCollapsedKey: String = "onboardingCollapsed"
    
    override func viewDidLoad() {
        super.viewDidLoad()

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
    }

    private func presentContextualInfo() {
        if arSceneManager?.isDisplayingArtwork == true {
            presentArtistInfo()
        } else {
            presentInfoMenu()
        }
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

    private func presentArtistInfo() {
        guard artistInfo == nil else { return }

        let sheet = ArtistInfoView(frame: view.bounds)
        sheet.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sheet.layer.zPosition = 1000
        sheet.onBack = { [weak self, weak sheet] in
            guard let self, let sheet, self.artistInfo === sheet else { return }
            self.dismissArtistInfo { [weak self] in self?.presentInfoMenu() }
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
    }

    private func hideLaunchLoader() {
        launchLoader?.dismiss(minimumVisibleSince: launchLoaderShownAt)
        launchLoader = nil
    }
    
    private func setupSceneView() {
        guard sceneView == nil else { return }

        let scene = ARSCNView(frame: view.bounds)
        scene.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.insertSubview(scene, at: 0)
        scene.scene = SCNScene()
        scene.antialiasingMode = .multisampling4X
        scene.preferredFramesPerSecond = 60
        self.sceneView = scene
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
                arSceneManager = ARSceneManager(view: view)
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
    }

    deinit { NotificationCenter.default.removeObserver(self) }

}

extension ViewController: RPPreviewViewControllerDelegate {
    func previewControllerDidFinish(_ previewController: RPPreviewViewController) {
        print("ViewController: previewControllerDidFinish")
        dismiss(animated: true, completion: nil)
    }
}

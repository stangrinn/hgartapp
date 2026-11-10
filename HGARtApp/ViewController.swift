import UIKit
import ARKit
import SceneKit
import ReplayKit

class ViewController: UIViewController {

    private var arSceneManager: ARSceneManager!
    private var arCoreManager: ARSceneCoreManager!
    private var sceneView: ARSCNView!
    private var hasPresentedCameraWarning: Bool = false
    private var launchLoader: LaunchLoaderView?
    private var launchLoaderShownAt: Date = Date()
    private var onboarding: OnboardingView?
    private var howItWorks: HowItWorksView?
    private var hasStartedScanning: Bool = false
    private static let onboardingCollapsedKey: String = "onboardingCollapsed"
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupSceneView()

        if UserDefaults.standard.bool(forKey: Self.onboardingCollapsedKey) {
            startScanning()
        } else {
            showOnboarding()
        }
        NotificationCenter.default.addObserver(self, selector: #selector(pauseExperience),
            name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(resumeExperience),
            name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        resumeExperience()
        presentCameraDeniedIfNeeded()
    }

    private func showOnboarding() {
        let onboarding = OnboardingView(frame: view.bounds)
        onboarding.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        onboarding.layer.zPosition = 998
        onboarding.onStartScanning = { [weak self] in self?.startScanning() }
        onboarding.onHowItWorks = { [weak self] in self?.presentHowItWorks() }
        onboarding.onCollapse = {
            UserDefaults.standard.set(true, forKey: ViewController.onboardingCollapsedKey)
        }
        view.addSubview(onboarding)
        self.onboarding = onboarding
    }

    private func startScanning() {
        guard !hasStartedScanning else { return }

        hasStartedScanning = true
        onboarding?.dismiss()
        onboarding = nil
        showLaunchLoader()
        setupManagers()
        showScanChrome()
        presentCameraDeniedIfNeeded()
    }

    private func showScanChrome() {
        let chrome = ScanChromeView(frame: view.bounds)
        chrome.onInfo = { [weak self] in self?.presentHowItWorks() }
        view.addSubview(chrome)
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

    private func presentCameraDeniedIfNeeded() {
        let status: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)

        guard hasStartedScanning, status == .denied || status == .restricted, !hasPresentedCameraWarning else { return }

        hideLaunchLoader()
        let deniedVC: CameraPermissionDeniedViewController = CameraPermissionDeniedViewController()
        deniedVC.modalPresentationStyle = .fullScreen
        present(deniedVC, animated: true, completion: nil)
        hasPresentedCameraWarning = true
    }
    
    private func setupSceneView() {
        
        sceneView = ARSCNView(frame: view.frame)
        
        view.addSubview(sceneView)
        
        sceneView.scene = SCNScene()
        
        sceneView.antialiasingMode = .multisampling4X
        
        sceneView.preferredFramesPerSecond = 60
    }
    
    private func setupManagers() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
       
        if status == .denied || status == .restricted {
            
            presentCameraDeniedIfNeeded()
            
            return
        } else if status == .notDetermined {
            
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if !granted {
                        self.presentCameraDeniedIfNeeded()
                    } else {
                        self.setupManagers()
                    }
                }
            }
            return
        } else {
            
            arSceneManager = ARSceneManager(view: view) // set scene
            
            sceneView.delegate = arSceneManager
            
            arCoreManager = ARSceneCoreManager(sceneView: sceneView)
            
            loadTargets()
            
        }
    }
    
    private func loadTargets() {
        arCoreManager.loadTargetsAndStartARSession { [weak self] result in
            self?.hideLaunchLoader()
            switch result {
            case .success(let loadedTargets):
                self?.arSceneManager.setTargets(loadedTargets)
                if UIApplication.shared.applicationState != .active || self?.view.window == nil {
                    self?.pauseExperience()
                }
            case .failure:
                self?.presentTargetsLoadingFailure()
            }
        }
    }
    
    private func presentTargetsLoadingFailure() {
        guard presentedViewController == nil else { return }
        
        let alert = UIAlertController(title: "Could not load AR content",
                                      message: "Check your internet connection and try again.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Retry", style: .default) { [weak self] _ in
            self?.loadTargets()
        })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        hasPresentedCameraWarning = false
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
            sceneView.session.run(configuration)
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

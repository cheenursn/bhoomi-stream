import SwiftUI

@main
struct MoblinApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject var model: Model
    static var globalModel: Model?

    init() {
        MoblinApp.globalModel = Model()
        _model = StateObject(wrappedValue: MoblinApp.globalModel!)
    }

    var body: some Scene {
        WindowGroup {
            MainView(
                webBrowserController: model.webBrowserController,
                streamView: StreamView(
                    show: model.show,
                    cameraPreviewView: CameraPreviewView(model: model),
                    streamPreviewView: StreamPreviewView(model: model)
                ),
                createStreamWizard: model.createStreamWizard,
                toast: model.toast,
                orientation: model.orientation,
                quickButtons: model.database.quickButtonsGeneral
            )
            .background(.black)
            .modifier(OuterScreenModifier(model: model, database: model.database))
            .environmentObject(model)
        }
    }
}

struct ExternalScreenContentView: View {
    @StateObject var model: Model

    init() {
        _model = StateObject(wrappedValue: MoblinApp.globalModel!)
    }

    var body: some View {
        ExternalDisplayView(externalDisplay: model.externalDisplay)
            .ignoresSafeArea()
            .environmentObject(model)
    }
}

class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let model = MoblinApp.globalModel else {
            return
        }
        model.handleSettingsUrls(urls: connectionOptions.urlContexts)
        guard let windowScene = (scene as? UIWindowScene) else {
            return
        }
        if session.role == .windowExternalDisplayNonInteractive {
            model.externalMonitorConnected(windowScene: windowScene)
        }
        #if targetEnvironment(macCatalyst)
        if let titlebar = windowScene.titlebar {
            titlebar.titleVisibility = .hidden
        }
        #endif
    }

    func sceneDidDisconnect(_: UIScene) {
        guard let model = MoblinApp.globalModel else {
            return
        }
        model.externalMonitorDisconnected()
        #if targetEnvironment(macCatalyst)
        model.storeSettings()
        model.replaysStorage.store()
        exit(EXIT_SUCCESS)
        #endif
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        didUpdate _: UICoordinateSpace,
        interfaceOrientation _: UIInterfaceOrientation,
        traitCollection _: UITraitCollection
    ) {
        guard windowScene.session.role == .windowApplication else {
            return
        }
        MoblinApp.globalModel?.handleDisplayChanged()
    }

    func scene(_: UIScene, openURLContexts urlContexts: Set<UIOpenURLContext>) {
        MoblinApp.globalModel?.handleSettingsUrls(urls: urlContexts)
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    static var orientationLock: UIInterfaceOrientationMask = MainActor.assumeIsolated {
        isUnfoldedInnerDisplay() ? .portrait : .landscape
    } {
        didSet {
            for scene in UIApplication.shared.connectedScenes {
                if let windowScene = scene as? UIWindowScene, !isOuterScreenSession(windowScene.session) {
                    windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: orientationLock))
                    windowScene.windows.first?.rootViewController?
                        .setNeedsUpdateOfSupportedInterfaceOrientations()
                }
            }
        }
    }

    func application(
        _: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options _: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if isOuterScreenSession(connectingSceneSession) {
            return connectingSceneSession.configuration
        }
        let sceneConfig = UISceneConfiguration(
            name: nil,
            sessionRole: connectingSceneSession.role
        )
        sceneConfig.delegateClass = SceneDelegate.self
        return sceneConfig
    }

    func application(_: UIApplication,
                     handleEventsForBackgroundURLSession _: String,
                     completionHandler: @escaping () -> Void)
    {
        MoblinApp.globalModel?.youTubeUploads.handleBackgroundEvents(completion: completionHandler)
    }

    func application(
        _: UIApplication,
        willFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        true
    }

    func application(
        _: UIApplication,
        didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        true
    }

    func application(_: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask
    {
        #if targetEnvironment(macCatalyst)
        return .all
        #else
        if let session = window?.windowScene?.session, isOuterScreenSession(session) {
            return .all
        }
        return AppDelegate.orientationLock
        #endif
    }
}

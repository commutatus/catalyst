import HotwireNative
import UIKit
import WebKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var signedOutObservations: [NSKeyValueObservation] = []
    // NavigationHierarchyController references its navigator as unowned.
    private var signedOutNavigator: Navigator?
    private var tabBarDelegate: TabBarDelegate?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: windowScene)
        window?.makeKeyAndVisible()
        NotificationCenter.default.addObserver(forName: .catalystDidSignIn, object: nil, queue: .main) { [weak self] _ in
            self?.load()
        }
        load()
    }

    /// Fetches the path configuration, then builds one tab (and one Navigator) per `settings.tabs` entry.
    /// Runs at launch and again after sign-in, when the server starts listing the user's tabs.
    private func load() {
        AppConfig.excludeWebDataFromBackup()
        signedOutObservations = []
        window?.rootViewController = StatusViewController(message: nil, retry: nil)
        signedOutNavigator = nil
        tabBarDelegate = nil

        Task { @MainActor in
            do {
                let configuration = try await RemoteConfiguration.fetch()
                // Only from the response fetched with the web view's cookies: Hotwire's own request to the
                // server would be signed out, and replace these rules with the ones for the sign-in pages.
                Hotwire.loadPathConfiguration(from: [.data(configuration.data)])
                show(configuration.hotwireTabs)
            } catch {
                window?.rootViewController = StatusViewController(
                    message: "Couldn't load \(AppConfig.pathConfigurationURL.absoluteString)\n\n\(error.localizedDescription)",
                    retry: { [weak self] in self?.load() }
                )
            }
        }
    }

    private func show(_ tabs: [HotwireTab]) {
        if tabs.isEmpty {
            // Signed out (or nothing the user can open): a single navigator on the admin root, which leads to sign-in.
            let navigator = Navigator(configuration: .init(name: "main", startLocation: AppConfig.url(for: AppConfig.mountPath)))
            signedOutNavigator = navigator
            window?.rootViewController = navigator.rootViewController
            navigator.start()
            return
        }

        let tabBarController = HotwireTabBarController(lazyLoadTabs: true)
        window?.rootViewController = tabBarController
        tabBarController.load(tabs)
        let tabBarDelegate = TabBarDelegate(controller: tabBarController, tabs: tabs)
        tabBarController.delegate = tabBarDelegate
        self.tabBarDelegate = tabBarDelegate
        // A tab that ends up on the sign-in page (the user signed out, or the session expired) means these
        // tabs belong to someone who is gone: load again, which shows the sign-in screen without them.
        signedOutObservations = tabs.compactMap { tabBarController.navigator(for: $0) }.map { navigator in
            navigator.activeWebView.observe(\.url, options: [.new]) { [weak self] webView, _ in
                guard let path = webView.url?.path,
                      FormSubmissionPolicyDecisionHandler.signedOutPaths.contains(where: { path.hasPrefix($0) }) else { return }
                DispatchQueue.main.async {
                    // The URL can change more than once on the way there; `load()` drops the observations.
                    guard let self, !self.signedOutObservations.isEmpty else { return }
                    self.load()
                }
            }
        }
    }
}

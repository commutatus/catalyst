import HotwireNative
import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        window = UIWindow(windowScene: windowScene)
        window?.makeKeyAndVisible()
        NotificationCenter.default.addObserver(forName: .catalystDidSignIn, object: nil, queue: .main) { [weak self] _ in
            self?.load()
        }
        // A sign-in page reached while the tabs are up means the user signed out: drop that user's tabs.
        NotificationCenter.default.addObserver(forName: .catalystDidReachSignIn, object: nil, queue: .main) { [weak self] _ in
            if self?.window?.rootViewController is HotwireTabBarController { self?.load() }
        }
        load()
    }

    /// Fetches the path configuration, then builds one tab (and one Navigator) per `settings.tabs` entry.
    /// Runs at launch and again after sign-in, when the server starts listing the user's tabs.
    private func load() {
        window?.rootViewController = StatusViewController(message: nil, retry: nil)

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
            window?.rootViewController = navigator.rootViewController
            navigator.start()
            return
        }

        let tabBarController = HotwireTabBarController(lazyLoadTabs: true)
        window?.rootViewController = tabBarController
        tabBarController.load(tabs)
    }
}

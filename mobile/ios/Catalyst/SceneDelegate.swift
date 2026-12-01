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
        load()
    }

    /// Fetches the path configuration, then builds one tab (and one Navigator) per `settings.tabs` entry.
    private func load() {
        window?.rootViewController = StatusViewController(message: nil, retry: nil)

        Task { @MainActor in
            do {
                let configuration = try await RemoteConfiguration.fetch()
                // Rules first from the response we already have, then refreshed (and cached) from the server.
                Hotwire.loadPathConfiguration(from: [.data(configuration.data), .server(AppConfig.pathConfigurationURL)])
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
            // No model has a `mobile_tab`: run a single navigator on the admin root instead.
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

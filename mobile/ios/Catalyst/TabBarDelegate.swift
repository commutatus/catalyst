import HotwireNative
import UIKit

/// Hotwire uses the tab bar delegate to lazy-load tabs, so replacing it means keeping that behavior here.
/// More is a menu, not a content section, so tab selection clears any page pushed from it.
final class TabBarDelegate: NSObject, UITabBarControllerDelegate {
    private weak var controller: HotwireTabBarController?
    private let tabs: [HotwireTab]
    private let menuIndex: Int?

    init(controller: HotwireTabBarController, tabs: [HotwireTab]) {
        self.controller = controller
        self.tabs = tabs
        let menuPath = AppConfig.url(for: "\(AppConfig.mountPath)/hotwire_native/menu").path
        menuIndex = tabs.firstIndex { $0.url.path == menuPath }
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        guard let index = tabBarController.viewControllers?.firstIndex(of: viewController) else { return }
        selectTab(at: index)
    }

    @available(iOS 18.0, *)
    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        guard let index = tabs.firstIndex(where: { $0.id == selectedTab.identifier }) else { return }
        selectTab(at: index)
    }

    private func selectTab(at index: Int) {
        guard tabs.indices.contains(index), let controller else { return }

        controller.navigator(for: tabs[index])?.start()
        resetMenuIfNeeded()
    }

    private func resetMenuIfNeeded() {
        guard let menuIndex,
              tabs.indices.contains(menuIndex),
              let navigator = controller?.navigator(for: tabs[menuIndex]) else { return }

        let navigationController = navigator.rootViewController
        guard navigationController.viewControllers.count > 1 || navigationController.presentedViewController != nil else { return }
        navigator.clearAll(animated: false)
    }
}

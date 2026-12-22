import HotwireNative
import UIKit
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        Hotwire.config.applicationUserAgentPrefix = "Catalyst iOS;"
        Hotwire.config.showDoneButtonOnModals = true
        Hotwire.config.backButtonDisplayMode = .minimal
        Hotwire.registerRouteDecisionHandlers([
            AppOriginRouteDecisionHandler(),
            OtherOriginRouteDecisionHandler(),
            SystemNavigationRouteDecisionHandler()
        ])
        Hotwire.registerWebViewPolicyDecisionHandlers([
            FormSubmissionPolicyDecisionHandler(),
            ReloadWebViewPolicyDecisionHandler(),
            NewWindowWebViewPolicyDecisionHandler(),
            ExternalNavigationWebViewPolicyDecisionHandler(),
            LinkActivatedWebViewPolicyDecisionHandler()
        ])
        #if DEBUG
        Hotwire.config.makeCustomWebView = { configuration in
            // Lets Safari's Develop menu inspect the app's pages.
            let webView = WKWebView(frame: .zero, configuration: configuration)
            webView.isInspectable = true
            return webView
        }
        Hotwire.config.debugLoggingEnabled = true
        #endif
        AppConfig.excludeWebDataFromBackup()
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
}

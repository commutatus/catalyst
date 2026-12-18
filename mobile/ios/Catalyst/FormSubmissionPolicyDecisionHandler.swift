import HotwireNative
import WebKit

extension Notification.Name {
    /// Posted when a non-Turbo form submission leaves the sign-in pages, i.e. the user signed in.
    static let catalystDidSignIn = Notification.Name("catalystDidSignIn")
}

/// Catalyst's sign-in forms are `data-turbo="false"`, so submitting one makes WKWebView load the next
/// page on its own, outside Turbo and Hotwire's navigation stack. Once such a submission lands outside
/// the sign-in pages, the app rebuilds its tabs with fresh navigators (see SceneDelegate): the session
/// cookie is shared, so every tab opens signed in, through Turbo, and Back doesn't lead to sign-in.
struct FormSubmissionPolicyDecisionHandler: WebViewPolicyDecisionHandler {
    let name = "catalyst-form-submission"

    static let signInPaths = ["/users/sign_in", "/sign_in_with_credentials", "/users/password", "/validate_"]
    /// Where Catalyst sends a visitor who isn't signed in.
    static let signedOutPaths = ["/users/sign_in", "/sign_in_with_credentials"]

    func matches(navigationAction: WKNavigationAction, configuration: Navigator.Configuration) -> Bool {
        navigationAction.targetFrame?.isMainFrame == true &&
            [.formSubmitted, .formResubmitted].contains(navigationAction.navigationType)
    }

    func handle(navigationAction: WKNavigationAction, configuration: Navigator.Configuration, navigator: Navigating) -> WebViewPolicyManager.Decision {
        // A form that posts to another site would otherwise show that site inside the app.
        if let url = navigationAction.request.url, !OriginPolicy.isAppOrigin(url) {
            navigator.route(url)
            return .cancel
        }
        if let webView = navigationAction.targetFrame?.webView {
            LoadWatcher.shared.watch(webView)
        }
        return .allow
    }
}

private final class LoadWatcher {
    static let shared = LoadWatcher()
    private var observation: NSKeyValueObservation?

    func watch(_ webView: WKWebView) {
        var started = webView.isLoading
        observation = webView.observe(\.isLoading, options: [.new]) { [weak self] webView, _ in
            if webView.isLoading { started = true; return }
            guard started, let path = webView.url?.path else { return }
            self?.observation = nil
            if !FormSubmissionPolicyDecisionHandler.signInPaths.contains(where: { path.hasPrefix($0) }) {
                DispatchQueue.main.async { NotificationCenter.default.post(name: .catalystDidSignIn, object: nil) }
            }
        }
    }
}

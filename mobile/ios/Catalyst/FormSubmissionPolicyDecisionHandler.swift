import HotwireNative
import WebKit

extension Notification.Name {
    /// Posted when a non-Turbo form submission leaves the sign-in pages, i.e. the user signed in.
    static let catalystDidSignIn = Notification.Name("catalystDidSignIn")
    /// Posted when a non-Turbo form submission lands on a sign-in page: a step of signing in, or a sign-out.
    static let catalystDidReachSignIn = Notification.Name("catalystDidReachSignIn")
}

/// Catalyst's sign-in forms are `data-turbo="false"`, so submitting one makes WKWebView load the next
/// page on its own, outside Turbo and Hotwire's navigation stack. Once such a submission lands outside
/// the sign-in pages, the app rebuilds its tabs with fresh navigators (see SceneDelegate): the session
/// cookie is shared, so every tab opens signed in, through Turbo, and Back doesn't lead to sign-in.
struct FormSubmissionPolicyDecisionHandler: WebViewPolicyDecisionHandler {
    let name = "catalyst-form-submission"

    static let signInPaths = ["/users/sign_in", "/sign_in_with_credentials", "/users/password", "/validate_"]

    func matches(navigationAction: WKNavigationAction, configuration: Navigator.Configuration) -> Bool {
        navigationAction.targetFrame?.isMainFrame == true &&
            [.formSubmitted, .formResubmitted].contains(navigationAction.navigationType)
    }

    func handle(navigationAction: WKNavigationAction, configuration: Navigator.Configuration, navigator: Navigating) -> WebViewPolicyManager.Decision {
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
            let onSignInPage = FormSubmissionPolicyDecisionHandler.signInPaths.contains(where: { path.hasPrefix($0) })
            let name: Notification.Name = onSignInPage ? .catalystDidReachSignIn : .catalystDidSignIn
            DispatchQueue.main.async { NotificationCenter.default.post(name: name, object: nil) }
        }
    }
}

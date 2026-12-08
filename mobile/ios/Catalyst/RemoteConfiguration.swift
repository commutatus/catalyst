import Foundation
import HotwireNative
import UIKit
import WebKit

// WebKit may not expose persisted cookies through WKHTTPCookieStore until a web view has used the network process.
@MainActor
private final class WebViewCookieWarmup: NSObject, WKNavigationDelegate {
    static var warmedUp = false

    private var continuation: CheckedContinuation<Void, Never>?
    private var timeout: DispatchWorkItem?
    private var webView: WKWebView?

    func warmUp() async {
        await withCheckedContinuation { continuation in
            self.continuation = continuation

            let configuration = WKWebViewConfiguration()
            configuration.websiteDataStore = .default()
            let webView = WKWebView(frame: .zero, configuration: configuration)
            webView.navigationDelegate = self
            self.webView = webView
            webView.load(URLRequest(url: AppConfig.url(for: "/favicon.ico")))

            let timeout = DispatchWorkItem { [weak self] in self?.finish() }
            self.timeout = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: timeout)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finish()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        finish()
    }

    private func finish() {
        timeout?.cancel()
        timeout = nil
        webView?.navigationDelegate = nil
        webView?.stopLoading()
        webView = nil
        continuation?.resume()
        continuation = nil
    }
}

/// The path configuration Catalyst serves at `<mount>/hotwire_native/ios`.
/// Its `rules` go to Hotwire Native as-is; `settings.tabs` builds the tab bar.
/// Catalyst only lists tabs for a signed-in user, and the session lives in the web view, so the
/// request carries the web view's cookies.
struct RemoteConfiguration {
    struct Tab: Decodable {
        let title: String
        let path: String
        let icon: String?
        let image: String?
    }

    private struct Payload: Decodable {
        struct Settings: Decodable { let tabs: [Tab]? }
        let settings: Settings?
    }

    let data: Data
    let tabs: [Tab]

    init(data: Data) throws {
        self.data = data
        tabs = try JSONDecoder().decode(Payload.self, from: data).settings?.tabs ?? []
    }

    @MainActor
    static func fetch() async throws -> RemoteConfiguration {
        if !WebViewCookieWarmup.warmedUp {
            await WebViewCookieWarmup().warmUp()
            WebViewCookieWarmup.warmedUp = true
        }

        let sessionConfiguration = URLSessionConfiguration.ephemeral
        for cookie in await WKWebsiteDataStore.default().httpCookieStore.allCookies() {
            sessionConfiguration.httpCookieStorage?.setCookie(cookie)
        }

        var request = URLRequest(url: AppConfig.pathConfigurationURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15
        let (data, response) = try await URLSession(configuration: sessionConfiguration).data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse, userInfo: [NSLocalizedDescriptionKey: "\(AppConfig.pathConfigurationURL) returned HTTP \(http.statusCode)."])
        }
        return try RemoteConfiguration(data: data)
    }

    var hotwireTabs: [HotwireTab] {
        tabs.map { tab in
            HotwireTab(
                id: tab.path,
                title: tab.title,
                image: tab.image.flatMap { UIImage(named: $0) } ?? tab.icon.flatMap { UIImage(systemName: $0) } ?? UIImage(systemName: "square.grid.2x2"),
                url: AppConfig.url(for: tab.path)
            )
        }
    }
}

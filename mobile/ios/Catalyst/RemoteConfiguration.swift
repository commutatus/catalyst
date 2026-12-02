import Foundation
import HotwireNative
import UIKit
import WebKit

/// The path configuration Catalyst serves at `<mount>/hotwire_native/ios`.
/// Its `rules` go to Hotwire Native as-is; `settings.tabs` builds the tab bar.
/// Catalyst only lists tabs for a signed-in user, and the session lives in the web view, so the
/// request carries the web view's cookies.
struct RemoteConfiguration {
    struct Tab: Decodable {
        let title: String
        let path: String
        let icon: String?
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
                image: tab.icon.flatMap { UIImage(systemName: $0) } ?? UIImage(systemName: "square.grid.2x2"),
                url: AppConfig.url(for: tab.path)
            )
        }
    }
}

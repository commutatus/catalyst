import Foundation
import HotwireNative
import WebKit

/// Only pages from the app's own server open inside the app; any other site opens in Safari.
/// Hotwire's default routing compares hosts only, so `http://` on the same host, or another port, would stay in the app.
enum OriginPolicy {
    static func isAppOrigin(_ url: URL) -> Bool {
        let base = AppConfig.baseURL
        return url.scheme?.lowercased() == base.scheme?.lowercased() &&
            url.host?.lowercased() == base.host?.lowercased() &&
            port(of: url) == port(of: base)
    }

    private static func port(of url: URL) -> Int? {
        url.port ?? ["http": 80, "https": 443][url.scheme?.lowercased() ?? ""]
    }
}

/// Opens the app's own pages in the app.
final class AppOriginRouteDecisionHandler: RouteDecisionHandler {
    let name = "catalyst-app-origin"

    func matches(proposal: VisitProposal, configuration: Navigator.Configuration) -> Bool {
        OriginPolicy.isAppOrigin(proposal.url)
    }

    func handle(proposal: VisitProposal, configuration: Navigator.Configuration, navigator: Navigating) -> Router.Decision {
        .navigate
    }
}

/// Opens every other http(s) page in Safari, including ones on the app's host with another scheme or port.
final class OtherOriginRouteDecisionHandler: RouteDecisionHandler {
    let name = "catalyst-other-origin"
    private let safari = SafariViewControllerRouteDecisionHandler()

    func matches(proposal: VisitProposal, configuration: Navigator.Configuration) -> Bool {
        ["http", "https"].contains(proposal.url.scheme?.lowercased() ?? "") && !OriginPolicy.isAppOrigin(proposal.url)
    }

    func handle(proposal: VisitProposal, configuration: Navigator.Configuration, navigator: Navigating) -> Router.Decision {
        safari.handle(proposal: proposal, configuration: configuration, navigator: navigator)
    }
}

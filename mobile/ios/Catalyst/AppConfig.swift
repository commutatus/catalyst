import Foundation

/// Settings read from Info.plist (set in Config/Catalyst.xcconfig).
/// `CatalystBaseURL` can also be passed as a launch argument (`-CatalystBaseURL http://...`),
/// which UserDefaults picks up from the argument domain.
enum AppConfig {
    static var baseURL: URL {
        let value = UserDefaults.standard.string(forKey: "CatalystBaseURL")
            ?? Bundle.main.object(forInfoDictionaryKey: "CatalystBaseURL") as? String
        return URL(string: value ?? "")  ?? URL(string: "http://localhost:3000")!
    }

    static var mountPath: String {
        let value = UserDefaults.standard.string(forKey: "CatalystMountPath")
            ?? Bundle.main.object(forInfoDictionaryKey: "CatalystMountPath") as? String
        return value?.isEmpty == false ? value! : "/catalyst"
    }

    /// Catalyst's Hotwire Native path configuration endpoint for iOS.
    static var pathConfigurationURL: URL {
        url(for: "\(mountPath)/hotwire_native/ios")
    }

    static func url(for path: String) -> URL {
        URL(string: path, relativeTo: baseURL)!.absoluteURL
    }
}

import Foundation

/// Settings read from Info.plist (set in Config/CmAdmin.xcconfig).
/// `CmAdminBaseURL` can also be passed as a launch argument (`-CmAdminBaseURL http://...`),
/// which UserDefaults picks up from the argument domain.
enum AppConfig {
    static var baseURL: URL {
        let value = UserDefaults.standard.string(forKey: "CmAdminBaseURL")
            ?? Bundle.main.object(forInfoDictionaryKey: "CmAdminBaseURL") as? String
        return URL(string: value ?? "")  ?? URL(string: "http://localhost:3000")!
    }

    static var mountPath: String {
        let value = UserDefaults.standard.string(forKey: "CmAdminMountPath")
            ?? Bundle.main.object(forInfoDictionaryKey: "CmAdminMountPath") as? String
        return value?.isEmpty == false ? value! : "/cm_admin"
    }

    /// cm-admin's Hotwire Native path configuration endpoint for iOS.
    static var pathConfigurationURL: URL {
        url(for: "\(mountPath)/hotwire_native/ios")
    }

    static func url(for path: String) -> URL {
        URL(string: path, relativeTo: baseURL)!.absoluteURL
    }
}

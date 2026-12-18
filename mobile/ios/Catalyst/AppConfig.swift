import Foundation

/// Settings read from Info.plist (set in Config/Catalyst.xcconfig).
/// Debug builds can also take `CatalystBaseURL` and `CatalystMountPath` as launch arguments
/// (`-CatalystBaseURL http://...`), which UserDefaults picks up from the argument domain.
/// Release builds only use the values they were built with.
enum AppConfig {
    static var baseURL: URL {
        let value = setting("CatalystBaseURL")
        return URL(string: value ?? "")  ?? URL(string: "http://localhost:3000")!
    }

    static var mountPath: String {
        let value = setting("CatalystMountPath")
        return value?.isEmpty == false ? value! : "/catalyst"
    }

    private static func setting(_ key: String) -> String? {
        #if DEBUG
        if let value = UserDefaults.standard.string(forKey: key) { return value }
        #endif
        return Bundle.main.object(forInfoDictionaryKey: key) as? String
    }

    /// Keeps the web view's cookies and storage (the user's session) out of iCloud and computer backups,
    /// so a backup restored onto another device doesn't arrive signed in. Runs at launch and after sign-in,
    /// as WebKit creates these folders on first use.
    static func excludeWebDataFromBackup() {
        guard let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else { return }
        for name in ["Cookies", "WebKit"] {
            var url = library.appendingPathComponent(name, isDirectory: true)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? url.setResourceValues(values)
        }
    }

    /// Catalyst's Hotwire Native path configuration endpoint for iOS.
    static var pathConfigurationURL: URL {
        url(for: "\(mountPath)/hotwire_native/ios")
    }

    static func url(for path: String) -> URL {
        URL(string: path, relativeTo: baseURL)!.absoluteURL
    }
}

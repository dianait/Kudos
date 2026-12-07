import Foundation

/// "Send feedback" in Settings: a plain email the user sees and sends from
/// their own mail app. No server and no analytics; the subject carries the
/// app version, build and iOS version so a report can be reproduced.
enum FeedbackMail {
    static let address = "hola@dianait.dev"

    static func url(version: String, build: String, osVersion: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = address
        components.queryItems = [URLQueryItem(name: "subject", value: subject(version: version, build: build, osVersion: osVersion))]
        return components.url
    }

    static func subject(version: String, build: String, osVersion: String) -> String {
        "Kudos \(version) (\(build)) · iOS \(osVersion)"
    }

    /// The mail link for this install.
    static var current: URL? {
        let info = Bundle.main.infoDictionary
        let os = ProcessInfo.processInfo.operatingSystemVersion
        return url(
            version: info?["CFBundleShortVersionString"] as? String ?? "?",
            build: info?["CFBundleVersion"] as? String ?? "?",
            osVersion: "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        )
    }
}

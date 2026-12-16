import Foundation

/// User-selectable interface language; `.system` follows macOS preferred language automatically.
public enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case zhHans = "zh-Hans"
    case english = "en"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return L10n.t("language.system")
        case .zhHans: return "简体中文"
        case .english: return "English"
        }
    }

    /// Resolves to the concrete `.lproj` folder name inside our resource bundle.
    public var resolvedLprojCode: String {
        switch self {
        case .zhHans:
            return "zh-Hans"
        case .english:
            return "en"
        case .system:
            let preferred = Locale.preferredLanguages.first ?? "en"
            return preferred.hasPrefix("zh") ? "zh-Hans" : "en"
        }
    }
}

private final class OhMyClockResourceBundleFinder {}

/// Thin, crash-proof localization facade over standard Apple `.lproj/Localizable.strings`.
/// Avoids SwiftPM's auto-generated `Bundle.module` accessor, which hardcodes the local build path
/// and calls `fatalError` when the resource bundle lives inside `.app/Contents/Resources/`.
public enum L10n {
    private static let bundleName = "ohmyclock_OhMyClockCore"
    private static let lock = NSLock()
    private nonisolated(unsafe) static var activeLanguage: AppLanguage = .system

    /// Safely resolves `ohmyclock_OhMyClockCore.bundle` across `.app` bundles (`Contents/Resources/`),
    /// SwiftPM CLI runs, and `swift test` without ever calling `fatalError`.
    public static let resourceBundle: Bundle = {
        let candidates: [URL?] = [
            // 1. Standard signed macOS .app bundle location (`ohmyclock.app/Contents/Resources/`)
            Bundle.main.resourceURL?.appendingPathComponent("\(bundleName).bundle"),
            // 2. Executable sibling / app root fallback
            Bundle.main.bundleURL.appendingPathComponent("\(bundleName).bundle"),
            Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("\(bundleName).bundle"),
            // 3. `swift test` / XCTest bundle locations
            Bundle(for: OhMyClockResourceBundleFinder.self).resourceURL?.appendingPathComponent("\(bundleName).bundle"),
            Bundle(for: OhMyClockResourceBundleFinder.self).bundleURL.appendingPathComponent("\(bundleName).bundle"),
            Bundle(for: OhMyClockResourceBundleFinder.self).bundleURL.deletingLastPathComponent().appendingPathComponent("\(bundleName).bundle")
        ]

        for candidate in candidates.compactMap({ $0 }) {
            if let bundle = Bundle(url: candidate) {
                return bundle
            }
        }
        return Bundle.main
    }()

    public static var currentLanguage: AppLanguage {
        lock.withLock { activeLanguage }
    }

    public static func setLanguage(_ language: AppLanguage) {
        lock.withLock { activeLanguage = language }
    }

    /// Looks up a localized string for `key` using the active language (or an explicit override for testing).
    public static func t(_ key: String, language: AppLanguage? = nil) -> String {
        let resolved = (language ?? currentLanguage).resolvedLprojCode
        for candidate in [resolved, resolved.lowercased()] {
            if let path = resourceBundle.path(forResource: candidate, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                let value = bundle.localizedString(forKey: key, value: nil, table: nil)
                if value != key {
                    return value
                }
            }
        }
        return resourceBundle.localizedString(forKey: key, value: key, table: nil)
    }

    /// Formats a localized string with arguments.
    public static func tf(_ key: String, _ args: CVarArg..., language: AppLanguage? = nil) -> String {
        let format = t(key, language: language)
        return String(format: format, arguments: args)
    }
}

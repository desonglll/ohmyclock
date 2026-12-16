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

    /// Resolves to the concrete `.lproj` folder name inside `Bundle.module`.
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

/// Thin localization facade over standard Apple `.lproj/Localizable.strings` bundled via SwiftPM `Bundle.module`.
/// Avoids third-party macro/codegen dependencies while supporting instant runtime language switching.
public enum L10n {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var activeLanguage: AppLanguage = .system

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
            if let path = Bundle.module.path(forResource: candidate, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                let value = bundle.localizedString(forKey: key, value: nil, table: nil)
                if value != key {
                    return value
                }
            }
        }
        return Bundle.module.localizedString(forKey: key, value: key, table: nil)
    }

    /// Formats a localized string with arguments.
    public static func tf(_ key: String, _ args: CVarArg..., language: AppLanguage? = nil) -> String {
        let format = t(key, language: language)
        return String(format: format, arguments: args)
    }
}

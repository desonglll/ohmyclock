import Foundation

/// Actionable automation command parsed from an `ohmyclock://` URL Scheme invocation
/// (for Apple Shortcuts, Raycast, Alfred, Stream Deck, or shell scripting).
public enum OhMyClockURLCommand: Equatable, Sendable {
    case focusStart(minutes: Int)
    case focusPause
    case focusResume
    case focusStop
    case focusTogglePicker
    case standBy(state: TriStateToggle)
    case privacy(state: TriStateToggle)
    case audioGlow(state: TriStateToggle)
    case clockVisibility(state: TriStateToggle)
    case setStyle(ClockStyle)
    case setTheme(ClockTheme)
    case setFontStyle(ClockFontStyle)
    case openInsights
    case openSettings
}

public enum TriStateToggle: String, Equatable, Sendable {
    case on
    case off
    case toggle
}

/// Pure, unit-testable parser for `ohmyclock://` URL Scheme automation routes.
public enum URLCommandRouter {
    public static let scheme = "ohmyclock"

    public static func parse(_ url: URL) -> OhMyClockURLCommand? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }

        let host = (components.host ?? "").lowercased()
        let pathParts = components.path.split(separator: "/").map { $0.lowercased() }
        let route = host.isEmpty ? (pathParts.first ?? "") : host
        let subRoute = host.isEmpty ? (pathParts.dropFirst().first ?? "") : (pathParts.first ?? "")

        var query: [String: String] = [:]
        for item in components.queryItems ?? [] {
            if let value = item.value {
                query[item.name.lowercased()] = value
            }
        }

        switch route {
        case "focus":
            let action = (query["action"] ?? subRoute).lowercased()
            switch action {
            case "pause": return .focusPause
            case "resume": return .focusResume
            case "stop", "end": return .focusStop
            case "picker", "quick": return .focusTogglePicker
            default:
                if let minsStr = query["minutes"] ?? query["m"], let mins = Int(minsStr), mins >= 1 {
                    return .focusStart(minutes: min(mins, 180))
                }
                if let subMins = Int(subRoute), subMins >= 1 {
                    return .focusStart(minutes: min(subMins, 180))
                }
                return .focusTogglePicker
            }

        case "standby", "fullscreen":
            return .standBy(state: parseToggle(query["state"] ?? subRoute))

        case "privacy":
            return .privacy(state: parseToggle(query["state"] ?? subRoute))

        case "audioglow", "audio", "aura":
            return .audioGlow(state: parseToggle(query["state"] ?? subRoute))

        case "clock":
            let raw = (query["state"] ?? subRoute).lowercased()
            switch raw {
            case "show", "on", "true": return .clockVisibility(state: .on)
            case "hide", "off", "false": return .clockVisibility(state: .off)
            default: return .clockVisibility(state: .toggle)
            }

        case "style":
            let raw = (query["name"] ?? subRoute).lowercased()
            switch raw {
            case "digital": return .setStyle(.digital)
            case "analog": return .setStyle(.analog)
            case "flip": return .setStyle(.flip)
            default: return nil
            }

        case "theme":
            let raw = (query["name"] ?? subRoute).lowercased()
            if let match = ClockTheme.allCases.first(where: { $0.rawValue.lowercased() == raw }) {
                return .setTheme(match)
            }
            return nil

        case "font", "fontstyle", "typography":
            let raw = query["name"] ?? subRoute
            if let match = ClockFontStyle.parse(alias: raw) {
                return .setFontStyle(match)
            }
            return nil

        case "insights", "stats":
            return .openInsights

        case "settings", "preferences":
            return .openSettings

        default:
            return nil
        }
    }

    private static func parseToggle(_ raw: String) -> TriStateToggle {
        switch raw.lowercased() {
        case "on", "true", "1", "show", "enable", "start":
            return .on
        case "off", "false", "0", "hide", "disable", "stop":
            return .off
        default:
            return .toggle
        }
    }
}

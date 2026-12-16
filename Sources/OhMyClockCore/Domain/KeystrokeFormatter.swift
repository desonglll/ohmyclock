import AppKit
import Foundation

/// Controls which keystrokes are surfaced by the native KeyCastr HUD.
public enum KeyCastrMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case shortcutsOnly
    case allKeys

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .shortcutsOnly: return L10n.t("keycastr.shortcutsOnly")
        case .allKeys: return L10n.t("keycastr.allKeys")
        }
    }
}

/// Pure, testable value representing a captured keyboard event.
public struct KeyEventInput: Equatable, Sendable {
    public let keyCode: UInt16
    public let charactersIgnoringModifiers: String
    public let characters: String
    public let hasCommand: Bool
    public let hasControl: Bool
    public let hasOption: Bool
    public let hasShift: Bool
    public let isRepeat: Bool

    public init(
        keyCode: UInt16,
        charactersIgnoringModifiers: String,
        characters: String = "",
        hasCommand: Bool = false,
        hasControl: Bool = false,
        hasOption: Bool = false,
        hasShift: Bool = false,
        isRepeat: Bool = false
    ) {
        self.keyCode = keyCode
        self.charactersIgnoringModifiers = charactersIgnoringModifiers
        self.characters = characters
        self.hasCommand = hasCommand
        self.hasControl = hasControl
        self.hasOption = hasOption
        self.hasShift = hasShift
        self.isRepeat = isRepeat
    }

    public init(nsEvent: NSEvent) {
        let flags = nsEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)
        self.keyCode = nsEvent.keyCode
        self.charactersIgnoringModifiers = nsEvent.charactersIgnoringModifiers ?? ""
        self.characters = nsEvent.characters ?? ""
        self.hasCommand = flags.contains(.command)
        self.hasControl = flags.contains(.control)
        self.hasOption = flags.contains(.option)
        self.hasShift = flags.contains(.shift)
        self.isRepeat = nsEvent.isARepeat
    }

    public var hasCommandLikeModifier: Bool {
        hasCommand || hasControl || hasOption
    }
}

/// Formatted keystroke token ready for minimal HUD rendering.
public struct FormattedKeystroke: Equatable, Sendable {
    public let label: String
    public let isShortcut: Bool
    public let isPrintableText: Bool

    public init(label: String, isShortcut: Bool, isPrintableText: Bool) {
        self.label = label
        self.isShortcut = isShortcut
        self.isPrintableText = isPrintableText
    }
}

/// Converts macOS key codes & modifier flags into concise Apple-native key symbols.
public enum KeystrokeFormatter {
    private static let specialKeySymbols: [UInt16: String] = [
        36: "↩",   // Return
        76: "⌤",   // Keypad Enter
        48: "⇥",   // Tab
        49: "␣",   // Space
        51: "⌫",   // Delete
        117: "⌦",  // Forward Delete
        53: "⎋",   // Escape
        123: "←",
        124: "→",
        125: "↓",
        126: "↑",
        115: "↖",  // Home
        119: "↘",  // End
        116: "⇞",  // Page Up
        121: "⇟",  // Page Down
        122: "F1",
        120: "F2",
        99: "F3",
        118: "F4",
        96: "F5",
        97: "F6",
        98: "F7",
        100: "F8",
        101: "F9",
        109: "F10",
        103: "F11",
        111: "F12"
    ]

    /// Formats a key event according to `mode`. Returns `nil` if it should not be shown.
    public static func format(_ input: KeyEventInput, mode: KeyCastrMode) -> FormattedKeystroke? {
        let isSpecial = specialKeySymbols[input.keyCode] != nil
        let isShortcut = input.hasCommandLikeModifier || (input.hasShift && isSpecial)

        if mode == .shortcutsOnly && !isShortcut {
            // In shortcuts-only mode, ignore plain typing to stay distraction-free.
            // Still allow Escape when pressed cleanly as an explicit control key? Keep strictly shortcuts/chords.
            return nil
        }

        // Standard Apple modifier ordering: ⌃ ⌥ ⇧ ⌘
        var prefix = ""
        if input.hasControl { prefix += "⌃" }
        if input.hasOption { prefix += "⌥" }
        if input.hasShift && (input.hasCommandLikeModifier || isSpecial) { prefix += "⇧" }
        if input.hasCommand { prefix += "⌘" }

        if let symbol = specialKeySymbols[input.keyCode] {
            let label = prefix.isEmpty ? symbol : "\(prefix)\(symbol)"
            return FormattedKeystroke(label: label, isShortcut: isShortcut, isPrintableText: false)
        }

        if input.hasCommandLikeModifier {
            let base = cleanKeyLabel(input.charactersIgnoringModifiers).uppercased()
            guard !base.isEmpty else { return nil }
            return FormattedKeystroke(label: "\(prefix)\(base)", isShortcut: true, isPrintableText: false)
        }

        // Regular typing in `allKeys` mode
        let typed = cleanKeyLabel(input.characters.isEmpty ? input.charactersIgnoringModifiers : input.characters)
        guard !typed.isEmpty else { return nil }
        return FormattedKeystroke(label: typed, isShortcut: false, isPrintableText: true)
    }

    /// Canonical key label suitable for keyboard heatmap aggregation (never stores sequential text).
    public static func canonicalHeatmapKey(for input: KeyEventInput) -> String {
        switch input.keyCode {
        case 49: return "Space"
        case 36: return "Return"
        case 76: return "Enter"
        case 48: return "Tab"
        case 51: return "Backspace"
        case 117: return "ForwardDelete"
        case 53: return "Escape"
        case 123: return "Left"
        case 124: return "Right"
        case 125: return "Down"
        case 126: return "Up"
        default:
            if let symbol = specialKeySymbols[input.keyCode] {
                return symbol
            }
            let cleaned = cleanKeyLabel(input.charactersIgnoringModifiers).uppercased()
            if !cleaned.isEmpty {
                return cleaned
            }
            return "Key(\(input.keyCode))"
        }
    }

    private static func cleanKeyLabel(_ raw: String) -> String {
        let filtered = raw.unicodeScalars.filter { scalar in
            !CharacterSet.controlCharacters.contains(scalar)
                && scalar.value != 0xF700 // ignore private-use function glyphs
                && !(0xF700...0xF8FF).contains(scalar.value)
        }
        return String(String.UnicodeScalarView(filtered))
    }
}

import Carbon.HIToolbox
import Foundation

/// Serializable global hotkey binding using Carbon virtual keyCode + modifier mask.
public struct HotKeyBinding: Codable, Equatable, Hashable, Sendable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32

    public init(keyCode: UInt32, carbonModifiers: UInt32) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
    }

    public static let defaultModifiers: UInt32 = UInt32(cmdKey | optionKey | controlKey)

    /// Requires at least one command-like modifier (`⌘`, `⌥`, or `⌃`) so normal typing is never hijacked.
    public var isValidGlobalShortcut: Bool {
        let hasModifier = (carbonModifiers & UInt32(cmdKey | optionKey | controlKey)) != 0
        return hasModifier
    }

    /// Standard Apple modifier order (`⌃⌥⇧⌘`) + key glyph.
    public var displayString: String {
        var result = ""
        if (carbonModifiers & UInt32(controlKey)) != 0 { result += "⌃" }
        if (carbonModifiers & UInt32(optionKey)) != 0 { result += "⌥" }
        if (carbonModifiers & UInt32(shiftKey)) != 0 { result += "⇧" }
        if (carbonModifiers & UInt32(cmdKey)) != 0 { result += "⌘" }
        result += Self.keyLabel(for: keyCode)
        return result
    }

    public static func carbonModifiers(
        command: Bool,
        option: Bool,
        control: Bool,
        shift: Bool
    ) -> UInt32 {
        var mask: UInt32 = 0
        if command { mask |= UInt32(cmdKey) }
        if option { mask |= UInt32(optionKey) }
        if control { mask |= UInt32(controlKey) }
        if shift { mask |= UInt32(shiftKey) }
        return mask
    }

    public static func keyLabel(for keyCode: UInt32) -> String {
        let map: [UInt32: String] = [
            UInt32(kVK_ANSI_A): "A", UInt32(kVK_ANSI_B): "B", UInt32(kVK_ANSI_C): "C",
            UInt32(kVK_ANSI_D): "D", UInt32(kVK_ANSI_E): "E", UInt32(kVK_ANSI_F): "F",
            UInt32(kVK_ANSI_G): "G", UInt32(kVK_ANSI_H): "H", UInt32(kVK_ANSI_I): "I",
            UInt32(kVK_ANSI_J): "J", UInt32(kVK_ANSI_K): "K", UInt32(kVK_ANSI_L): "L",
            UInt32(kVK_ANSI_M): "M", UInt32(kVK_ANSI_N): "N", UInt32(kVK_ANSI_O): "O",
            UInt32(kVK_ANSI_P): "P", UInt32(kVK_ANSI_Q): "Q", UInt32(kVK_ANSI_R): "R",
            UInt32(kVK_ANSI_S): "S", UInt32(kVK_ANSI_T): "T", UInt32(kVK_ANSI_U): "U",
            UInt32(kVK_ANSI_V): "V", UInt32(kVK_ANSI_W): "W", UInt32(kVK_ANSI_X): "X",
            UInt32(kVK_ANSI_Y): "Y", UInt32(kVK_ANSI_Z): "Z",
            UInt32(kVK_ANSI_0): "0", UInt32(kVK_ANSI_1): "1", UInt32(kVK_ANSI_2): "2",
            UInt32(kVK_ANSI_3): "3", UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5",
            UInt32(kVK_ANSI_6): "6", UInt32(kVK_ANSI_7): "7", UInt32(kVK_ANSI_8): "8",
            UInt32(kVK_ANSI_9): "9",
            UInt32(kVK_Space): "␣", UInt32(kVK_Return): "↩", UInt32(kVK_Tab): "⇥",
            UInt32(kVK_ANSI_Minus): "-", UInt32(kVK_ANSI_Equal): "=",
            UInt32(kVK_ANSI_LeftBracket): "[", UInt32(kVK_ANSI_RightBracket): "]",
            UInt32(kVK_ANSI_Semicolon): ";", UInt32(kVK_ANSI_Quote): "'",
            UInt32(kVK_ANSI_Comma): ",", UInt32(kVK_ANSI_Period): ".",
            UInt32(kVK_ANSI_Slash): "/", UInt32(kVK_ANSI_Grave): "`"
        ]
        return map[keyCode] ?? "K\(keyCode)"
    }
}

/// Pure, debounced matcher for `⌥ Option + Middle Mouse Button` (scroll-wheel click, buttonNumber == 2)
/// used to toggle Fullscreen StandBy mode globally from anywhere on macOS.
public struct OptionMiddleClickTrigger: Sendable {
    public static let middleButtonNumber = 2

    public let debounceInterval: TimeInterval
    private var lastTriggerTimestamp: TimeInterval = -.greatestFiniteMagnitude

    public init(debounceInterval: TimeInterval = 0.25) {
        self.debounceInterval = debounceInterval
    }

    /// Returns `true` when the event is a pure `⌥ Option + Middle Mouse` press outside the debounce window.
    public mutating func shouldTrigger(
        buttonNumber: Int,
        optionPressed: Bool,
        otherModifiersPressed: Bool,
        timestamp: TimeInterval
    ) -> Bool {
        guard buttonNumber == Self.middleButtonNumber,
              optionPressed,
              !otherModifiersPressed else {
            return false
        }
        guard (timestamp - lastTriggerTimestamp) >= debounceInterval else {
            return false
        }
        lastTriggerTimestamp = timestamp
        return true
    }
}

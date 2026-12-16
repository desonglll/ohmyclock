import SwiftUI

/// Color palettes inspired by iPhone StandBy Mode.
public enum ClockTheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case standByClassic
    case nightRed
    case warmAmber
    case graphite

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .standByClassic: return L10n.t("theme.standByClassic")
        case .nightRed: return L10n.t("theme.nightRed")
        case .warmAmber: return L10n.t("theme.warmAmber")
        case .graphite: return L10n.t("theme.graphite")
        }
    }

    /// Deep OLED-like dial surface color.
    public var backgroundColor: Color {
        switch self {
        case .standByClassic: return Color(red: 0.04, green: 0.04, blue: 0.05)
        case .nightRed: return Color(red: 0.03, green: 0.01, blue: 0.01)
        case .warmAmber: return Color(red: 0.045, green: 0.038, blue: 0.03)
        case .graphite: return Color(red: 0.07, green: 0.075, blue: 0.085)
        }
    }

    /// Subtle ambient glow color radiating from the center of the dial.
    public var ambientGlowColor: Color {
        switch self {
        case .standByClassic: return Color.white.opacity(0.055)
        case .nightRed: return Color(red: 0.95, green: 0.16, blue: 0.14).opacity(0.14)
        case .warmAmber: return Color(red: 1.0, green: 0.68, blue: 0.25).opacity(0.11)
        case .graphite: return Color.white.opacity(0.04)
        }
    }

    /// Primary time digits and hour/minute hands.
    public var primaryInk: Color {
        switch self {
        case .standByClassic: return Color(red: 0.97, green: 0.97, blue: 0.98)
        case .nightRed: return Color(red: 1.0, green: 0.23, blue: 0.19)
        case .warmAmber: return Color(red: 1.0, green: 0.84, blue: 0.56)
        case .graphite: return Color(red: 0.84, green: 0.86, blue: 0.89)
        }
    }

    /// Secondary markers (minor ticks, subtle numerals, AM/PM badge).
    public var secondaryInk: Color {
        switch self {
        case .standByClassic: return Color.white.opacity(0.38)
        case .nightRed: return Color(red: 0.95, green: 0.22, blue: 0.18).opacity(0.42)
        case .warmAmber: return Color(red: 1.0, green: 0.78, blue: 0.44).opacity(0.42)
        case .graphite: return Color.white.opacity(0.30)
        }
    }

    /// Signature StandBy accent color (second hand, active colon accent).
    public var accentColor: Color {
        switch self {
        case .standByClassic: return Color(red: 1.0, green: 0.58, blue: 0.0) // StandBy Orange
        case .nightRed: return Color(red: 1.0, green: 0.32, blue: 0.24)
        case .warmAmber: return Color(red: 1.0, green: 0.62, blue: 0.12)
        case .graphite: return Color(red: 0.96, green: 0.96, blue: 0.98)
        }
    }

    /// Hairline rim border for crisp separation over dark wallpapers.
    public var bezelBorderColor: Color {
        switch self {
        case .standByClassic: return Color.white.opacity(0.14)
        case .nightRed: return Color(red: 1.0, green: 0.24, blue: 0.20).opacity(0.22)
        case .warmAmber: return Color(red: 1.0, green: 0.78, blue: 0.42).opacity(0.18)
        case .graphite: return Color.white.opacity(0.12)
        }
    }
}

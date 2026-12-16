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

    /// Theme-bespoke organic liquid luminance harmony for Audio Reactive Ambient Glow.
    public var audioAuraPalette: AudioAuraPalette {
        switch self {
        case .standByClassic:
            // Solaris Silk: StandBy orange + coral sunburst + champagne rim highlight + deep twilight indigo depth
            return AudioAuraPalette(
                primary: Color(red: 1.00, green: 0.58, blue: 0.04),
                secondary: Color(red: 1.00, green: 0.34, blue: 0.24),
                highlight: Color(red: 1.00, green: 0.93, blue: 0.80),
                deep: Color(red: 0.20, green: 0.30, blue: 0.62),
                driftSpeed: 1.00,
                opacityScale: 1.00
            )
        case .nightRed:
            // Crimson Ember: strictly low-glare ruby/crimson breathing ember that preserves night vision
            return AudioAuraPalette(
                primary: Color(red: 0.95, green: 0.14, blue: 0.14),
                secondary: Color(red: 0.68, green: 0.05, blue: 0.12),
                highlight: Color(red: 1.00, green: 0.42, blue: 0.30),
                deep: Color(red: 0.40, green: 0.03, blue: 0.08),
                driftSpeed: 0.78,
                opacityScale: 0.84
            )
        case .warmAmber:
            // Molten Gold: warm analog tube-amp golden caustics and candlelight ivory sheen
            return AudioAuraPalette(
                primary: Color(red: 1.00, green: 0.68, blue: 0.18),
                secondary: Color(red: 0.92, green: 0.42, blue: 0.08),
                highlight: Color(red: 1.00, green: 0.91, blue: 0.68),
                deep: Color(red: 0.48, green: 0.24, blue: 0.06),
                driftSpeed: 0.86,
                opacityScale: 0.96
            )
        case .graphite:
            // Liquid Titanium: architectural platinum, arctic silver-blue, and mist violet studio glass refraction
            return AudioAuraPalette(
                primary: Color(red: 0.52, green: 0.68, blue: 0.90),
                secondary: Color(red: 0.62, green: 0.54, blue: 0.88),
                highlight: Color(red: 0.92, green: 0.95, blue: 1.00),
                deep: Color(red: 0.30, green: 0.38, blue: 0.52),
                driftSpeed: 0.92,
                opacityScale: 0.92
            )
        }
    }
}

/// Curated 4-tone ambient luminance harmony tailored to each `ClockTheme`.
public struct AudioAuraPalette: Equatable, Sendable {
    public let primary: Color
    public let secondary: Color
    public let highlight: Color
    public let deep: Color
    /// Base orbital motion multiplier so Night Red breathes slower and Classic flows briskly.
    public let driftSpeed: Double
    /// Theme-specific visual restraint (e.g. Night Red stays dimmer to protect dark-adapted eyes).
    public let opacityScale: Double

    public init(
        primary: Color,
        secondary: Color,
        highlight: Color,
        deep: Color,
        driftSpeed: Double = 1.0,
        opacityScale: Double = 1.0
    ) {
        self.primary = primary
        self.secondary = secondary
        self.highlight = highlight
        self.deep = deep
        self.driftSpeed = driftSpeed
        self.opacityScale = opacityScale
    }
}

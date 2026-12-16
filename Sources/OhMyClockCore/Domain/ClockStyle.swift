import CoreGraphics
import Foundation

/// Display mode of the clock window: Rectangular Digital, Circular Analog, or Mechanical Flip Clock.
public enum ClockStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case digital
    case analog
    case flip

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .digital: return L10n.t("style.digital")
        case .analog: return L10n.t("style.analog")
        case .flip: return L10n.t("style.flip")
        }
    }

    public var symbolName: String {
        switch self {
        case .digital: return "rectangle.roundedtop"
        case .analog: return "clock"
        case .flip: return "rectangle.split.2x1"
        }
    }

    /// Cycles cleanly through Digital → Analog → Flip → Digital.
    public var toggled: ClockStyle {
        switch self {
        case .digital: return .analog
        case .analog: return .flip
        case .flip: return .digital
        }
    }

    /// Computes exact floating window size for any continuous scale factor and displayed information.
    public func windowSize(
        scale: Double,
        showSeconds: Bool = false,
        hasMetadataLine: Bool = false
    ) -> CGSize {
        let clampedScale = ClockSize.clampScale(scale)
        switch self {
        case .digital:
            let baseWidth: Double = showSeconds ? 276.0 : 216.0
            let baseHeight: Double = hasMetadataLine ? 116.0 : 96.0
            return CGSize(
                width: round(baseWidth * clampedScale),
                height: round(baseHeight * clampedScale)
            )
        case .analog:
            let diameter = round(174.0 * clampedScale)
            return CGSize(width: diameter, height: diameter)
        case .flip:
            let baseWidth: Double = showSeconds ? 296.0 : 226.0
            let baseHeight: Double = hasMetadataLine ? 124.0 : 104.0
            return CGSize(
                width: round(baseWidth * clampedScale),
                height: round(baseHeight * clampedScale)
            )
        }
    }

    /// Continuous rounded-rectangle corner radius matching the current scale.
    public static func digitalCornerRadius(scale: Double) -> CGFloat {
        let clampedScale = ClockSize.clampScale(scale)
        return min(max(round(26.0 * clampedScale), 16.0), 46.0)
    }
}

/// Quick floating size presets mapped onto continuous scale factors.
public enum ClockSize: String, CaseIterable, Identifiable, Codable, Sendable {
    case compact
    case standard
    case large

    public static let minScale: Double = 0.65
    public static let maxScale: Double = 1.85

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .compact: return L10n.t("size.compact")
        case .standard: return L10n.t("size.standard")
        case .large: return L10n.t("size.large")
        }
    }

    public var shortName: String {
        switch self {
        case .compact: return L10n.t("size.short.compact")
        case .standard: return L10n.t("size.short.standard")
        case .large: return L10n.t("size.short.large")
        }
    }

    public var scaleValue: Double {
        switch self {
        case .compact: return 0.80
        case .standard: return 1.00
        case .large: return 1.25
        }
    }

    public static func clampScale(_ scale: Double) -> Double {
        min(max(scale, minScale), maxScale)
    }

    public static func matchingPreset(for scale: Double) -> ClockSize? {
        allCases.first { abs($0.scaleValue - scale) < 0.02 }
    }

    public func windowSize(
        for style: ClockStyle,
        showSeconds: Bool = false,
        hasMetadataLine: Bool = false
    ) -> CGSize {
        style.windowSize(
            scale: scaleValue,
            showSeconds: showSeconds,
            hasMetadataLine: hasMetadataLine
        )
    }

    public var digitalCornerRadius: CGFloat {
        ClockStyle.digitalCornerRadius(scale: scaleValue)
    }
}

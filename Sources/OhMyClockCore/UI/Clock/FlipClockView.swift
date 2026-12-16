import SwiftUI

/// Classic mechanical split-flap Flip Clock adapted to all 4 StandBy palettes.
/// Reused seamlessly across the corner floating widget, Focus Timer countdown, and Fullscreen StandBy mode.
public struct FlipClockView: View {
    public let settings: ClockSettings
    public let focusTimer: FocusTimerEngine?
    public let showBackground: Bool

    public init(
        settings: ClockSettings,
        focusTimer: FocusTimerEngine? = nil,
        showBackground: Bool = true
    ) {
        self.settings = settings
        self.focusTimer = focusTimer
        self.showBackground = showBackground
    }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let snapshot = TimeSnapshot(date: context.date, calendar: settings.timezonePreset.calendar)
            let theme = settings.effectiveTheme(at: context.date)
            let isFocusing = focusTimer?.isActive ?? false
            let tzBadge = isFocusing ? nil : settings.timezonePreset.badgeLabel

            GeometryReader { proxy in
                let size = proxy.size
                let metadata: String? = if isFocusing, let timer = focusTimer {
                    timer.phase == .paused
                        ? L10n.tf("focus.pausedBadge", timer.totalMinutes)
                        : L10n.tf("focus.runningBadge", timer.totalMinutes)
                } else {
                    snapshot.metadataLine(
                        showDate: settings.showDate,
                        showWeekday: settings.showWeekday,
                        compact: false,
                        language: settings.appLanguage
                    )
                }
                let hasMetadata = metadata != nil
                let showSecs = !isFocusing && settings.showSeconds
                let tileCount: CGFloat = showSecs ? 3.0 : 2.0
                let hPad = size.width * 0.055
                let gap = max(5, size.width * 0.028)
                let availW = max(60, size.width - hPad * 2 - gap * (tileCount - 1))
                let tileW = availW / tileCount
                let metaReserve: CGFloat = hasMetadata ? max(16, size.height * 0.19) : 0
                let focusReserve: CGFloat = isFocusing ? max(8, size.height * 0.09) : 0
                let tileH = max(36, min(size.height - metaReserve - focusReserve - size.height * 0.18, tileW * 1.12))
                let digitSize = min(tileH * 0.66, tileW * 0.56)
                let metaSize = max(9.5, min(size.height * 0.125, digitSize * 0.28))

                ZStack {
                    if showBackground {
                        theme.backgroundColor
                        RadialGradient(
                            colors: [theme.ambientGlowColor, .clear],
                            center: .center,
                            startRadius: 4,
                            endRadius: max(size.width, size.height) * 0.68
                        )
                    }

                    VStack(spacing: hasMetadata ? max(4, size.height * 0.045) : 0) {
                        if let metadata {
                            HStack(spacing: 6) {
                                if let tzBadge {
                                    Text(tzBadge)
                                        .foregroundStyle(theme.accentColor.opacity(0.90))
                                }
                                Text(metadata)
                                    .foregroundStyle(isFocusing ? theme.accentColor.opacity(0.92) : theme.primaryInk.opacity(0.68))
                            }
                            .font(settings.clockFontStyle.metadataFont(size: metaSize))
                            .tracking(settings.clockFontStyle.metadataTracking)
                            .lineLimit(1)
                        }

                        if isFocusing, let timer = focusTimer {
                            let parts = timer.formattedRemaining.split(separator: ":").map(String.init)
                            let leftVal = parts.first ?? "00"
                            let rightVal = parts.count > 1 ? parts[1] : "00"
                            HStack(spacing: gap) {
                                flipTile(value: leftVal, width: tileW, height: tileH, fontSize: digitSize, theme: theme, accentInk: false, badge: nil)
                                flipTile(value: rightVal, width: tileW, height: tileH, fontSize: digitSize, theme: theme, accentInk: true, badge: nil)
                            }
                        } else {
                            let hourText = snapshot.hourString(uses24HourFormat: settings.uses24HourFormat)
                            let leftBadge: String? = (!settings.uses24HourFormat) ? snapshot.meridiemText : (!hasMetadata ? tzBadge : nil)
                            HStack(spacing: gap) {
                                flipTile(
                                    value: hourText,
                                    width: tileW,
                                    height: tileH,
                                    fontSize: digitSize,
                                    theme: theme,
                                    accentInk: false,
                                    badge: leftBadge
                                )
                                flipTile(
                                    value: snapshot.minuteString,
                                    width: tileW,
                                    height: tileH,
                                    fontSize: digitSize,
                                    theme: theme,
                                    accentInk: false,
                                    badge: nil
                                )
                                if showSecs {
                                    flipTile(
                                        value: snapshot.secondString,
                                        width: tileW,
                                        height: tileH,
                                        fontSize: digitSize,
                                        theme: theme,
                                        accentInk: true,
                                        badge: nil
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, hPad)

                    if isFocusing, let timer = focusTimer {
                        VStack {
                            Spacer()
                            GeometryReader { barGeo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(theme.secondaryInk.opacity(0.18))
                                    Capsule()
                                        .fill(theme.accentColor)
                                        .frame(width: max(4, barGeo.size.width * CGFloat(timer.progress)))
                                }
                            }
                            .frame(height: max(2.5, size.height * 0.025))
                            .padding(.horizontal, size.width * 0.14)
                            .padding(.bottom, max(5, size.height * 0.05))
                        }
                    }
                }
                .frame(width: size.width, height: size.height)
                .id(settings.clockFontStyle)
            }
        }
    }

    private func flipTile(
        value: String,
        width: CGFloat,
        height: CGFloat,
        fontSize: CGFloat,
        theme: ClockTheme,
        accentInk: Bool,
        badge: String?
    ) -> some View {
        let radius = max(7, min(18, height * 0.14))

        return ZStack {
            // Split-flap mechanical housing with subtle top/bottom luminance contrast
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.10),
                            Color.white.opacity(0.055),
                            Color.black.opacity(0.20),
                            Color.white.opacity(0.035)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(theme.bezelBorderColor.opacity(1.2), lineWidth: 0.9)
                )

            Text(value)
                .font(settings.clockFontStyle.flipDigitFont(size: fontSize))
                .tracking(settings.clockFontStyle.digitTracking)
                .monospacedDigit()
                .foregroundStyle(accentInk ? theme.accentColor.opacity(0.95) : theme.primaryInk)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.30, dampingFraction: 0.82), value: value)
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            // Signature mechanical center hinge seam + side hinge notches
            Rectangle()
                .fill(Color.black.opacity(0.68))
                .frame(height: max(1.4, height * 0.022))

            HStack {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.black.opacity(0.75))
                    .frame(width: max(2.5, width * 0.035), height: max(6, height * 0.12))
                Spacer()
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.black.opacity(0.75))
                    .frame(width: max(2.5, width * 0.035), height: max(6, height * 0.12))
            }

            if let badge {
                VStack {
                    HStack {
                        Text(badge)
                            .font(settings.clockFontStyle.badgeFont(size: max(8, fontSize * 0.17)))
                            .foregroundStyle(theme.accentColor.opacity(0.85))
                            .padding(.top, max(4, height * 0.07))
                            .padding(.leading, max(5, width * 0.08))
                        Spacer()
                    }
                    Spacer()
                }
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

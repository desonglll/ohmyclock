import SwiftUI

/// StandBy-inspired rectangular digital timepiece.
/// Reused seamlessly across the corner floating widget, Focus Timer countdown, World Clock, and Fullscreen StandBy mode.
public struct DigitalClockView: View {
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
                let fontSize = computeDigitFontSize(for: size, hasMetadata: hasMetadata, showSeconds: showSecs)
                let metaFontSize = max(10, min(size.height * 0.145, fontSize * 0.27))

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

                    // Top subtle corner badges: optional non-local timezone (top-left) and AM/PM (top-right)
                    if tzBadge != nil || (!isFocusing && !settings.uses24HourFormat) {
                        VStack {
                            HStack {
                                if let tzBadge {
                                    Text(tzBadge)
                                        .font(settings.clockFontStyle.badgeFont(size: max(8.5, fontSize * 0.16)))
                                        .tracking(settings.clockFontStyle.metadataTracking)
                                        .foregroundStyle(theme.accentColor.opacity(0.88))
                                        .padding(.top, size.height * 0.09)
                                        .padding(.leading, size.width * 0.06)
                                }
                                Spacer()
                                if !isFocusing && !settings.uses24HourFormat {
                                    Text(snapshot.meridiemText)
                                        .font(settings.clockFontStyle.badgeFont(size: max(9, fontSize * 0.19)))
                                        .tracking(settings.clockFontStyle.metadataTracking)
                                        .foregroundStyle(theme.secondaryInk)
                                        .padding(.top, size.height * 0.10)
                                        .padding(.trailing, size.width * 0.06)
                                }
                            }
                            Spacer()
                        }
                    }

                    VStack(spacing: hasMetadata ? max(1, size.height * 0.015) : 0) {
                        if let metadata {
                            Text(metadata)
                                .font(settings.clockFontStyle.metadataFont(size: metaFontSize))
                                .tracking(settings.clockFontStyle.metadataTracking)
                                .foregroundStyle(isFocusing ? theme.accentColor.opacity(0.90) : theme.primaryInk.opacity(0.68))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }

                        if isFocusing, let timer = focusTimer {
                            Text(timer.formattedRemaining)
                                .font(settings.clockFontStyle.digitFont(size: fontSize))
                                .tracking(settings.clockFontStyle.digitTracking)
                                .monospacedDigit()
                                .foregroundStyle(theme.primaryInk)
                                .contentTransition(.numericText())
                                .minimumScaleFactor(0.62)
                                .lineLimit(1)
                        } else {
                            HStack(alignment: .firstTextBaseline, spacing: fontSize * 0.04) {
                                Text(snapshot.hourString(uses24HourFormat: settings.uses24HourFormat))
                                    .contentTransition(.numericText())

                                colonView(fontSize: fontSize, isDimmed: snapshot.second % 2 == 1, theme: theme)

                                Text(snapshot.minuteString)
                                    .contentTransition(.numericText())

                                if settings.showSeconds {
                                    colonView(fontSize: fontSize, isDimmed: snapshot.second % 2 == 1, theme: theme)

                                    Text(snapshot.secondString)
                                        .foregroundStyle(theme.accentColor.opacity(0.92))
                                        .contentTransition(.numericText())
                                }
                            }
                            .font(settings.clockFontStyle.digitFont(size: fontSize))
                            .tracking(settings.clockFontStyle.digitTracking)
                            .monospacedDigit()
                            .foregroundStyle(theme.primaryInk)
                            .minimumScaleFactor(0.62)
                            .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, size.width * 0.055)
                    .shadow(color: theme.ambientGlowColor.opacity(1.6), radius: 10, x: 0, y: 0)
                    .animation(.easeInOut(duration: 0.35), value: snapshot.minute)
                    .animation(.easeInOut(duration: 0.25), value: snapshot.second)

                    // Subtle bottom focus progress hairline when Focus Timer is active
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
                            .padding(.bottom, max(5, size.height * 0.06))
                        }
                    }
                }
                .frame(width: size.width, height: size.height)
                .id(settings.clockFontStyle)
            }
        }
    }

    private func colonView(fontSize: CGFloat, isDimmed: Bool, theme: ClockTheme) -> some View {
        Text(":")
            .foregroundStyle(
                theme == .standByClassic
                    ? theme.primaryInk.opacity(isDimmed ? 0.55 : 0.96)
                    : theme.accentColor.opacity(isDimmed ? 0.45 : 0.96)
            )
            .offset(y: fontSize * settings.clockFontStyle.colonOffsetFactor)
            .animation(.easeInOut(duration: 0.45), value: isDimmed)
    }

    private func computeDigitFontSize(for size: CGSize, hasMetadata: Bool, showSeconds: Bool) -> CGFloat {
        let heightRatio: CGFloat = hasMetadata ? 0.48 : 0.62
        let heightDriven = size.height * heightRatio
        let widthFactor: CGFloat = showSeconds ? 0.205 : 0.295
        let widthDriven = size.width * widthFactor
        return min(heightDriven, widthDriven)
    }
}

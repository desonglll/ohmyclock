import SwiftUI

/// StandBy-inspired rectangular digital timepiece. Purely focused on time (with optional date & weekday).
public struct DigitalClockView: View {
    public let settings: ClockSettings

    public init(settings: ClockSettings) {
        self.settings = settings
    }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let snapshot = TimeSnapshot(date: context.date)
            GeometryReader { proxy in
                let size = proxy.size
                let metadata = snapshot.metadataLine(
                    showDate: settings.showDate,
                    showWeekday: settings.showWeekday,
                    compact: false
                )
                let hasMetadata = metadata != nil
                let fontSize = computeDigitFontSize(for: size, hasMetadata: hasMetadata)
                let metaFontSize = max(10, min(size.height * 0.145, fontSize * 0.27))
                let theme = settings.theme

                ZStack {
                    theme.backgroundColor
                    RadialGradient(
                        colors: [theme.ambientGlowColor, .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: max(size.width, size.height) * 0.68
                    )

                    if !settings.uses24HourFormat {
                        VStack {
                            HStack {
                                Spacer()
                                Text(snapshot.meridiemText)
                                    .font(.system(size: max(9, fontSize * 0.19), weight: .bold, design: .rounded))
                                    .tracking(0.6)
                                    .foregroundStyle(theme.secondaryInk)
                                    .padding(.top, size.height * 0.10)
                                    .padding(.trailing, size.width * 0.06)
                            }
                            Spacer()
                        }
                    }

                    VStack(spacing: hasMetadata ? max(1, size.height * 0.015) : 0) {
                        if let metadata {
                            Text(metadata)
                                .font(.system(size: metaFontSize, weight: .semibold, design: .rounded))
                                .tracking(0.5)
                                .foregroundStyle(theme.primaryInk.opacity(0.68))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }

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
                        .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryInk)
                        .minimumScaleFactor(0.62)
                        .lineLimit(1)
                    }
                    .padding(.horizontal, size.width * 0.055)
                    .shadow(color: theme.ambientGlowColor.opacity(1.6), radius: 10, x: 0, y: 0)
                    .animation(.easeInOut(duration: 0.35), value: snapshot.minute)
                    .animation(.easeInOut(duration: 0.25), value: snapshot.second)
                }
                .frame(width: size.width, height: size.height)
            }
        }
    }

    private func colonView(fontSize: CGFloat, isDimmed: Bool, theme: ClockTheme) -> some View {
        Text(":")
            .foregroundStyle(
                settings.theme == .standByClassic
                    ? theme.primaryInk.opacity(isDimmed ? 0.55 : 0.96)
                    : theme.accentColor.opacity(isDimmed ? 0.45 : 0.96)
            )
            .offset(y: -fontSize * 0.065)
            .animation(.easeInOut(duration: 0.45), value: isDimmed)
    }

    private func computeDigitFontSize(for size: CGSize, hasMetadata: Bool) -> CGFloat {
        let heightRatio: CGFloat = hasMetadata ? 0.48 : 0.62
        let heightDriven = size.height * heightRatio
        let widthFactor: CGFloat = settings.showSeconds ? 0.205 : 0.295
        let widthDriven = size.width * widthFactor
        return min(heightDriven, widthDriven)
    }
}

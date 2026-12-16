import SwiftUI

/// StandBy-inspired circular analog timepiece rendered crisply with SwiftUI Canvas.
/// Supports Auto Night Red, an optional glowing Focus Timer outer ring, and Fullscreen StandBy reuse.
public struct AnalogClockView: View {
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
        let interval: TimeInterval = (settings.showSeconds && settings.smoothSecondHand) ? (1.0 / 24.0) : 1.0
        TimelineView(.periodic(from: .now, by: interval)) { context in
            let snapshot = TimeSnapshot(date: context.date, calendar: settings.timezonePreset.calendar)
            let theme = settings.effectiveTheme(at: context.date)
            let smooth = settings.showSeconds && settings.smoothSecondHand
            let showSeconds = settings.showSeconds
            let isFocusing = focusTimer?.isActive ?? false
            let focusProgress = focusTimer?.progress ?? 0
            let tzBadge = isFocusing ? nil : settings.timezonePreset.badgeLabel
            let metadata: String? = if isFocusing, let timer = focusTimer {
                timer.formattedRemaining
            } else {
                snapshot.metadataLine(
                    showDate: settings.showDate,
                    showWeekday: settings.showWeekday,
                    compact: true,
                    language: settings.appLanguage
                )
            }

            ZStack {
                if showBackground {
                    theme.backgroundColor

                    RadialGradient(
                        colors: [theme.ambientGlowColor, .clear],
                        center: .center,
                        startRadius: 2,
                        endRadius: 240
                    )
                }

                Canvas { canvasContext, size in
                    drawDial(
                        in: &canvasContext,
                        size: size,
                        snapshot: snapshot,
                        theme: theme,
                        smooth: smooth,
                        showSeconds: showSeconds,
                        metadata: metadata,
                        tzBadge: tzBadge,
                        isFocusing: isFocusing,
                        focusProgress: focusProgress
                    )
                }
                .id(settings.clockFontStyle)
            }
        }
    }

    private func drawDial(
        in context: inout GraphicsContext,
        size: CGSize,
        snapshot: TimeSnapshot,
        theme: ClockTheme,
        smooth: Bool,
        showSeconds: Bool,
        metadata: String?,
        tzBadge: String?,
        isFocusing: Bool,
        focusProgress: Double
    ) {
        let diameter = min(size.width, size.height)
        let radius = diameter * 0.5
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)

        // 0. Subtle luminous Focus Timer progress arc around the outer bezel when focusing
        if isFocusing {
            let ringRadius = radius * 0.962
            let ringWidth = max(2.2, diameter * 0.016)
            var track = Path()
            track.addArc(center: center, radius: ringRadius, startAngle: .degrees(-90), endAngle: .degrees(270), clockwise: false)
            context.stroke(track, with: .color(theme.secondaryInk.opacity(0.20)), style: StrokeStyle(lineWidth: ringWidth))

            var arc = Path()
            arc.addArc(
                center: center,
                radius: ringRadius,
                startAngle: .degrees(-90),
                endAngle: .degrees(-90 + 360 * focusProgress),
                clockwise: false
            )
            context.stroke(arc, with: .color(theme.accentColor), style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
        }

        // 1. Precision 60-minute dial ticks
        let outerTickRadius = radius * (isFocusing ? 0.885 : 0.905)
        for tick in 0..<60 {
            let angle = Double(tick) * 6.0 * .pi / 180.0 - .pi / 2.0
            let isCardinal = tick % 15 == 0
            let isHour = tick % 5 == 0

            let tickLength: CGFloat = if isCardinal {
                radius * 0.115
            } else if isHour {
                radius * 0.088
            } else {
                radius * 0.044
            }

            let lineWidth: CGFloat = if isCardinal {
                max(2.0, diameter * 0.015)
            } else if isHour {
                max(1.5, diameter * 0.0115)
            } else {
                max(0.8, diameter * 0.006)
            }

            let innerTickRadius = outerTickRadius - tickLength
            let start = CGPoint(
                x: center.x + CGFloat(cos(angle)) * innerTickRadius,
                y: center.y + CGFloat(sin(angle)) * innerTickRadius
            )
            let end = CGPoint(
                x: center.x + CGFloat(cos(angle)) * outerTickRadius,
                y: center.y + CGFloat(sin(angle)) * outerTickRadius
            )

            var tickPath = Path()
            tickPath.move(to: start)
            tickPath.addLine(to: end)

            let tickColor: Color = if isCardinal {
                theme.primaryInk.opacity(0.95)
            } else if isHour {
                theme.primaryInk.opacity(0.75)
            } else {
                theme.secondaryInk.opacity(0.65)
            }

            context.stroke(
                tickPath,
                with: .color(tickColor),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
        }

        // 2. Minimal StandBy cardinal numerals (12, 3, 6, 9)
        let numeralRadius = radius * 0.665
        let numeralFontSize = max(10, diameter * 0.095)
        let cardinals: [(String, Double)] = [
            ("12", -.pi / 2.0),
            ("3", 0.0),
            ("6", .pi / 2.0),
            ("9", .pi)
        ]

        for (label, angle) in cardinals {
            let pos = CGPoint(
                x: center.x + CGFloat(cos(angle)) * numeralRadius,
                y: center.y + CGFloat(sin(angle)) * numeralRadius
            )
            let text = Text(label)
                .font(settings.clockFontStyle.numeralFont(size: numeralFontSize))
                .foregroundStyle(theme.primaryInk.opacity(0.92))
            context.draw(context.resolve(text), at: pos, anchor: .center)
        }

        // 2.5 Optional subtle non-local timezone label above center hub
        if let tzBadge {
            let tzFontSize = max(8.0, diameter * 0.058)
            let tzCenter = CGPoint(x: center.x, y: center.y - radius * 0.32)
            let resolvedTZ = context.resolve(
                Text(tzBadge)
                    .font(settings.clockFontStyle.badgeFont(size: tzFontSize))
                    .tracking(settings.clockFontStyle.metadataTracking)
                    .foregroundStyle(theme.accentColor.opacity(0.86))
            )
            context.draw(resolvedTZ, at: tzCenter, anchor: .center)
        }

        // 3. Optional Dial Complication (Focus countdown or Date/Weekday) placed cleanly below center hub
        if let metadata {
            let compFontSize = max(8.5, diameter * 0.068)
            let compCenter = CGPoint(x: center.x, y: center.y + radius * 0.325)
            let resolvedText = context.resolve(
                Text(metadata)
                    .font(settings.clockFontStyle.metadataFont(size: compFontSize))
                    .monospacedDigit()
                    .foregroundStyle(isFocusing ? theme.accentColor : theme.primaryInk.opacity(0.76))
            )
            let textSize = resolvedText.measure(in: size)
            let pillRect = CGRect(
                x: compCenter.x - textSize.width * 0.5 - diameter * 0.038,
                y: compCenter.y - textSize.height * 0.5 - diameter * 0.014,
                width: textSize.width + diameter * 0.076,
                height: textSize.height + diameter * 0.028
            )
            let pillPath = Path(roundedRect: pillRect, cornerRadius: pillRect.height * 0.5)
            context.fill(pillPath, with: .color(isFocusing ? theme.accentColor.opacity(0.16) : theme.secondaryInk.opacity(0.22)))
            context.stroke(pillPath, with: .color(isFocusing ? theme.accentColor.opacity(0.45) : theme.bezelBorderColor.opacity(0.7)), lineWidth: 0.6)
            context.draw(resolvedText, at: compCenter, anchor: .center)
        }

        // 4. Sculpted Hour Hand
        let hourAngle = (snapshot.hourAngleDegrees(smooth: smooth) - 90.0) * .pi / 180.0
        drawTaperedHand(
            in: &context,
            center: center,
            angleRadians: hourAngle,
            length: radius * 0.47,
            stemLength: radius * 0.11,
            width: max(3.6, diameter * 0.032),
            color: theme.primaryInk
        )

        // 5. Sculpted Minute Hand
        let minuteAngle = (snapshot.minuteAngleDegrees(smooth: smooth) - 90.0) * .pi / 180.0
        drawTaperedHand(
            in: &context,
            center: center,
            angleRadians: minuteAngle,
            length: radius * 0.72,
            stemLength: radius * 0.12,
            width: max(2.8, diameter * 0.025),
            color: theme.primaryInk
        )

        // 6. Signature StandBy Second Hand with counterweight
        if showSeconds {
            let secondAngle = (snapshot.secondAngleDegrees(smooth: smooth) - 90.0) * .pi / 180.0
            drawSecondHand(
                in: &context,
                center: center,
                angleRadians: secondAngle,
                length: radius * 0.80,
                tailLength: radius * 0.17,
                width: max(1.3, diameter * 0.011),
                color: theme.accentColor
            )
        }

        // 7. Center Pinion Cap
        let outerPinRadius = max(3.2, diameter * 0.026)
        let innerPinRadius = outerPinRadius * 0.48

        let outerCapRect = CGRect(
            x: center.x - outerPinRadius,
            y: center.y - outerPinRadius,
            width: outerPinRadius * 2,
            height: outerPinRadius * 2
        )
        context.fill(
            Path(ellipseIn: outerCapRect),
            with: .color(showSeconds ? theme.accentColor : theme.primaryInk)
        )

        let innerCapRect = CGRect(
            x: center.x - innerPinRadius,
            y: center.y - innerPinRadius,
            width: innerPinRadius * 2,
            height: innerPinRadius * 2
        )
        context.fill(Path(ellipseIn: innerCapRect), with: .color(theme.backgroundColor))
    }

    private func drawTaperedHand(
        in context: inout GraphicsContext,
        center: CGPoint,
        angleRadians: Double,
        length: CGFloat,
        stemLength: CGFloat,
        width: CGFloat,
        color: Color
    ) {
        let cosA = CGFloat(cos(angleRadians))
        let sinA = CGFloat(sin(angleRadians))

        let stemEnd = CGPoint(x: center.x + cosA * stemLength, y: center.y + sinA * stemLength)
        let tip = CGPoint(x: center.x + cosA * length, y: center.y + sinA * length)

        var neckPath = Path()
        neckPath.move(to: center)
        neckPath.addLine(to: stemEnd)
        context.stroke(
            neckPath,
            with: .color(color),
            style: StrokeStyle(lineWidth: width * 0.55, lineCap: .round)
        )

        var bladeContext = context
        bladeContext.addFilter(.shadow(color: .black.opacity(0.45), radius: 2.5, x: 0, y: 1.5))

        var bladePath = Path()
        bladePath.move(to: stemEnd)
        bladePath.addLine(to: tip)
        bladeContext.stroke(
            bladePath,
            with: .color(color),
            style: StrokeStyle(lineWidth: width, lineCap: .round)
        )
    }

    private func drawSecondHand(
        in context: inout GraphicsContext,
        center: CGPoint,
        angleRadians: Double,
        length: CGFloat,
        tailLength: CGFloat,
        width: CGFloat,
        color: Color
    ) {
        let cosA = CGFloat(cos(angleRadians))
        let sinA = CGFloat(sin(angleRadians))

        let tail = CGPoint(x: center.x - cosA * tailLength, y: center.y - sinA * tailLength)
        let tip = CGPoint(x: center.x + cosA * length, y: center.y + sinA * length)

        var handContext = context
        handContext.addFilter(.shadow(color: .black.opacity(0.35), radius: 1.5, x: 0, y: 1))

        var path = Path()
        path.move(to: tail)
        path.addLine(to: tip)
        handContext.stroke(
            path,
            with: .color(color),
            style: StrokeStyle(lineWidth: width, lineCap: .round)
        )
    }
}

import AppKit
import SwiftUI

/// Borderless fullscreen window that accepts key events (so pressing Esc immediately exits StandBy).
@MainActor
public final class FullscreenStandByWindow: NSWindow {
    public var onEscapePressed: (() -> Void)?
    public var onOptionMiddleClick: (() -> Void)?

    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { true }

    public override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            onEscapePressed?()
            return
        }
        super.keyDown(with: event)
    }

    public override func otherMouseDown(with event: NSEvent) {
        if event.buttonNumber == OptionMiddleClickTrigger.middleButtonNumber,
           let onOptionMiddleClick {
            let masked = event.modifierFlags.intersection([.command, .control, .shift, .option])
            let cgFlags = CGEventSource.flagsState(.combinedSessionState)
            let optionDown = masked.contains(.option) || cgFlags.contains(.maskAlternate)
            let otherModsDown = masked.contains(.command)
                || masked.contains(.control)
                || masked.contains(.shift)
                || cgFlags.contains(.maskCommand)
                || cgFlags.contains(.maskControl)
                || cgFlags.contains(.maskShift)
            if optionDown && !otherModsDown {
                onOptionMiddleClick()
                return
            }
        }
        super.otherMouseDown(with: event)
    }
}

/// Fullscreen iPhone StandBy Mode with a single seamless edge-to-edge OLED backdrop,
/// optional OLED burn-in prevention pixel shift, and optional horizontal Dual-Widget layout.
public struct FullscreenStandByView: View {
    public let settings: ClockSettings
    public let focusTimer: FocusTimerEngine
    public let metrics: TypingMetricsEngine
    public let audioMonitor: SystemAudioMonitorService
    public let onToggleStyle: () -> Void
    public let onCycleWidgetMode: () -> Void
    public let onExit: () -> Void

    @State private var isHovering = false

    public init(
        settings: ClockSettings,
        focusTimer: FocusTimerEngine,
        metrics: TypingMetricsEngine,
        audioMonitor: SystemAudioMonitorService,
        onToggleStyle: @escaping () -> Void,
        onCycleWidgetMode: @escaping () -> Void,
        onExit: @escaping () -> Void
    ) {
        self.settings = settings
        self.focusTimer = focusTimer
        self.metrics = metrics
        self.audioMonitor = audioMonitor
        self.onToggleStyle = onToggleStyle
        self.onCycleWidgetMode = onCycleWidgetMode
        self.onExit = onExit
    }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 30.0)) { context in
            let theme = settings.effectiveTheme(at: context.date)
            let shiftOffset = burnInShiftOffset(at: context.date)

            GeometryReader { proxy in
                let shortest = min(proxy.size.width, proxy.size.height)
                let isDual = settings.standByWidgetMode != .clockOnly

                ZStack {
                    // Single edge-to-edge OLED background + seamless radial glow across the entire display
                    theme.backgroundColor
                        .ignoresSafeArea()

                    RadialGradient(
                        colors: [theme.ambientGlowColor.opacity(1.15), .clear],
                        center: .center,
                        startRadius: 24,
                        endRadius: shortest * 0.65
                    )
                    .ignoresSafeArea()

                    AudioAmbientAuraLayer(
                        settings: settings,
                        audioMonitor: audioMonitor,
                        isFullscreen: true
                    )
                    .ignoresSafeArea()

                    Group {
                        if isDual {
                            HStack(spacing: min(44, proxy.size.width * 0.035)) {
                                primaryClockElement(
                                    maxWidth: min(proxy.size.width * 0.46, 660),
                                    maxHeight: min(proxy.size.height * 0.56, 460),
                                    dialSize: min(shortest * 0.56, 460),
                                    theme: theme
                                )

                                companionWidgetCard(
                                    width: min(proxy.size.width * 0.36, 460),
                                    height: min(proxy.size.height * 0.52, 420),
                                    theme: theme,
                                    date: context.date
                                )
                            }
                            .padding(.horizontal, 40)
                        } else {
                            primaryClockElement(
                                maxWidth: min(proxy.size.width * 0.88, 1280),
                                maxHeight: min(proxy.size.height * 0.68, 560),
                                dialSize: min(shortest * 0.78, 680),
                                theme: theme
                            )
                        }
                    }
                    .offset(shiftOffset)
                    .animation(.easeInOut(duration: 2.0), value: shiftOffset)
                    .onTapGesture(count: 2) {
                        onToggleStyle()
                    }

                    // High-contrast frosted dark hover controls in top-right
                    VStack {
                        HStack {
                            Spacer()
                            HStack(spacing: 10) {
                                Button(action: onCycleWidgetMode) {
                                    Label(
                                        settings.standByWidgetMode.displayName,
                                        systemImage: "rectangle.split.2x1"
                                    )
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.92))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(Color.white.opacity(0.14))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
                                            )
                                    )
                                }
                                .buttonStyle(.plain)

                                Button(action: onToggleStyle) {
                                    Label(
                                        settings.style.toggled.displayName,
                                        systemImage: settings.style.toggled.symbolName
                                    )
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.92))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(Color.white.opacity(0.14))
                                            .overlay(
                                                Capsule(style: .continuous)
                                                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
                                            )
                                    )
                                }
                                .buttonStyle(.plain)

                                Button(action: onExit) {
                                    Label(L10n.t("action.exitFullscreen"), systemImage: "xmark.circle.fill")
                                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                        .foregroundStyle(Color.black)
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(theme.accentColor)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(22)
                            .opacity(isHovering ? 1.0 : 0.0)
                            .animation(.easeInOut(duration: 0.20), value: isHovering)
                        }
                        Spacer()
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .onHover { hovering in
                    isHovering = hovering
                }
            }
        }
        .id(settings.appLanguage)
    }

    @ViewBuilder
    private func primaryClockElement(
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        dialSize: CGFloat,
        theme: ClockTheme
    ) -> some View {
        switch settings.style {
        case .digital:
            DigitalClockView(
                settings: settings,
                focusTimer: focusTimer,
                showBackground: false
            )
            .frame(width: maxWidth, height: maxHeight)
        case .analog:
            AnalogClockView(settings: settings, focusTimer: focusTimer, showBackground: true)
                .frame(width: dialSize, height: dialSize)
                .clipShape(Circle())
                .overlay(
                    AudioRimRefractionLayer(
                        settings: settings,
                        audioMonitor: audioMonitor,
                        isCircular: true,
                        cornerRadius: dialSize * 0.5
                    )
                )
        case .flip:
            FlipClockView(
                settings: settings,
                focusTimer: focusTimer,
                showBackground: false
            )
            .frame(width: maxWidth, height: min(maxHeight, maxWidth * 0.50))
        }
    }

    @ViewBuilder
    private func companionWidgetCard(
        width: CGFloat,
        height: CGFloat,
        theme: ClockTheme,
        date: Date
    ) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(Color.white.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .strokeBorder(theme.bezelBorderColor, lineWidth: 1.2)
                )

            switch settings.standByWidgetMode {
            case .typingAndFocus:
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 8) {
                        Image(systemName: "keyboard.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(theme.accentColor)
                        Text(L10n.t("standBy.todayTyping"))
                            .font(settings.clockFontStyle.badgeFont(size: 12.5))
                            .tracking(settings.clockFontStyle.metadataTracking)
                            .foregroundStyle(theme.secondaryInk)
                    }

                    VStack(alignment: .leading, spacing: 18) {
                        standByStatRow(
                            label: L10n.t("standBy.todayKeys"),
                            value: "\(metrics.todayKeystrokes)",
                            theme: theme,
                            accent: true
                        )
                        standByStatRow(
                            label: L10n.t("standBy.todayPeak"),
                            value: "\(metrics.peakKPM) KPM",
                            theme: theme,
                            accent: false
                        )
                        standByStatRow(
                            label: L10n.t("standBy.todayFocus"),
                            value: L10n.tf("standBy.focusValue", metrics.todayFocusSessions, metrics.todayFocusMinutes),
                            theme: theme,
                            accent: false
                        )
                    }

                    Spacer(minLength: 0)
                }
                .padding(30)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            case .secondaryClock:
                TimelineView(.periodic(from: .now, by: 1.0)) { tick in
                    let secPreset = settings.secondaryTimezonePreset
                    let snap = TimeSnapshot(date: tick.date, calendar: secPreset.calendar)
                    VStack(spacing: 12) {
                        Text(secPreset.displayName)
                            .font(settings.clockFontStyle.metadataFont(size: 16))
                            .tracking(settings.clockFontStyle.metadataTracking)
                            .foregroundStyle(theme.accentColor)
                            .lineLimit(1)

                        Text("\(snap.hourString(uses24HourFormat: settings.uses24HourFormat)):\(snap.minuteString)")
                            .font(settings.clockFontStyle.digitFont(size: min(96, width * 0.24)))
                            .tracking(settings.clockFontStyle.digitTracking)
                            .monospacedDigit()
                            .foregroundStyle(theme.primaryInk)
                            .lineLimit(1)

                        if let meta = snap.metadataLine(showDate: true, showWeekday: true, compact: false, language: settings.appLanguage) {
                            Text(meta)
                                .font(settings.clockFontStyle.metadataFont(size: 15))
                                .tracking(settings.clockFontStyle.metadataTracking)
                                .foregroundStyle(theme.primaryInk.opacity(0.62))
                        }
                    }
                    .padding(24)
                }

            case .clockOnly:
                EmptyView()
            }
        }
        .frame(width: width, height: height)
    }

    private func standByStatRow(label: String, value: String, theme: ClockTheme, accent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(settings.clockFontStyle.metadataFont(size: 12))
                .foregroundStyle(theme.secondaryInk)
            Text(value)
                .font(settings.clockFontStyle.hudMetricFont(size: 32))
                .monospacedDigit()
                .foregroundStyle(accent ? theme.accentColor : theme.primaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    /// Bounded ±12pt subtle pixel shift cycling slowly every 90 seconds to protect OLED panels.
    private func burnInShiftOffset(at date: Date) -> CGSize {
        guard settings.enableStandByBurnInShift else { return .zero }
        let bucket = Int(date.timeIntervalSince1970 / 90.0)
        let angle = Double(bucket % 16) * (.pi / 8.0)
        return CGSize(
            width: round(cos(angle) * 11.0),
            height: round(sin(angle) * 9.0)
        )
    }
}

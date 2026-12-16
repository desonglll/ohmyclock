import AppKit
import SwiftUI

/// Compact borderless floating panel for the Quick Focus Picker that accepts Escape to dismiss cleanly.
@MainActor
public final class QuickFocusPanel: NSPanel {
    public var onDismissRequested: (() -> Void)?

    public init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = false
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { false }

    public override func cancelOperation(_ sender: Any?) {
        onDismissRequested?()
    }

    public override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            onDismissRequested?()
            return
        }
        super.keyDown(with: event)
    }
}

/// Ergonomic, one-click StandBy-styled Focus Timer launcher anchored next to the clock (`⌃⌥⌘F`).
public struct QuickFocusPickerView: View {
    public let settings: ClockSettings
    public let focusTimer: FocusTimerEngine
    public let metrics: TypingMetricsEngine
    public let onStart: (Int) -> Void
    public let onTogglePause: () -> Void
    public let onExtend5: () -> Void
    public let onStop: () -> Void
    public let onClose: () -> Void

    @State private var customMinutes: Double = 30

    private let presets: [(minutes: Int, titleKey: String, isBreak: Bool)] = [
        (5, "focus.preset.break5", true),
        (15, "focus.preset.sprint15", false),
        (25, "focus.preset.pomodoro25", false),
        (45, "focus.preset.deep45", false),
        (50, "focus.preset.deep50", false),
        (90, "focus.preset.ultra90", false)
    ]

    public init(
        settings: ClockSettings,
        focusTimer: FocusTimerEngine,
        metrics: TypingMetricsEngine,
        onStart: @escaping (Int) -> Void,
        onTogglePause: @escaping () -> Void,
        onExtend5: @escaping () -> Void,
        onStop: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.settings = settings
        self.focusTimer = focusTimer
        self.metrics = metrics
        self.onStart = onStart
        self.onTogglePause = onTogglePause
        self.onExtend5 = onExtend5
        self.onStop = onStop
        self.onClose = onClose
    }

    public var body: some View {
        let theme = settings.effectiveTheme()

        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(spacing: 7) {
                Image(systemName: "timer")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.accentColor)
                Text(L10n.t("focus.pickerHeader"))
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryInk)
                Spacer()
                Text("⌃⌥⌘F")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.secondaryInk)
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.secondaryInk)
                }
                .buttonStyle(.plain)
            }

            // Active countdown control strip
            if focusTimer.isActive {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            focusTimer.phase == .paused
                                ? L10n.tf("focus.pausedBadge", focusTimer.totalMinutes)
                                : L10n.tf("focus.runningBadge", focusTimer.totalMinutes)
                        )
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.accentColor)

                        Text(focusTimer.formattedRemaining)
                            .font(.system(size: 22, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(theme.primaryInk)
                    }

                    Spacer()

                    actionPill(
                        title: focusTimer.phase == .paused ? L10n.t("focus.resume") : L10n.t("focus.pause"),
                        fill: theme.accentColor,
                        ink: .black,
                        action: onTogglePause
                    )

                    actionPill(
                        title: L10n.t("focus.extend5"),
                        fill: Color.white.opacity(0.12),
                        ink: theme.primaryInk,
                        action: onExtend5
                    )

                    actionPill(
                        title: L10n.t("focus.stop"),
                        fill: Color.red.opacity(0.24),
                        ink: Color(red: 1.0, green: 0.55, blue: 0.52),
                        action: onStop
                    )
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(theme.accentColor.opacity(0.35), lineWidth: 0.9)
                        )
                )
            }

            // 6 one-click duration presets in a crisp 3x2 grid
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 7),
                    GridItem(.flexible(), spacing: 7),
                    GridItem(.flexible(), spacing: 7)
                ],
                spacing: 7
            ) {
                ForEach(presets, id: \.minutes) { preset in
                    Button {
                        onStart(preset.minutes)
                        onClose()
                    } label: {
                        Text(L10n.t(preset.titleKey))
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(preset.isBreak ? theme.accentColor : theme.primaryInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(
                                        preset.isBreak
                                            ? theme.accentColor.opacity(0.14)
                                            : Color.white.opacity(0.09)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(
                                                preset.isBreak
                                                    ? theme.accentColor.opacity(0.38)
                                                    : Color.white.opacity(0.14),
                                                lineWidth: 0.8
                                            )
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Custom minutes slider + Start button
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Text(L10n.t("focus.customLabel"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.secondaryInk)

                    Spacer()

                    Button {
                        customMinutes = max(1, customMinutes - 5)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(theme.secondaryInk)
                    }
                    .buttonStyle(.plain)

                    Text(L10n.tf("focus.customMinutes", Int(customMinutes)))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(theme.primaryInk)
                        .frame(minWidth: 52, alignment: .center)

                    Button {
                        customMinutes = min(180, customMinutes + 5)
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(theme.secondaryInk)
                    }
                    .buttonStyle(.plain)

                    actionPill(
                        title: L10n.t("focus.start"),
                        fill: theme.accentColor,
                        ink: .black
                    ) {
                        onStart(Int(customMinutes))
                        onClose()
                    }
                }

                Slider(value: $customMinutes, in: 1...180, step: 1)
                    .controlSize(.mini)
                    .tint(theme.accentColor)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.05))
            )

            // Footer: today's completed focus count
            HStack(spacing: 6) {
                Image(systemName: "flame.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(metrics.todayFocusSessions > 0 ? theme.accentColor : theme.secondaryInk)
                Text(
                    metrics.todayFocusSessions > 0
                        ? L10n.tf("focus.todaySummary", metrics.todayFocusSessions, metrics.todayFocusMinutes)
                        : L10n.t("focus.todayEmpty")
                )
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(theme.secondaryInk)
                Spacer()
            }
        }
        .padding(14)
        .frame(width: 286)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(theme.backgroundColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(theme.bezelBorderColor, lineWidth: 1.0)
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .id(settings.appLanguage)
    }

    private func actionPill(
        title: String,
        fill: Color,
        ink: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(ink)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule(style: .continuous).fill(fill))
        }
        .buttonStyle(.plain)
    }
}

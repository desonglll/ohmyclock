import AppKit
import SwiftUI

/// Independent, draggable, non-activating floating panel for KeyCastr, Typing Metrics (KPM / WPM), and subtle Easter Eggs.
/// Completely decoupled from the clock window, with 100% transparent corners outside the capsule shapes.
@MainActor
public final class KeystrokeHUDPanel: DraggableFloatingPanel {}

/// Standalone floating HUD view displaying KeyCastr keystrokes, live KPM / WPM, and restrained obsidian Easter Egg toasts.
/// Uses pure capsule geometry with zero clipped internal shadows so outer corners stay 100% transparent.
public struct KeystrokeHUDView: View {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let easterEggs: EasterEggEngine
    public let actions: ClockWindowActions
    public let horizontalAlignment: HorizontalAlignment
    public let showKeystrokeOnTop: Bool

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService,
        easterEggs: EasterEggEngine,
        actions: ClockWindowActions,
        horizontalAlignment: HorizontalAlignment,
        showKeystrokeOnTop: Bool
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.easterEggs = easterEggs
        self.actions = actions
        self.horizontalAlignment = horizontalAlignment
        self.showKeystrokeOnTop = showKeystrokeOnTop
    }

    public var body: some View {
        let displayState = keyMonitor.displayState
        let showKeyPill = settings.enableKeyCastr && displayState.isVisible && !displayState.text.isEmpty
        let showMetricsPill = settings.showTypingMetrics
        let activeEgg = (settings.enableEasterEggs && easterEggs.isVisible) ? easterEggs.activeEgg : nil

        let frameAlignment: Alignment = switch (horizontalAlignment, showKeystrokeOnTop) {
        case (.leading, true): .bottomLeading
        case (.center, true): .bottom
        case (.trailing, true): .bottomTrailing
        case (.leading, false): .topLeading
        case (.center, false): .top
        case (.trailing, false): .topTrailing
        default: showKeystrokeOnTop ? .bottom : .top
        }

        VStack(alignment: horizontalAlignment, spacing: 8) {
            if showKeystrokeOnTop {
                if let activeEgg {
                    easterEggCapsule(activeEgg)
                }
                if showKeyPill {
                    keystrokeCapsule(displayState: displayState)
                }
                if showMetricsPill {
                    typingMetricsCapsule
                }
            } else {
                if showMetricsPill {
                    typingMetricsCapsule
                }
                if showKeyPill {
                    keystrokeCapsule(displayState: displayState)
                }
                if let activeEgg {
                    easterEggCapsule(activeEgg)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: frameAlignment)
        .background(Color.clear)
        .opacity(settings.windowOpacity)
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: activeEgg?.id)
        .animation(.easeOut(duration: showKeyPill ? 0.10 : 0.22), value: showKeyPill)
        .contextMenu {
            hudContextMenu
        }
        .id(settings.appLanguage)
    }

    private func easterEggCapsule(_ egg: EasterEggEvent) -> some View {
        let theme = settings.effectiveTheme()
        return HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(theme.accentColor.opacity(0.18))
                    .frame(width: 26, height: 26)
                Image(systemName: egg.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.accentColor)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                Text(egg.title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryInk)
                    .lineLimit(1)

                Text(egg.subtitle)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.primaryInk.opacity(0.58))
                    .lineLimit(1)
            }
        }
        .padding(.leading, 9)
        .padding(.trailing, 14)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(theme.backgroundColor)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            theme.accentColor.opacity(0.68),
                            theme.bezelBorderColor,
                            theme.accentColor.opacity(0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.1
                )
        )
        .clipShape(Capsule(style: .continuous))
        .transition(.opacity.combined(with: .scale(scale: 0.94)))
    }

    private func keystrokeCapsule(displayState: KeystrokeDisplayState) -> some View {
        let theme = settings.effectiveTheme()
        return HStack(spacing: 5) {
            Text(displayState.text)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primaryInk)
                .lineLimit(1)

            if displayState.repeatCount > 1 {
                Text("×\(displayState.repeatCount)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(theme.accentColor)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 7)
        .background(
            Capsule(style: .continuous)
                .fill(theme.backgroundColor)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(
                    displayState.isShortcut
                        ? theme.accentColor.opacity(0.55)
                        : theme.bezelBorderColor,
                    lineWidth: 1.0
                )
        )
        .clipShape(Capsule(style: .continuous))
        .transition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    private var typingMetricsCapsule: some View {
        let theme = settings.effectiveTheme()
        let metrics = keyMonitor.metrics
        let isActive = metrics.isActivelyTyping && metrics.currentKPM > 0

        return HStack(spacing: 7) {
            Circle()
                .fill(isActive ? theme.accentColor : theme.secondaryInk.opacity(0.6))
                .frame(width: 6, height: 6)

            HStack(spacing: 5) {
                Text("\(metrics.currentKPM)")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? theme.primaryInk : theme.primaryInk.opacity(0.75))
                    .contentTransition(.numericText())

                Text("KPM")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.secondaryInk)

                Text("·")
                    .foregroundStyle(theme.secondaryInk.opacity(0.7))

                Text("\(metrics.currentWPM)")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? theme.primaryInk : theme.primaryInk.opacity(0.75))
                    .contentTransition(.numericText())

                Text("WPM")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.secondaryInk)
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(theme.backgroundColor)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(theme.bezelBorderColor, lineWidth: 1.0)
        )
        .clipShape(Capsule(style: .continuous))
        .contentShape(Capsule(style: .continuous))
        .animation(.easeInOut(duration: 0.2), value: metrics.currentKPM)
    }

    @ViewBuilder
    private var hudContextMenu: some View {
        Button {
            actions.onOpenTypingInsights()
        } label: {
            Label(L10n.t("action.typingInsights"), systemImage: "chart.bar.xaxis")
        }

        Button {
            actions.onOpenSettings()
        } label: {
            Label(L10n.t("action.preferences"), systemImage: "slider.horizontal.3")
        }

        Divider()

        Toggle(isOn: Binding(
            get: { keyMonitor.isPrivacyPaused },
            set: { _ in actions.onTogglePrivacyPause() }
        )) {
            Label(L10n.t("action.privacyPauseShort"), systemImage: "hand.raised.slash")
        }

        Toggle(isOn: Binding(
            get: { settings.enableGhostMode },
            set: { _ in actions.onToggleGhostMode() }
        )) {
            Label(L10n.t("action.ghostMode"), systemImage: "eye.slash")
        }

        Toggle(isOn: Binding(
            get: { settings.hudAttachedToClock },
            set: { _ in actions.onToggleHUDAttachToClock() }
        )) {
            Label(L10n.t("hud.attachToClock"), systemImage: "rectangle.connected.to.line.below")
        }

        Menu(L10n.t("hud.alignMenu")) {
            ForEach(HUDClockAlignment.allCases) { align in
                Button {
                    actions.onSelectHUDClockAlignment(align)
                } label: {
                    if settings.hudAttachedToClock && settings.hudClockAlignment == align {
                        Label(align.displayName, systemImage: "checkmark")
                    } else {
                        Label(align.displayName, systemImage: align.symbolName)
                    }
                }
            }
        }

        Menu(L10n.t("menu.hudCorner")) {
            ForEach(ScreenCorner.allCases) { corner in
                Button {
                    actions.onDockHUDToCorner(corner)
                } label: {
                    if !settings.hudAttachedToClock && settings.hudCorner == corner {
                        Label(corner.displayName, systemImage: "checkmark")
                    } else {
                        Label(corner.displayName, systemImage: corner.symbolName)
                    }
                }
            }
        }

        Toggle(isOn: Binding(
            get: { settings.enableKeyCastr },
            set: { _ in actions.onToggleKeyCastr() }
        )) {
            Text(L10n.t("keycastr.toggle"))
        }

        if settings.enableKeyCastr {
            Menu(L10n.t("menu.keyRange")) {
                ForEach(KeyCastrMode.allCases) { mode in
                    Button {
                        actions.onSelectKeyCastrMode(mode)
                    } label: {
                        if settings.keyCastrMode == mode {
                            Label(mode.displayName, systemImage: "checkmark")
                        } else {
                            Text(mode.displayName)
                        }
                    }
                }
            }
        }

        Toggle(isOn: Binding(
            get: { settings.showTypingMetrics },
            set: { _ in actions.onToggleTypingMetrics() }
        )) {
            Text(L10n.t("typing.metricsToggle"))
        }

        Toggle(isOn: Binding(
            get: { settings.enableEasterEggs },
            set: { _ in actions.onToggleEasterEggs() }
        )) {
            Text(L10n.t("typing.easterEggsToggle"))
        }

        Button(L10n.t("action.resetTodayStats")) {
            actions.onResetTypingMetrics()
        }

        if !keyMonitor.isGlobalCaptureReady {
            Divider()
            Button(L10n.t("action.grantPermission")) {
                actions.onRequestAccessibility()
            }
        }
    }
}

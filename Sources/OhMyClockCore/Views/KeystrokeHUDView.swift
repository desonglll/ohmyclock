import AppKit
import SwiftUI

/// Independent, draggable, non-activating floating panel for KeyCastr & Typing Metrics (KPM / WPM).
/// Completely decoupled from the clock window, with 100% transparent corners outside the capsule shape.
@MainActor
public final class KeystrokeHUDPanel: NSPanel {
    public init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        // Let macOS WindowServer compute native shadow directly from the alpha channel of each capsule.
        hasShadow = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }
}

/// Standalone floating HUD view displaying KeyCastr keystrokes and/or typing speed (KPM / WPM)
/// completely separate from the clock. Uses pure capsule geometry with zero clipped rectangular shadows.
public struct KeystrokeHUDView: View {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let actions: ClockWindowActions
    public let horizontalAlignment: HorizontalAlignment
    public let showKeystrokeOnTop: Bool

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService,
        actions: ClockWindowActions,
        horizontalAlignment: HorizontalAlignment,
        showKeystrokeOnTop: Bool
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.actions = actions
        self.horizontalAlignment = horizontalAlignment
        self.showKeystrokeOnTop = showKeystrokeOnTop
    }

    public var body: some View {
        let displayState = keyMonitor.displayState
        let showKeyPill = settings.enableKeyCastr && displayState.isVisible && !displayState.text.isEmpty
        let showMetricsPill = settings.showTypingMetrics

        let frameAlignment: Alignment = horizontalAlignment == .trailing ? .trailing : .leading

        VStack(alignment: horizontalAlignment, spacing: 8) {
            if showKeystrokeOnTop {
                if settings.enableKeyCastr {
                    keystrokeCapsule(displayState: displayState, visible: showKeyPill)
                }
                if showMetricsPill {
                    typingMetricsCapsule
                }
            } else {
                if showMetricsPill {
                    typingMetricsCapsule
                }
                if settings.enableKeyCastr {
                    keystrokeCapsule(displayState: displayState, visible: showKeyPill)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: frameAlignment)
        .background(Color.clear)
        .opacity(settings.windowOpacity)
        .contextMenu {
            hudContextMenu
        }
    }

    @ViewBuilder
    private func keystrokeCapsule(displayState: KeystrokeDisplayState, visible: Bool) -> some View {
        let theme = settings.theme
        Group {
            if visible {
                HStack(spacing: 5) {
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
            } else {
                // Keep layout slot stable without painting any pixels when idle
                Color.clear
                    .frame(width: 1, height: 32)
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: visible ? 0.10 : 0.22), value: visible)
    }

    private var typingMetricsCapsule: some View {
        let theme = settings.theme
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
            actions.onOpenSettings()
        } label: {
            Label("偏好设置...", systemImage: "slider.horizontal.3")
        }

        Divider()

        Menu("悬浮窗停靠角落") {
            ForEach(ScreenCorner.allCases) { corner in
                Button {
                    actions.onDockHUDToCorner(corner)
                } label: {
                    if settings.hudCorner == corner {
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
            Text("按键显示（KeyCastr）")
        }

        if settings.enableKeyCastr {
            Menu("按键显示范围") {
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
            Text("显示打字速率（KPM / WPM）")
        }

        Button("重置今日打字统计") {
            actions.onResetTypingMetrics()
        }

        if !keyMonitor.isAccessibilityGranted {
            Divider()
            Button("授权辅助功能权限...") {
                actions.onRequestAccessibility()
            }
        }
    }
}

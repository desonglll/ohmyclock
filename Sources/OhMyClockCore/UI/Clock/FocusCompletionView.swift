import AppKit
import SwiftUI

/// Borderless non-activating panel for the Focus Session Completion Micro-Report & 1-click Short Break prompt.
@MainActor
public final class FocusCompletionPanel: NSPanel {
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
        hasShadow = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }
}

/// Sleek obsidian card displayed when a Focus session finishes, summarizing typing output and offering a 1-click 5m break.
public struct FocusCompletionView: View {
    public let settings: ClockSettings
    public let report: FocusSessionCompletionReport
    public let onStartBreak5: () -> Void
    public let onDismiss: () -> Void

    public init(
        settings: ClockSettings,
        report: FocusSessionCompletionReport,
        onStartBreak5: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.settings = settings
        self.report = report
        self.onStartBreak5 = onStartBreak5
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let theme = settings.effectiveTheme()

        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(theme.accentColor.opacity(0.18))
                        .frame(width: 32, height: 32)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(theme.accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tf("focus.report.title", report.durationMinutes))
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.primaryInk)

                    Text(
                        report.keystrokesDuringSession > 0
                            ? L10n.tf("focus.report.stats", report.keystrokesDuringSession, report.averageKPM)
                            : L10n.t("focus.report.noKeys")
                    )
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(theme.primaryInk.opacity(0.68))
                }

                Spacer(minLength: 4)
            }

            HStack(spacing: 8) {
                Button(action: onStartBreak5) {
                    Label(L10n.t("focus.report.startBreak5"), systemImage: "cup.and.saucer.fill")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6.5)
                        .background(Capsule(style: .continuous).fill(theme.accentColor))
                }
                .buttonStyle(.plain)

                Button(action: onDismiss) {
                    Text(L10n.t("focus.report.dismiss"))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.primaryInk.opacity(0.85))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6.5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.10))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 296)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(theme.backgroundColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(theme.accentColor.opacity(0.45), lineWidth: 1.1)
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .id(settings.appLanguage)
    }
}

import SwiftUI

/// Dedicated two-step destructive verification dialog for clearing the past 24 hours or all typing analytics data.
/// Requires an explicit second-layer confirmation (checkbox for 24h; typing "DELETE" for all data) and offers a 1-click JSON backup first.
public struct ClearDataConfirmationView: View {
    public let settings: ClockSettings
    public let scope: ClearTypingDataScope
    public let impact: ClearDataImpact
    public let onBackupFirst: () -> Void
    public let onConfirmClear: () -> Void
    public let onCancel: () -> Void

    @State private var hasCheckedConfirm = false
    @State private var typedConfirmText = ""

    public init(
        settings: ClockSettings,
        scope: ClearTypingDataScope,
        impact: ClearDataImpact,
        onBackupFirst: @escaping () -> Void,
        onConfirmClear: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.settings = settings
        self.scope = scope
        self.impact = impact
        self.onBackupFirst = onBackupFirst
        self.onConfirmClear = onConfirmClear
        self.onCancel = onCancel
    }

    private var isSecondStepSatisfied: Bool {
        switch scope {
        case .last24Hours:
            return hasCheckedConfirm
        case .allData:
            return typedConfirmText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "DELETE"
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.red.opacity(0.16))
                        .frame(width: 42, height: 42)
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.red)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(scope.title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text(L10n.t("clearData.windowTitle"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }

            // Explanation + Quantified Impact
            VStack(alignment: .leading, spacing: 8) {
                Text(
                    scope == .last24Hours
                        ? L10n.t("clearData.warning.last24h")
                        : L10n.t("clearData.warning.all")
                )
                .font(.system(size: 12.5))
                .foregroundStyle(.primary.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Image(systemName: "chart.bar.doc.horizontal")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                    Text(
                        L10n.tf(
                            "clearData.impactSummary",
                            impact.keystrokesCount,
                            impact.affectedDaysCount,
                            impact.focusSessionsCount
                        )
                    )
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.orange.opacity(0.10))
                )
            }

            // Safety Backup Shortcut
            Button(action: onBackupFirst) {
                Label(L10n.t("clearData.backupFirst"), systemImage: "square.and.arrow.down")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Divider()

            // Layer-2 Explicit Verification
            if scope == .last24Hours {
                Toggle(L10n.t("clearData.step2Checkbox"), isOn: $hasCheckedConfirm)
                    .font(.system(size: 12.5, weight: .medium))
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("clearData.step2TypePrompt"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.red)
                    TextField(L10n.t("clearData.step2Placeholder"), text: $typedConfirmText)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                }
            }

            Spacer(minLength: 0)

            // Action Buttons
            HStack {
                Button(L10n.t("action.cancel"), action: onCancel)
                    .keyboardShortcut(.cancelAction)

                Spacer()

                Button(role: .destructive, action: onConfirmClear) {
                    Text(
                        scope == .last24Hours
                            ? L10n.t("clearData.confirmButton.last24h")
                            : L10n.t("clearData.confirmButton.all")
                    )
                    .font(.system(size: 12.5, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(!isSecondStepSatisfied)
            }
        }
        .padding(20)
        .frame(width: 430, height: scope == .allData ? 346 : 316)
        .background(Color(nsColor: .windowBackgroundColor))
        .id(settings.appLanguage)
    }
}

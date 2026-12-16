import AppKit
import SwiftUI

/// Modern, low-friction macOS Accessibility onboarding sheet:
/// explains value + privacy first, shows a miniature visual System Settings toggle,
/// auto-detects authorization in real time, and offers a zero-nag clock-only opt-out.
public struct PermissionOnboardingView: View {
    public let keyMonitor: KeyMonitorService
    public let onRequestPermission: () -> Void
    public let onOpenInputMonitoring: () -> Void
    public let onSkipClockOnly: () -> Void
    public let onFinish: () -> Void

    @State private var hasClickedOpenSettings = false
    @State private var showTroubleshootingHint = false
    @State private var demoToggleOn = true
    @State private var hintTask: Task<Void, Never>?

    public init(
        keyMonitor: KeyMonitorService,
        onRequestPermission: @escaping () -> Void,
        onOpenInputMonitoring: @escaping () -> Void,
        onSkipClockOnly: @escaping () -> Void,
        onFinish: @escaping () -> Void
    ) {
        self.keyMonitor = keyMonitor
        self.onRequestPermission = onRequestPermission
        self.onOpenInputMonitoring = onOpenInputMonitoring
        self.onSkipClockOnly = onSkipClockOnly
        self.onFinish = onFinish
    }

    private var isGranted: Bool {
        keyMonitor.isGlobalCaptureReady
    }

    public var body: some View {
        VStack(spacing: 20) {
            headerSection
            visualGuideCard
            privacyBadge
            Spacer(minLength: 0)
            actionFooter
        }
        .padding(.horizontal, 26)
        .padding(.top, 28)
        .padding(.bottom, 22)
        .frame(width: 410, height: 446)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            keyMonitor.refreshPermissionStatus()
            keyMonitor.setHighFrequencyPermissionPolling(true)
            startToggleAnimation()
        }
        .onDisappear {
            keyMonitor.setHighFrequencyPermissionPolling(false)
            hintTask?.cancel()
            hintTask = nil
        }
        .onChange(of: isGranted) { _, granted in
            if granted {
                hintTask?.cancel()
                showTroubleshootingHint = false
                NSApp.activate(ignoringOtherApps: true)
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.84), value: isGranted)
        .animation(.easeInOut(duration: 0.25), value: hasClickedOpenSettings)
        .animation(.easeInOut(duration: 0.25), value: showTroubleshootingHint)
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 12) {
            ZStack {
                if isGranted {
                    Image(systemName: "checkmark.circle.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 54, height: 54)
                        .foregroundStyle(Color.green)
                        .shadow(color: Color.green.opacity(0.28), radius: 12, x: 0, y: 4)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                } else {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 60, height: 60)
                        .shadow(color: .black.opacity(0.22), radius: 8, x: 0, y: 4)
                        .transition(.opacity)
                }
            }
            .frame(height: 60)

            VStack(spacing: 6) {
                Text(headlineTitle)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)

                Text(headlineSubtitle)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var headlineTitle: String {
        if isGranted {
            return "授权成功，已就绪"
        } else if hasClickedOpenSettings {
            return "请在系统设置中打开开关"
        } else {
            return "开启按键提示与打字统计"
        }
    }

    private var headlineSubtitle: String {
        if isGranted {
            return "全局监听已自动连接，无需重启应用。现在就可以随手按个快捷键试试看。"
        } else if hasClickedOpenSettings {
            return "在「隐私与安全性 → 辅助功能」列表中找到 ohmyclock 并打开开关，打开后将自动检测生效。"
        } else {
            return "只需 10 秒打开一个系统开关，即可启用独立 KeyCastr 按键悬浮提示与打字 KPM 统计。"
        }
    }

    // MARK: - Visual Mini-Guide / Live Test Card

    private var visualGuideCard: some View {
        Group {
            if isGranted {
                liveTestCard
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                systemSettingsPreviewCard
                    .transition(.opacity)
            }
        }
    }

    /// Miniature visual preview of the exact macOS Accessibility row so users know what to toggle at a glance.
    private var systemSettingsPreviewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "hand.raised.circle.fill")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.blue)
                Text("系统设置 › 隐私与安全性 › 辅助功能")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)

                Text("ohmyclock")
                    .font(.system(size: 13.5, weight: .semibold))

                Spacer()

                // Animated realistic macOS switch showing the single gesture needed
                ZStack(alignment: demoToggleOn ? .trailing : .leading) {
                    Capsule(style: .continuous)
                        .fill(demoToggleOn ? Color.accentColor : Color.secondary.opacity(0.32))
                        .frame(width: 38, height: 22)

                    Circle()
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.22), radius: 2, x: 0, y: 1)
                        .frame(width: 18, height: 18)
                        .padding(2)
                }
                .animation(.spring(response: 0.35, dampingFraction: 0.78), value: demoToggleOn)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                hasClickedOpenSettings ? Color.accentColor.opacity(0.45) : Color.primary.opacity(0.08),
                                lineWidth: 1
                            )
                    )
            )
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    /// Instant tactile verification area once permission flips ON.
    private var liveTestCard: some View {
        let liveKey = keyMonitor.displayState.isVisible && !keyMonitor.displayState.text.isEmpty
            ? keyMonitor.displayState.text
            : nil

        return VStack(spacing: 10) {
            Text(liveKey ?? "试试按下快捷键，例如 ⌘C")
                .font(.system(size: liveKey != nil ? 20 : 13, weight: .bold, design: .rounded))
                .foregroundStyle(liveKey != nil ? Color.primary : Color.secondary)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    liveKey != nil ? Color.green.opacity(0.55) : Color.primary.opacity(0.10),
                                    lineWidth: 1.1
                                )
                        )
                )
                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: liveKey)

            Text("今日已统计 \(keyMonitor.metrics.todayKeystrokes) 次击键 · 实时 \(keyMonitor.metrics.currentKPM) KPM")
                .font(.system(size: 11.5, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 14)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.green.opacity(0.07))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Color.green.opacity(0.22), lineWidth: 1)
                )
        )
    }

    // MARK: - Privacy Assurance

    private var privacyBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 11))
                .foregroundStyle(Color.green.opacity(0.85))
            Text("100% 本地统计 · 密码框自动暂停 · 绝不记录明文内容")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Actions Footer

    private var actionFooter: some View {
        VStack(spacing: 10) {
            if isGranted {
                Button {
                    onFinish()
                } label: {
                    Text("开始专注")
                        .font(.system(size: 13.5, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else {
                Button {
                    triggerOpenSystemSettings()
                } label: {
                    HStack(spacing: 6) {
                        if hasClickedOpenSettings {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(hasClickedOpenSettings ? "自动检测中（点此再次打开设置）" : "前往系统设置开启")
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                if showTroubleshootingHint {
                    VStack(spacing: 4) {
                        Text(
                            "当前状态：辅助功能 \(keyMonitor.isAccessibilityGranted ? "已识别" : "未识别") · 输入监控 \(keyMonitor.isInputMonitoringGranted ? "已识别" : "未识别")"
                        )
                        .foregroundStyle(.secondary)
                        HStack(spacing: 4) {
                            Text("若已勾选仍显示未识别，请在列表中点「-」移除旧项后点「+」重新添加，或")
                                .foregroundStyle(.secondary.opacity(0.9))
                            Button("打开输入监控") {
                                onOpenInputMonitoring()
                            }
                            .buttonStyle(.link)
                        }
                    }
                    .font(.system(size: 10.5))
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
                } else {
                    Button("仅使用专注时钟，暂不开启") {
                        onSkipClockOnly()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                }
            }
        }
    }

    // MARK: - Helpers

    private func triggerOpenSystemSettings() {
        hasClickedOpenSettings = true
        onRequestPermission()

        hintTask?.cancel()
        hintTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 7_500_000_000)
            guard !Task.isCancelled, !isGranted else { return }
            showTroubleshootingHint = true
        }
    }

    private func startToggleAnimation() {
        Task { @MainActor in
            while !isGranted {
                try? await Task.sleep(nanoseconds: 1_400_000_000)
                guard !isGranted else { break }
                demoToggleOn.toggle()
            }
            demoToggleOn = true
        }
    }
}

import SwiftUI

/// Dedicated native macOS Settings panel for sizing, info toggles, direct corner selection, KeyCastr, and typing metrics.
public struct ClockSettingsView: View {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let actions: ClockWindowActions

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService,
        actions: ClockWindowActions
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.actions = actions
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                styleSection
                sizeSection
                displayInfoSection
                keyCastrAndTypingSection
                dataStorageSection
                cornerSection
                appearanceSection
            }
            .padding(18)
        }
        .frame(width: 374, height: 650)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            keyMonitor.refreshPermissionStatus()
        }
    }

    // MARK: - Sections

    private var styleSection: some View {
        sectionCard(title: "时钟形态") {
            Picker("时钟形态", selection: Binding(
                get: { settings.style },
                set: { actions.onSelectStyle($0) }
            )) {
                ForEach(ClockStyle.allCases) { style in
                    Label(style.displayName, systemImage: style.symbolName).tag(style)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private var sizeSection: some View {
        let currentSize = settings.currentWindowSize
        return sectionCard(title: "窗口尺寸") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("缩放比例：\(settings.scalePercentageText)")
                        .font(.system(size: 12.5, weight: .medium))
                    Spacer()
                    Text("\(Int(currentSize.width)) × \(Int(currentSize.height)) pt")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Slider(
                    value: Binding(
                        get: { settings.clockScale },
                        set: { actions.onSelectScale($0) }
                    ),
                    in: ClockSize.minScale...ClockSize.maxScale,
                    step: 0.05
                )

                HStack(spacing: 6) {
                    ForEach([
                        ("小 80%", 0.80),
                        ("标准 100%", 1.00),
                        ("大 125%", 1.25),
                        ("超大 155%", 1.55)
                    ], id: \.1) { title, value in
                        let isSelected = abs(settings.clockScale - value) < 0.025
                        Button(title) {
                            actions.onSelectScale(value)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(isSelected ? settings.theme.accentColor : nil)
                    }
                }
            }
        }
    }

    private var displayInfoSection: some View {
        sectionCard(title: "显示信息") {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("时间精度")
                        .font(.system(size: 12.5))
                    Spacer()
                    Picker("时间精度", selection: Binding(
                        get: { settings.showSeconds },
                        set: { newValue in
                            if newValue != settings.showSeconds {
                                actions.onToggleSeconds()
                            }
                        }
                    )) {
                        Text("精确到分").tag(false)
                        Text("精确到秒").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 170)
                }

                Divider()

                Toggle("显示日期（如 12月15日）", isOn: Binding(
                    get: { settings.showDate },
                    set: { _ in actions.onToggleDate() }
                ))

                Toggle("显示周几（如 周二）", isOn: Binding(
                    get: { settings.showWeekday },
                    set: { _ in actions.onToggleWeekday() }
                ))

                if settings.style == .digital {
                    Toggle("24 小时制", isOn: Binding(
                        get: { settings.uses24HourFormat },
                        set: { _ in actions.onToggle24Hour() }
                    ))
                } else if settings.showSeconds {
                    Toggle("平滑扫秒", isOn: Binding(
                        get: { settings.smoothSecondHand },
                        set: { _ in actions.onToggleSmoothSecondHand() }
                    ))
                }
            }
            .font(.system(size: 12.5))
        }
    }

    private var keyCastrAndTypingSection: some View {
        let metrics = keyMonitor.metrics
        return sectionCard(title: "按键与打字独立悬浮窗（与时钟分离）") {
            VStack(alignment: .leading, spacing: 10) {
                // Clean single-row entry into the guided onboarding card
                if !keyMonitor.isGlobalCaptureReady {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.shield")
                            .foregroundStyle(.orange)
                        Text("尚未开启全局按键监听权限")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Button("开启引导") {
                            actions.onRequestAccessibility()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.orange.opacity(0.10))
                    )
                } else {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text("独立悬浮窗全局监听已就绪 · 密码输入自动隐私屏蔽")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle("按键显示（KeyCastr，无按键自动隐形）", isOn: Binding(
                    get: { settings.enableKeyCastr },
                    set: { _ in actions.onToggleKeyCastr() }
                ))

                if settings.enableKeyCastr {
                    HStack {
                        Text("按键范围")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker("按键范围", selection: Binding(
                            get: { settings.keyCastrMode },
                            set: { actions.onSelectKeyCastrMode($0) }
                        )) {
                            ForEach(KeyCastrMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 170)
                    }
                }

                Divider()

                Toggle("打字速率悬浮条（KPM / WPM，可自由拖拽）", isOn: Binding(
                    get: { settings.showTypingMetrics },
                    set: { _ in actions.onToggleTypingMetrics() }
                ))

                if settings.showTypingMetrics {
                    HStack(spacing: 0) {
                        metricBadge(title: "实时 KPM", value: "\(metrics.currentKPM)")
                        metricBadge(title: "WPM", value: "\(metrics.currentWPM)")
                        metricBadge(title: "今日峰值", value: "\(metrics.peakKPM)")
                        metricBadge(title: "今日击键", value: "\(metrics.todayKeystrokes)")
                    }
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.05))
                    )

                    HStack {
                        if let topApp = metrics.todayTopApp {
                            Text("今日最常输入：\(topApp)")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button("重置今日统计") {
                            actions.onResetTypingMetrics()
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 11))
                    }
                }

                Divider()

                HStack {
                    Toggle("速度与时刻彩蛋（09:41 / 10:24 / 手速突破）", isOn: Binding(
                        get: { settings.enableEasterEggs },
                        set: { _ in actions.onToggleEasterEggs() }
                    ))
                    Spacer()
                    if settings.enableEasterEggs {
                        Button("预览") {
                            actions.onPreviewEasterEgg()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }

                if settings.enableKeyCastr || settings.showTypingMetrics {
                    Divider()

                    HStack(spacing: 6) {
                        Text("悬浮窗角落")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        ForEach(ScreenCorner.allCases) { corner in
                            let isSelected = settings.hudCorner == corner
                            Button(corner.displayName.replacingOccurrences(of: "角", with: "")) {
                                actions.onDockHUDToCorner(corner)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                            .tint(isSelected ? settings.theme.accentColor : nil)
                        }
                    }
                }
            }
            .font(.system(size: 12.5))
        }
    }

    private func metricBadge(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var dataStorageSection: some View {
        let metrics = keyMonitor.metrics
        return sectionCard(title: "本地数据与导入 / 导出") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 0) {
                    metricBadge(title: "累计击键", value: "\(metrics.lifetimeKeystrokes)")
                    metricBadge(title: "活跃天数", value: "\(metrics.lifetimeActiveDays)")
                    metricBadge(title: "最长连续", value: "\(metrics.longestStreakDays) 天")
                }
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )

                Text("已记录每日/每小时节律、键位频次、快捷键排行、各应用输入分布与分钟级 KPM 采样（不含原文密码）。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)

                Button {
                    actions.onOpenTypingInsights()
                } label: {
                    Label("打开打字可视化洞察面板（热力图 / 词频 / keybr 优化）", systemImage: "chart.bar.xaxis")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                HStack(spacing: 6) {
                    Button("导出 JSON") {
                        actions.onExportJSON()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("导出 CSV") {
                        actions.onExportCSV()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button("导入数据...") {
                        actions.onImportData()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()
                }

                Divider()

                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("统一本地存储路径（测试与正式安装共享）")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        Text(settings.storagePaths.displayPath)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.primary.opacity(0.85))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button("打开目录") {
                        actions.onOpenDataFolder()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
        }
    }

    private var cornerSection: some View {
        sectionCard(title: "吸附角落（点击直接选择）") {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.black.opacity(0.28))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.secondary.opacity(0.32), lineWidth: 1)
                        )

                    VStack {
                        HStack {
                            cornerSelectButton(.topLeft)
                            Spacer()
                            cornerSelectButton(.topRight)
                        }
                        Spacer()
                        Text(settings.dockedCorner.map { "当前停靠：\($0.displayName)" } ?? "当前位置：自由摆放")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Spacer()
                        HStack {
                            cornerSelectButton(.bottomLeft)
                            Spacer()
                            cornerSelectButton(.bottomRight)
                        }
                    }
                    .padding(10)
                }
                .frame(height: 112)
            }
        }
    }

    private func cornerSelectButton(_ corner: ScreenCorner) -> some View {
        let isSelected = settings.dockedCorner == corner
        return Button {
            actions.onDockToCorner(corner)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: corner.symbolName)
                    .font(.system(size: 10, weight: .bold))
                Text(corner.displayName)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(isSelected ? Color.black : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? settings.theme.accentColor : Color.secondary.opacity(0.18))
            )
        }
        .buttonStyle(.plain)
    }

    private var appearanceSection: some View {
        sectionCard(title: "待机外观与置顶") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(ClockTheme.allCases) { theme in
                        let isSelected = settings.theme == theme
                        Button {
                            actions.onSelectTheme(theme)
                        } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    Circle()
                                        .fill(theme.backgroundColor)
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(
                                                    isSelected ? theme.accentColor : Color.secondary.opacity(0.35),
                                                    lineWidth: isSelected ? 2.2 : 1
                                                )
                                        )
                                    Circle()
                                        .fill(theme.primaryInk)
                                        .frame(width: 10, height: 10)
                                }
                                Text(theme.displayName)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .regular))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider()

                Toggle("固定在最前端（所有桌面空间常驻）", isOn: Binding(
                    get: { settings.isAlwaysOnTop },
                    set: { _ in actions.onToggleAlwaysOnTop() }
                ))
                .font(.system(size: 12.5))

                HStack(spacing: 10) {
                    Text("透明度 \(Int(round(settings.windowOpacity * 100)))%")
                        .font(.system(size: 12.5))
                        .frame(width: 82, alignment: .leading)
                    Slider(
                        value: Binding(
                            get: { settings.windowOpacity },
                            set: { actions.onSelectOpacity($0) }
                        ),
                        in: 0.5...1.0,
                        step: 0.05
                    )
                }
            }
        }
    }

    private func sectionCard<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
        }
    }
}

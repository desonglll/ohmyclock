import SwiftUI

/// Native macOS Menu Bar menu for controlling the floating clock, KeyCastr, and typing metrics at any time.
public struct MenuBarMenuView: View {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let onToggleVisibility: () -> Void
    public let actions: ClockWindowActions

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService,
        onToggleVisibility: @escaping () -> Void,
        actions: ClockWindowActions
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.onToggleVisibility = onToggleVisibility
        self.actions = actions
    }

    public var body: some View {
        Button(settings.isClockVisible ? "隐藏时钟" : "显示时钟") {
            onToggleVisibility()
        }

        Button("打字数据可视化...") {
            actions.onOpenTypingInsights()
        }
        .keyboardShortcut("i")

        Button("偏好设置...") {
            actions.onOpenSettings()
        }
        .keyboardShortcut(",")

        Divider()

        Picker("显示样式", selection: Binding(
            get: { settings.style },
            set: { actions.onSelectStyle($0) }
        )) {
            ForEach(ClockStyle.allCases) { style in
                Text(style.displayName).tag(style)
            }
        }

        Menu("停靠角落（直接选择）") {
            ForEach(ScreenCorner.allCases) { corner in
                Button {
                    actions.onDockToCorner(corner)
                } label: {
                    if settings.dockedCorner == corner {
                        Label(corner.displayName, systemImage: "checkmark")
                    } else {
                        Text(corner.displayName)
                    }
                }
            }
        }

        Toggle("固定在最前端", isOn: Binding(
            get: { settings.isAlwaysOnTop },
            set: { _ in actions.onToggleAlwaysOnTop() }
        ))

        Divider()

        Menu("显示信息") {
            Toggle("精确到秒（秒数 / 秒针）", isOn: Binding(
                get: { settings.showSeconds },
                set: { _ in actions.onToggleSeconds() }
            ))

            Toggle("显示日期", isOn: Binding(
                get: { settings.showDate },
                set: { _ in actions.onToggleDate() }
            ))

            Toggle("显示周几", isOn: Binding(
                get: { settings.showWeekday },
                set: { _ in actions.onToggleWeekday() }
            ))

            Divider()

            Toggle("24 小时制（数码表）", isOn: Binding(
                get: { settings.uses24HourFormat },
                set: { _ in actions.onToggle24Hour() }
            ))

            Toggle("平滑扫秒（圆形时钟）", isOn: Binding(
                get: { settings.smoothSecondHand },
                set: { _ in actions.onToggleSmoothSecondHand() }
            ))
        }

        Menu("按键与打字独立悬浮窗") {
            Toggle("按键显示（KeyCastr）", isOn: Binding(
                get: { settings.enableKeyCastr },
                set: { _ in actions.onToggleKeyCastr() }
            ))

            Picker("按键范围", selection: Binding(
                get: { settings.keyCastrMode },
                set: { actions.onSelectKeyCastrMode($0) }
            )) {
                ForEach(KeyCastrMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }

            Divider()

            Toggle("打字速率悬浮条（KPM / WPM）", isOn: Binding(
                get: { settings.showTypingMetrics },
                set: { _ in actions.onToggleTypingMetrics() }
            ))

            Toggle("速度与时刻惊喜彩蛋", isOn: Binding(
                get: { settings.enableEasterEggs },
                set: { _ in actions.onToggleEasterEggs() }
            ))

            if settings.enableEasterEggs {
                Button("预览惊喜彩蛋") {
                    actions.onPreviewEasterEgg()
                }
            }

            Menu("悬浮窗停靠角落") {
                ForEach(ScreenCorner.allCases) { corner in
                    Button {
                        actions.onDockHUDToCorner(corner)
                    } label: {
                        if settings.hudCorner == corner {
                            Label(corner.displayName, systemImage: "checkmark")
                        } else {
                            Text(corner.displayName)
                        }
                    }
                }
            }

            Text("今日：\(keyMonitor.metrics.todayKeystrokes) 次 · 累计 \(keyMonitor.metrics.lifetimeKeystrokes) 次")
                .foregroundStyle(.secondary)

            Button("重置今日统计") {
                actions.onResetTypingMetrics()
            }

            Divider()

            Button("导出完整数据 (JSON)...") {
                actions.onExportJSON()
            }

            Button("导出每日统计 (CSV)...") {
                actions.onExportCSV()
            }

            Button("导入数据 (JSON)...") {
                actions.onImportData()
            }

            Button("打开本地数据目录") {
                actions.onOpenDataFolder()
            }

            if !keyMonitor.isGlobalCaptureReady {
                Divider()
                Button("授权辅助功能 / 输入监控权限...") {
                    actions.onRequestAccessibility()
                }
            }
        }

        Menu("窗口尺寸（\(settings.scalePercentageText)）") {
            ForEach([
                ("小 (80%)", 0.80),
                ("标准 (100%)", 1.00),
                ("大 (125%)", 1.25),
                ("超大 (155%)", 1.55)
            ], id: \.1) { title, value in
                Button {
                    actions.onSelectScale(value)
                } label: {
                    if abs(settings.clockScale - value) < 0.025 {
                        Label(title, systemImage: "checkmark")
                    } else {
                        Text(title)
                    }
                }
            }
            Divider()
            Button("自由调整尺寸...") {
                actions.onOpenSettings()
            }
        }

        Picker("待机主题", selection: Binding(
            get: { settings.theme },
            set: { actions.onSelectTheme($0) }
        )) {
            ForEach(ClockTheme.allCases) { theme in
                Text(theme.displayName).tag(theme)
            }
        }

        Divider()

        Button("退出 ohmyclock") {
            actions.onQuit()
        }
        .keyboardShortcut("q")
    }
}

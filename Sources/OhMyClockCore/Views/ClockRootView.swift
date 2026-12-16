import SwiftUI

/// Actions bridged from SwiftUI views to the AppKit floating window controller.
@MainActor
public struct ClockWindowActions {
    public let onToggleStyle: () -> Void
    public let onSelectStyle: (ClockStyle) -> Void
    public let onToggleAlwaysOnTop: () -> Void
    public let onDockToCorner: (ScreenCorner) -> Void
    public let onDockHUDToCorner: (ScreenCorner) -> Void
    public let onSelectSize: (ClockSize) -> Void
    public let onSelectScale: (Double) -> Void
    public let onSelectTheme: (ClockTheme) -> Void
    public let onToggle24Hour: () -> Void
    public let onToggleSeconds: () -> Void
    public let onToggleDate: () -> Void
    public let onToggleWeekday: () -> Void
    public let onToggleSmoothSecondHand: () -> Void
    public let onSelectOpacity: (Double) -> Void
    public let onToggleKeyCastr: () -> Void
    public let onSelectKeyCastrMode: (KeyCastrMode) -> Void
    public let onToggleTypingMetrics: () -> Void
    public let onToggleEasterEggs: () -> Void
    public let onPreviewEasterEgg: () -> Void
    public let onResetTypingMetrics: () -> Void
    public let onRequestAccessibility: () -> Void
    public let onExportJSON: () -> Void
    public let onExportCSV: () -> Void
    public let onImportData: () -> Void
    public let onOpenDataFolder: () -> Void
    public let onOpenTypingInsights: () -> Void
    public let onOpenSettings: () -> Void
    public let onHideClock: () -> Void
    public let onQuit: () -> Void

    public init(
        onToggleStyle: @escaping () -> Void,
        onSelectStyle: @escaping (ClockStyle) -> Void,
        onToggleAlwaysOnTop: @escaping () -> Void,
        onDockToCorner: @escaping (ScreenCorner) -> Void,
        onDockHUDToCorner: @escaping (ScreenCorner) -> Void,
        onSelectSize: @escaping (ClockSize) -> Void,
        onSelectScale: @escaping (Double) -> Void,
        onSelectTheme: @escaping (ClockTheme) -> Void,
        onToggle24Hour: @escaping () -> Void,
        onToggleSeconds: @escaping () -> Void,
        onToggleDate: @escaping () -> Void,
        onToggleWeekday: @escaping () -> Void,
        onToggleSmoothSecondHand: @escaping () -> Void,
        onSelectOpacity: @escaping (Double) -> Void,
        onToggleKeyCastr: @escaping () -> Void,
        onSelectKeyCastrMode: @escaping (KeyCastrMode) -> Void,
        onToggleTypingMetrics: @escaping () -> Void,
        onToggleEasterEggs: @escaping () -> Void,
        onPreviewEasterEgg: @escaping () -> Void,
        onResetTypingMetrics: @escaping () -> Void,
        onRequestAccessibility: @escaping () -> Void,
        onExportJSON: @escaping () -> Void,
        onExportCSV: @escaping () -> Void,
        onImportData: @escaping () -> Void,
        onOpenDataFolder: @escaping () -> Void,
        onOpenTypingInsights: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onHideClock: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.onToggleStyle = onToggleStyle
        self.onSelectStyle = onSelectStyle
        self.onToggleAlwaysOnTop = onToggleAlwaysOnTop
        self.onDockToCorner = onDockToCorner
        self.onDockHUDToCorner = onDockHUDToCorner
        self.onSelectSize = onSelectSize
        self.onSelectScale = onSelectScale
        self.onSelectTheme = onSelectTheme
        self.onToggle24Hour = onToggle24Hour
        self.onToggleSeconds = onToggleSeconds
        self.onToggleDate = onToggleDate
        self.onToggleWeekday = onToggleWeekday
        self.onToggleSmoothSecondHand = onToggleSmoothSecondHand
        self.onSelectOpacity = onSelectOpacity
        self.onToggleKeyCastr = onToggleKeyCastr
        self.onSelectKeyCastrMode = onSelectKeyCastrMode
        self.onToggleTypingMetrics = onToggleTypingMetrics
        self.onToggleEasterEggs = onToggleEasterEggs
        self.onPreviewEasterEgg = onPreviewEasterEgg
        self.onResetTypingMetrics = onResetTypingMetrics
        self.onRequestAccessibility = onRequestAccessibility
        self.onExportJSON = onExportJSON
        self.onExportCSV = onExportCSV
        self.onImportData = onImportData
        self.onOpenDataFolder = onOpenDataFolder
        self.onOpenTypingInsights = onOpenTypingInsights
        self.onOpenSettings = onOpenSettings
        self.onHideClock = onHideClock
        self.onQuit = onQuit
    }
}

/// Root floating window surface that adapts between rectangular digital and circular analog shapes.
public struct ClockRootView: View {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let actions: ClockWindowActions

    @State private var isHovering = false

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
        let isCircular = settings.style == .analog
        let cornerRadius = settings.currentDigitalCornerRadius

        ZStack(alignment: .bottom) {
            Group {
                switch settings.style {
                case .digital:
                    DigitalClockView(settings: settings)
                case .analog:
                    AnalogClockView(settings: settings)
                }
            }
            .transition(.opacity)

            // Hover-only minimal micro controls with direct 4-corner selector
            HoverControlOverlay(
                settings: settings,
                onToggleStyle: actions.onToggleStyle,
                onToggleAlwaysOnTop: actions.onToggleAlwaysOnTop,
                onDockToCorner: actions.onDockToCorner,
                onOpenSettings: actions.onOpenSettings
            )
            .padding(.bottom, isCircular ? 12 : 6)
            .opacity(isHovering ? 1.0 : 0.0)
            .allowsHitTesting(isHovering)
            .animation(.easeInOut(duration: 0.18), value: isHovering)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(clockClipShape(isCircular: isCircular, cornerRadius: cornerRadius))
        .overlay(
            clockBorderOverlay(isCircular: isCircular, cornerRadius: cornerRadius)
        )
        .contentShape(clockClipShape(isCircular: isCircular, cornerRadius: cornerRadius))
        .opacity(settings.windowOpacity)
        .onHover { hovering in
            isHovering = hovering
        }
        .onTapGesture(count: 2) {
            actions.onToggleStyle()
        }
        .contextMenu {
            contextMenuContent
        }
    }

    private func clockClipShape(isCircular: Bool, cornerRadius: CGFloat) -> AnyShape {
        if isCircular {
            return AnyShape(Circle())
        } else {
            return AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    @ViewBuilder
    private func clockBorderOverlay(isCircular: Bool, cornerRadius: CGFloat) -> some View {
        if isCircular {
            Circle()
                .strokeBorder(settings.theme.bezelBorderColor, lineWidth: 1.0)
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(settings.theme.bezelBorderColor, lineWidth: 1.0)
        }
    }

    @ViewBuilder
    private var contextMenuContent: some View {
        Button {
            actions.onOpenSettings()
        } label: {
            Label("偏好设置（尺寸 / 显示 / 按键）...", systemImage: "slider.horizontal.3")
        }

        Button {
            actions.onOpenTypingInsights()
        } label: {
            Label("打字数据可视化...", systemImage: "chart.bar.xaxis")
        }

        Button {
            actions.onToggleStyle()
        } label: {
            Label(
                settings.style == .digital ? "切换为圆形时钟" : "切换为长方形数码表",
                systemImage: settings.style == .digital ? "clock" : "rectangle.roundedtop"
            )
        }

        Divider()

        Menu("停靠屏幕角落") {
            ForEach(ScreenCorner.allCases) { corner in
                Button {
                    actions.onDockToCorner(corner)
                } label: {
                    if settings.dockedCorner == corner {
                        Label(corner.displayName, systemImage: "checkmark")
                    } else {
                        Label(corner.displayName, systemImage: corner.symbolName)
                    }
                }
            }
        }

        Toggle(isOn: Binding(
            get: { settings.isAlwaysOnTop },
            set: { _ in actions.onToggleAlwaysOnTop() }
        )) {
            Label("固定在最前端", systemImage: "pin")
        }

        Divider()

        Menu("显示信息") {
            Toggle(isOn: Binding(
                get: { settings.showSeconds },
                set: { _ in actions.onToggleSeconds() }
            )) {
                Text("精确到秒（秒数 / 秒针）")
            }

            Toggle(isOn: Binding(
                get: { settings.showDate },
                set: { _ in actions.onToggleDate() }
            )) {
                Text("显示日期")
            }

            Toggle(isOn: Binding(
                get: { settings.showWeekday },
                set: { _ in actions.onToggleWeekday() }
            )) {
                Text("显示周几")
            }

            Divider()

            if settings.style == .digital {
                Toggle(isOn: Binding(
                    get: { settings.uses24HourFormat },
                    set: { _ in actions.onToggle24Hour() }
                )) {
                    Text("24 小时制")
                }
            } else if settings.showSeconds {
                Toggle(isOn: Binding(
                    get: { settings.smoothSecondHand },
                    set: { _ in actions.onToggleSmoothSecondHand() }
                )) {
                    Text("平滑扫秒")
                }
            }
        }

        Menu("按键与打字速率") {
            Toggle(isOn: Binding(
                get: { settings.enableKeyCastr },
                set: { _ in actions.onToggleKeyCastr() }
            )) {
                Text("按键显示（KeyCastr）")
            }

            if settings.enableKeyCastr {
                ForEach(KeyCastrMode.allCases) { mode in
                    Button {
                        actions.onSelectKeyCastrMode(mode)
                    } label: {
                        if settings.keyCastrMode == mode {
                            Label("模式：\(mode.displayName)", systemImage: "checkmark")
                        } else {
                            Text("模式：\(mode.displayName)")
                        }
                    }
                }
            }

            Divider()

            Toggle(isOn: Binding(
                get: { settings.showTypingMetrics },
                set: { _ in actions.onToggleTypingMetrics() }
            )) {
                Text("显示打字速率（KPM / WPM）")
            }

            if settings.showTypingMetrics {
                Button("重置今日打字计数") {
                    actions.onResetTypingMetrics()
                }
            }

            if !keyMonitor.isGlobalCaptureReady {
                Divider()
                Button("授权辅助功能 / 输入监控权限...") {
                    actions.onRequestAccessibility()
                }
            }
        }

        Menu("窗口尺寸（当前 \(settings.scalePercentageText)）") {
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
            Button("自定义尺寸滑块...") {
                actions.onOpenSettings()
            }
        }

        Menu("待机主题") {
            ForEach(ClockTheme.allCases) { theme in
                Button {
                    actions.onSelectTheme(theme)
                } label: {
                    if settings.theme == theme {
                        Label(theme.displayName, systemImage: "checkmark")
                    } else {
                        Text(theme.displayName)
                    }
                }
            }
        }

        Menu("透明度") {
            ForEach([1.0, 0.88, 0.72], id: \.self) { level in
                Button {
                    actions.onSelectOpacity(level)
                } label: {
                    let label = "\(Int(level * 100))%"
                    if abs(settings.windowOpacity - level) < 0.02 {
                        Label(label, systemImage: "checkmark")
                    } else {
                        Text(label)
                    }
                }
            }
        }

        Divider()

        Button("暂时隐藏时钟") {
            actions.onHideClock()
        }

        Button("退出 ohmyclock") {
            actions.onQuit()
        }
    }
}

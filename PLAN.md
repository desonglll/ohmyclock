# ohmyclock — macOS 专注待机时钟制作计划

## 1. 产品定位与设计理念
打造一款基于原生 SwiftUI + AppKit 打造的 macOS 极简桌面专注时钟，视觉灵感源自 iPhone 横屏充电时的 **StandBy（待机显示）** 模式：
- **极致专注**：界面只呈现时间本身，默认状态下零按钮、零标题栏、零多余信息干扰。
- **小巧常驻**：占用极小屏幕空间，支持始终置顶（Always on Top）、跨桌面空间（All Spaces）常驻、边缘磁吸贴角，点击不抢占当前工作应用焦点（Non-activating Panel）。
- **双形态无缝切换**：支持 **长方形数码表** 与 **圆形模拟时钟** 两种形态，切换时保持贴靠角落锚点不变，平滑过渡窗口尺寸与阴影轮廓。

---

## 2. 核心功能规划

### 2.1 视觉风格（StandBy 待机美学）
1. **OLED 极黑表盘**：深邃纯黑底色搭配极细内描边微光（hairline bezel）与自然浮空投影，在亮色与暗色桌面壁纸上均清晰利落。
2. **StandBy 配色主题**：
   - **经典待机（StandBy Classic）**：高对比纯白时间 + 标志性待机橙秒针/点缀。
   - **夜间模式红（Night Red）**：还原 iPhone 待机夜间低眩光暖红风格，适合暗光专注场景。
   - **暖琥珀（Warm Amber）**：柔和暖金质感，久看不刺眼。
   - **极简石墨（Graphite）**：低饱和冷灰白，克制低调。

### 2.2 双样式形态
1. **长方形数码表（Digital）**
   - 紧凑圆角矩形窗口（默认 `216 × 94 pt`，支持小/中/大三档尺寸）。
   - 超粗圆角等宽数字（`.system(..., weight: .heavy, design: .rounded)` + `.monospacedDigit()`），居中撑满视口。
   - 柔和呼吸感冒号，支持 24/12 小时制及可选显示秒数。
2. **圆形时钟（Analog）**
   - 真正的圆形透明窗口（默认 `172 × 172 pt`，透明四角 + 随形状更新的窗口投影）。
   - 使用 SwiftUI `Canvas` 高精度绘制 60 刻度（12 个加粗整点刻度 + 48 个精细分钟刻度）与极简 `12 / 3 / 6 / 9` 刻度字。
   - 立体分层时针/分针 + 带平衡尾针的待机橙/红秒针，默认 1Hz 省电跳秒，可选开启平滑扫秒。

### 2.3 窗口行为与交互设计
1. **浮空置顶与无打扰聚焦**
   - 基于自定义 `NSPanel`（`.borderless` + `.nonactivatingPanel`），拖拽或交互不会夺走当前工作窗口焦点。
   - 默认置顶（`window.level = .floating`），支持随时开关。
   - 设置 `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]`，切换工作空间或进入全屏应用时依旧稳定常驻。
   - 以 `.accessory` 模式运行，不占用 Dock 栏与 `⌘+Tab` 切换列表。
2. **角落常驻与智能磁吸**
   - 支持一键贴靠四个屏幕角落：**左上 / 右上 / 左下 / 右下**（自动避开菜单栏与 Dock，保留 20pt 优雅安全边距）。
   - 支持鼠标任意拖拽；松手时若靠近屏幕任意角落（64pt 磁吸半径内）则平滑吸附并锁定该角。
   - 切换长方形/圆形样式或调整尺寸时，窗口以当前贴靠角落为锚点自动重算位置，绝不偏移或超出屏幕。
3. **隐形交互控制**
   - **平时**：100% 纯时间画面。
   - **鼠标悬停**：底部轻柔浮现极简胶囊微控栏（切换样式、切换置顶、切换贴靠角落），移出即隐藏。
   - **双击表盘**：快速在长方形数码表与圆形时钟之间切换。
   - **右键菜单 & 顶部菜单栏图标（MenuBarExtra）**：完整控制显示/隐藏、形态切换、四角贴靠、主题、尺寸、透明度、24 小时制、秒针显示与退出应用。
   - **状态持久化**：所有偏好与停靠角落自动保存至 `UserDefaults`，下次启动无缝恢复。

---

## 3. 技术架构与目录结构

采用原生 Swift Package（macOS 14+，Swift 6 并发安全）+ `.app` 打包脚本，支持 `swift run`、Xcode 直接打开 `Package.swift`，以及一键打包独立 `ohmyclock.app`。

```text
ohmyclock/
├── Package.swift
├── PLAN.md
├── scripts/
│   └── build_app.sh
├── Sources/
│   ├── ohmyclock/
│   │   └── OhMyClockApp.swift                  # @main 入口、AppDelegate 与 MenuBarExtra
│   └── OhMyClockCore/
│       ├── Input/
│       │   ├── KeyMonitorService.swift         # 原生全局按键监听、辅助功能权限与密码隐私屏蔽
│       │   ├── KeystrokeFormatter.swift        # macOS 快捷键符号格式化
│       │   └── TypingMetricsEngine.swift       # 滚动 KPM / WPM 与今日击键统计引擎
│       ├── Models/
│       │   ├── ClockStyle.swift                # 数码/圆形形态与无级缩放尺寸规范
│       │   ├── ClockTheme.swift                # StandBy 主题色板
│       │   ├── ScreenCorner.swift              # 四角几何计算与磁吸判定算法
│       │   ├── TimeSnapshot.swift              # 12/24 小时、日期、周几与模拟表针角度计算
│       │   └── ClockSettings.swift             # @Observable 状态与 UserDefaults 持久化
│       ├── Views/
│       │   ├── ClockRootView.swift             # 窗口容器、裁剪形态、双击与右键菜单
│       │   ├── DigitalClockView.swift          # StandBy 长方形数码表视图
│       │   ├── AnalogClockView.swift           # StandBy 圆形表盘 Canvas 与指针视图
│       │   ├── HoverControlOverlay.swift       # 悬停极简控制胶囊（含 2×2 四角直选）
│       │   ├── KeystrokeHUDView.swift          # 独立按键与打字速率悬浮窗
│       │   ├── ClockSettingsView.swift         # 偏好设置面板
│       │   └── MenuBarMenuView.swift           # 菜单栏控制菜单
│       └── Window/
│           └── ClockWindowController.swift     # 双独立浮窗管理、置顶、贴角与磁吸动画
└── Tests/
    └── ohmyclockTests/
        └── ClockTests.swift                    # 角落坐标、磁吸、时间、按键、KPM 与持久化单测
```

---

## 4. 实施里程碑
1. **阶段一：工程骨架与数据模型** — 创建 `Package.swift`、样式/尺寸/主题/角落枚举、坐标计算与 `ClockSettings` 持久化层。
2. **阶段二：StandBy 双形态视图** — 实现 `DigitalClockView`、`AnalogClockView`、`HoverControlOverlay` 与 `ClockRootView`。
3. **阶段三：置顶浮窗与贴角引擎** — 实现 `FloatingClockPanel` 与 `ClockWindowController`，完成无焦点浮空、全空间常驻、拖拽磁吸与形态切换锚点动画，以及 `MenuBarExtra`。
4. **阶段四：测试与原生 `.app` 构建验证** — 编写单元测试验证角落几何与状态逻辑，运行 `swift test` 与 `swift build`，并打包可运行的 `build/ohmyclock.app`。

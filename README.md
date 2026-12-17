<div align="center">

<img src="Assets/AppIcon-1024.png" width="128" height="128" alt="ohmyclock App Icon" />

# ohmyclock

**A hyper-focused, iPhone StandBy-inspired floating clock for macOS — with a decoupled native KeyCastr & live typing KPM/WPM HUD.**

[![Release](https://img.shields.io/github/v/release/desonglll/ohmyclock?style=flat-square&color=FF9500)](https://github.com/desonglll/ohmyclock/releases/latest)
[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org/)
[![SwiftUI](https://img.shields.io/badge/UI-Native%20SwiftUI%20%2B%20AppKit-0A84FF?style=flat-square)](https://developer.apple.com/xcode/swiftui/)
[![Dependencies](https://img.shields.io/badge/Dependencies-Zero-30D158?style=flat-square)](#architecture)
[![License: MIT](https://img.shields.io/badge/License-MIT-gray?style=flat-square)](LICENSE)

<br />

<img src="Assets/demo.gif" width="860" alt="ohmyclock Live Demo" />

</div>

---

## Why ohmyclock?

Most desktop clocks are either cluttered widgets full of weather/news noise, or heavy Electron apps eating hundreds of megabytes of RAM.

**ohmyclock** brings the calm, distraction-free craftsmanship of **iPhone StandBy Mode** to your Mac's corner — written in **100% native Swift 6 & SwiftUI** with **zero third-party dependencies** and a sub-1 MB binary footprint.

- **Pure Focus First**: At rest, the clock shows only time (plus optional date & weekday). Zero title bar, zero persistent chrome, zero Dock clutter.
- **Never Steals Focus**: Built on a borderless `.nonactivatingPanel` `NSPanel` — drag, click, or switch styles without pulling focus away from Xcode, your terminal, or your editor.
- **Always There Across Spaces**: Floats gracefully above fullscreen apps and follows you across all macOS Desktop Spaces.
- **Decoupled Native KeyCastr & Typing Telemetry**: Need on-screen shortcuts for screen recordings, livestreams, or live typing speed (**KPM / WPM**)? It lives in its **own independent floating capsule** — completely separate from the clock so your timepiece stays spotless.

---

## Key Features

### StandBy Timepiece

<div align="center">
  <img src="Assets/preview-showcase.png" width="860" alt="ohmyclock Style Showcase" />
</div>

<br />

- **Triple Display Modes + Fullscreen StandBy (`⌃⌥⌘S` or `⌥ + Middle Click` on clock)**: Switch effortlessly between **Rectangular Digital**, **Circular Analog**, and mechanical **Flip Clock**, or enter seamless edge-to-edge **Fullscreen StandBy** (`Esc` or `⌥ + Middle Click` to exit) with optional **Dual-Widget mode** (Clock + Typing/Focus or Secondary World Clock), **OLED burn-in pixel shift**, **IOKit display sleep prevention**, and optional **Auto-StandBy on idle**.
- **4 StandBy Palettes + Auto Night Red**:
  - **StandBy Classic** — crisp OLED white with signature StandBy orange accents
  - **Night Red** — low-glare crimson inspired by StandBy Night Mode (supports automatic Dark Mode or 22:00–07:00 schedule)
  - **Warm Amber** — soft golden luminance for long evening sessions
  - **Graphite** — understated low-contrast monochrome
- **Apple-Grade Stereo Multi-Bloom Audio Luminance**: Captures true-stereo local macOS system audio via native Core Audio Process Tap (`macOS 14.2+`, no virtual drivers, never recorded, auto-recovering across sleep/wake & AirPods switches) with dual-channel `Accelerate` (`vDSP`) 5-voice Mid/Side FFT — driving 6 independent, ultra-low-latency (<25ms attack, velvet release) Metal GPU spatial light blooms (**Sub-Kick**, **Bassline**, **Center Vocals**, **Left & Right Stereo Instruments**, and **Stereo-Panned Air Shimmer**) tailored to each of the 4 StandBy themes (*Solaris Silk*, *Crimson Ember*, *Molten Gold*, *Liquid Titanium*), across both the floating clock and Fullscreen StandBy mode.
- **Quick Focus Timer (`⌃⌥⌘F`) & Completion Micro-Report**: One-click floating Focus Picker anchored beside the clock (`5m Break`, `15m`, `25m`, `45m`, `50m`, `90m`, or custom `1–180m`), with live progress on the clock face, `+5m` extend, persistent focus history, and a completion summary card (`keystrokes + avg KPM`) with a one-click **Start 5m Break** loop.
- **Menu Bar Live Readout & Automation URL Scheme**: Optional live mini-readout next to the Menu Bar icon (`Focus Countdown`, `Live KPM`, or `Secondary Timezone`), **customizable global hotkey recorder**, and `ohmyclock://` URL Scheme (`ohmyclock://focus?minutes=25`, `ohmyclock://standby`, `ohmyclock://privacy/toggle`) for Apple Shortcuts, Raycast, and Alfred.
- **World Clock & Subtle Hourly Chime**: Instant timezone switcher (`Local`, `UTC`, `Cupertino PT`, `New York ET`, `London`, `Tokyo`, `Singapore`, `Sydney`) and optional top-of-hour rim glow pulse / subtle chime.
- **6 Native Apple Clock Typography Styles**: Switch instantaneously between **StandBy Rounded**, **Poster Tall** (SF Pro Compressed), **Swiss Clean**, **Editorial Serif** (New York), **Ultra Light**, and **Studio Mono** via visual lock-screen preview tiles — applied across Digital, Flip, Analog numerals, and Fullscreen StandBy with zero jitter.
- **Ghost Proximity Mode & Multi-Display Picker**: Automatically fades and becomes click-through for both the clock and typing HUD capsule when your cursor approaches (hold `⌥` to interact or bypass corner snap), plus dedicated display routing for both the corner clock and Fullscreen StandBy.
- **100% Bilingual (`English` & `简体中文`)**: Native Apple `.lproj` localization with instant live language switching across all views, menus, dates, weekdays, and insights.
- **Continuous Resizing**: Smooth `65% – 185%` scale slider + instant presets (`80%`, `100%`, `125%`, `155%`), anchored cleanly to your docked corner while resizing.
- **Configurable Display Precision**: Toggle between minute precision (`HH:MM` / minimal 2-hand dial) and second precision (`HH:MM:SS` / sweeping or 1 Hz ticking second hand), plus optional **Date**, **Weekday**, and **12h / 24h** format.

### Effortless Corner Docking
- **Direct 2×2 Hover Corner Picker**: Hover over the clock and click any of the four quadrants to jump directly to **Top-Left**, **Top-Right**, **Bottom-Left**, or **Bottom-Right** in one click — no cycling through corners.
- **Magnetic Edge Snap**: Drag anywhere on the surface; releasing near any screen corner snaps smoothly into place while respecting your Menu Bar and Dock safe margins.
- **Visual Preferences Window**: Native macOS Settings window with a spatial 4-corner desktop selector, live size slider, theme swatches, and opacity control.

### Decoupled Native KeyCastr & Typing Speed (KPM / WPM)
- **Magnetic Clock Docking + Free Placement**: Magnetically attaches to your floating clock by default (10pt gap, auto-flipping above or below to respect your Menu Bar & Dock) with one-click **Left / Center / Right** alignment — or drag away anytime to detach and float independently anywhere on screen.
- **Native `CGEventTap` Engine**: Powered by macOS `CGEvent.tapCreate` (supporting both **Accessibility** and **Input Monitoring** seamlessly), with a calm **guided onboarding card** that visually shows the exact System Settings switch, slides gracefully aside so nothing overlaps, and auto-detects authorization in 0.45s without restarting.
- **Native macOS Keystroke Visualization**:
  - **Shortcuts Only** *(default)* — quietly surfaces modifier chords like `⇧⌘P` or `⌃⌥␣` and stays completely invisible during normal typing.
  - **All Keys** — merges rapid typing into a single sleek obsidian capsule and collapses repeated keys into `×N`, fading out automatically after idle.
- **Live Typing Speed Telemetry**: Rolling-window **KPM** (Keys Per Minute / typing RPM), **WPM**, daily peak, and daily keystroke counter.
- **Restrained Obsidian Easter Eggs**: Subtle, non-intrusive surprise capsules for sustained speed breakthroughs (`180+ / 260+ / 340+ KPM`), daily milestones (`1,000 / 5,000 / 10,000`), and iconic clock moments (`09:41 Cupertino Time`, `10:24`, `11:11`, `13:37`, `22:22`, `00:00`) — strictly capped to once per day with cooldowns.
- **Privacy by Design + One-Click Privacy Pause (`⌃⌥⌘P`)**: Automatically pauses via macOS `IsSecureEventInputEnabled()` whenever you are inside a password field, plus a one-click **Privacy Pause** hotkey (`⌃⌥⌘P`, swapping the Menu Bar icon to `eye.slash.fill`) to suspend KeyCastr & recording during meetings or screen sharing.

### keybr-Inspired Typing Insights Dashboard & Multi-Layout Ergonomics
- **Native SwiftUI + Swift Charts Dashboard (`⌘I` or double-click the KPM pill)**:
  - **Multi-Layout Hardware Keyboard Projection + Custom Keymap Editor**: Switch between **QWERTY**, **Colemak-DH (ANSI Angle-Mod)**, **Colemak-DH (Matrix / Split)**, **Colemak**, **Dvorak**, **Workman**, or remap any individual keycap and finger in the visual **Custom Keymap Editor** for QMK / VIA / ZMK boards.
  - **Multi-Layout "What-If" Simulator & Same-Finger Bigrams (SFB)**: Projects your real typing & bigram history across layouts to compare **Home Row %**, **Left/Right Balance**, **SFB %**, and **Hand Alternation %**, plus highlights your slowest bigram transitions.
  - **Interactive Keyboard Heatmap**: Toggle **Frequency Heatmap**, **keybr Mastery** (EMA inter-key latency vs. 300ms target), and **Finger Zones**. Click any keycap to inspect hits, smoothed ms latency, mastery %, and assigned finger.
  - **365-Day Contribution Heatmap, Micro-Practice & Wrist Break Guard**: GitHub-style yearly typing calendar, targeted weak-key warm-up drills, optional activity-driven wrist-break nudges, and **2× Retina Shareable Typing Report Card PNG** export.
- **Unified Local Storage & Two-Step Verified Data Clearing**: Every build shares `~/Library/Application Support/ohmyclock/` (`settings.json` + `typing-stats.json`) with **JSON Backup Export**, **Daily CSV Export**, **Merge / Replace Import**, a **zero-dependency GitHub Update Checker**, and **two-step verified data deletion** (**Clear Last 24 Hours** or **Clear All Data**).

---

## Quick Start

### Option 1: Install via Homebrew (Recommended)

Signed with Apple Developer ID and **Apple Notarized** — zero Gatekeeper warnings. Includes the `ohmyclock` CLI launcher automatically:

```bash
brew install --cask desonglll/tap/ohmyclock
ohmyclock
```

Control ohmyclock right from your terminal:

```bash
ohmyclock                  # Launch in background
ohmyclock focus 25         # Start a 25-minute Focus session
ohmyclock standby          # Toggle Fullscreen StandBy mode
ohmyclock audioglow        # Toggle Audio Reactive Ambient Luminance
ohmyclock privacy          # Toggle one-click Privacy Pause
ohmyclock style flip       # Switch to Flip Clock
ohmyclock font tall        # Switch clock typography (rounded|tall|swiss|serif|light|mono)
ohmyclock insights         # Open Typing Insights dashboard
```

To upgrade anytime:

```bash
brew upgrade --cask ohmyclock
```

### Option 2: Download Prebuilt App

Grab the **signed & Apple Notarized** `.dmg` or `.zip` from **[GitHub Releases](https://github.com/desonglll/ohmyclock/releases/latest)**:
1. Open `ohmyclock-v1.3.4-macos-arm64.dmg` and drag **ohmyclock.app** into **Applications** (or unzip `ohmyclock-v1.3.4-macos-arm64.zip`).
2. Launch directly — no quarantine bypass required.

### Option 3: Build from Source

#### Requirements
- **macOS 14.0 (Sonoma)** or later
- **Xcode 16+** / **Swift 6.0+** toolchain

```bash
git clone https://github.com/desonglll/ohmyclock.git
cd ohmyclock
./scripts/build_app.sh
open build/ohmyclock.app
```

You can also drag `build/ohmyclock.app` directly into `/Applications`, or open `Package.swift` in Xcode to inspect and run the project.

### Enabling Global KeyCastr & Typing Speed (Optional)
macOS requires **Accessibility** permission to monitor global keyboard events across other apps:
1. Hover over the clock and click the settings icon (or open **Menu Bar → Preferences / 偏好设置**).
2. Click **Grant Accessibility / 前往授权** and toggle **ohmyclock** on in *System Settings → Privacy & Security → Accessibility*.
3. Global shortcut visualization and KPM/WPM tracking activate automatically — no restart required.

---

## Interactions & Controls

| Action | Behavior |
| :--- | :--- |
| **Double-click clock** | Toggle between Rectangular Digital & Circular Analog |
| **Double-click KPM HUD** | Open the **Typing Insights Dashboard** (`⌘I`) |
| **Hover over clock** | Reveal minimal hover pill (Style, Quick Focus Timer, Pin, direct 2×2 Corner Grid, Preferences) |
| **Global Hotkeys** | `⌃⌥⌘C` Show/Hide Clock · `⌃⌥⌘K` Toggle KeyCastr · `⌃⌥⌘S` Fullscreen StandBy · `⌃⌥⌘F` Quick Focus Picker · `⌃⌥⌘P` Privacy Pause |
| **Drag clock / HUD** | Reposition freely; magnetically snaps when released near any screen corner |
| **Right-click clock or HUD** | Quick context menu for themes, precision, date/weekday, corners, insights, KeyCastr & KPM |
| **Menu Bar icon (`⌘,` / `⌘I`)** | Show/hide clock, open Typing Insights, open Preferences, export/import data, or quit (`⌘Q`) |

---

## Architecture

```text
ohmyclock/
├── Package.swift                               # SwiftPM manifest (macOS 14+, Swift 6)
├── Assets/
│   ├── AppIcon.icns                            # Multi-resolution macOS HIG app icon
│   ├── AppIcon-1024.png                        # Master 1024×1024 icon artwork
│   ├── demo.gif                                # Animated README demo
│   └── preview-showcase.png                    # Static style showcase banner
├── scripts/
│   ├── build_app.sh                            # Release build + native .app packager
│   ├── build_release.sh                        # Packages DMG, ZIP, and SHA-256 checksums
│   ├── generate_icon.swift                     # Procedural Apple HIG icon generator
│   ├── generate_demo_gif.swift                 # Animated demo GIF frame renderer
│   └── generate_showcase.swift                 # SwiftUI showcase banner renderer
├── Sources/
│   ├── ohmyclock/
│   │   └── OhMyClockApp.swift                  # @main entry, AppDelegate & MenuBarExtra
│   └── OhMyClockCore/
│       ├── Domain/                             # Pure, unit-testable value models & state machines
│       │   ├── ClockStyle.swift                # Digital/Analog modes & continuous scale geometry
│       │   ├── ClockTheme.swift                # StandBy color palettes
│       │   ├── ClockTimezone.swift             # World Clock IANA timezone presets
│       │   ├── EasterEggEngine.swift           # Speed tiers, milestones & iconic time Easter Eggs
│       │   ├── FocusTimerEngine.swift          # Drift-free Pomodoro / Focus state machine
│       │   ├── HourlyChime.swift               # Deterministic top-of-hour detector
│       │   ├── KeyboardLayoutModel.swift       # Multi-layout (QWERTY/Colemak-DH/Dvorak/Workman) & keybr analyzer
│       │   ├── KeystrokeFormatter.swift        # Native Apple modifier glyph & heatmap formatting
│       │   ├── NightModeSchedule.swift         # Auto Night Red policy resolver
│       │   ├── ScreenCorner.swift              # Corner framing & magnetic snap math
│       │   └── TimeSnapshot.swift              # Localized time, date & analog hand math
│       ├── Localization/
│       │   └── L10n.swift                      # Native Apple .lproj facade with live language switching
│       ├── Resources/
│       │   ├── en.lproj/Localizable.strings    # Full English localization
│       │   └── zh-Hans.lproj/Localizable.strings # Full Simplified Chinese localization
│       ├── Services/                           # Thin native macOS system integrations
│       │   ├── GhostModeController.swift       # Proximity fade & click-through with Option override
│       │   ├── GlobalHotKeyService.swift       # Native Carbon RegisterEventHotKey
│       │   ├── KeyMonitorService.swift         # Native CGEventTap + Secure Input + Privacy Pause
│       │   ├── LaunchAtLoginService.swift      # Native SMAppService.mainApp
│       │   ├── TypingMetricsEngine.swift       # Rolling KPM/WPM, EMA latency, focus stats & analytics
│       │   └── UpdateCheckerService.swift      # Zero-dependency GitHub Releases checker
│       ├── Storage/
│       │   ├── AppStoragePaths.swift           # Unified ~/Library/Application Support/ohmyclock/
│       │   ├── ClockSettings.swift             # @Observable unified JSON settings state
│       │   └── TypingAnalyticsModels.swift     # Visualization-ready JSON/CSV schemas & merge logic
│       └── UI/
│           ├── Clock/                          # Digital, Analog, Hover Overlay, Quick Focus Picker & Fullscreen StandBy
│           ├── HUD/                            # Independent transparent-corner KeyCastr & KPM HUD
│           ├── Insights/                       # Insights Dashboard, 365-Day Heatmap, Micro-Practice & Report Card
│           ├── Settings/                       # Native Preferences, Menu Bar & Accessibility Onboarding
│           └── Window/                         # Multi-display floating panel & window coordinator
└── Tests/
    └── ohmyclockTests/
        └── ClockTests.swift                    # Swift Testing unit suite
```

### Run Unit Tests

```bash
swift test
```

---

## Contributing

Contributions, design polish, and feature ideas are warmly welcome! Feel free to open an issue or submit a pull request.

If **ohmyclock** helps you stay focused, consider giving it a **Star**!

## License

Released under the [MIT License](LICENSE).

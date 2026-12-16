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

- **Dual Display Modes**: Instantly switch between a compact **Rectangular Digital** readout and a **True Circular Analog** dial (transparent exterior + native WindowServer shadow, no square edges).
- **4 StandBy Palettes**:
  - **StandBy Classic** — crisp OLED white with signature StandBy orange accents
  - **Night Red** — low-glare crimson inspired by StandBy Night Mode
  - **Warm Amber** — soft golden luminance for long evening sessions
  - **Graphite** — understated low-contrast monochrome
- **Continuous Resizing**: Smooth `65% – 185%` scale slider + instant presets (`80%`, `100%`, `125%`, `155%`), anchored cleanly to your docked corner while resizing.
- **Configurable Display Precision**: Toggle between minute precision (`HH:MM` / minimal 2-hand dial) and second precision (`HH:MM:SS` / sweeping or 1 Hz ticking second hand), plus optional **Date**, **Weekday**, and **12h / 24h** format.

### Effortless Corner Docking
- **Direct 2×2 Hover Corner Picker**: Hover over the clock and click any of the four quadrants to jump directly to **Top-Left**, **Top-Right**, **Bottom-Left**, or **Bottom-Right** in one click — no cycling through corners.
- **Magnetic Edge Snap**: Drag anywhere on the surface; releasing near any screen corner snaps smoothly into place while respecting your Menu Bar and Dock safe margins.
- **Visual Preferences Window**: Native macOS Settings window with a spatial 4-corner desktop selector, live size slider, theme swatches, and opacity control.

### Decoupled Native KeyCastr & Typing Speed (KPM / WPM)
- **Completely Separate Floating Window**: Runs independently from the clock (defaults to Bottom-Left while the clock sits at Top-Right), freely draggable anywhere with its own corner docking.
- **Native `CGEventTap` Engine**: Powered by macOS `CGEvent.tapCreate` (supporting both **Accessibility** and **Input Monitoring** seamlessly), with a calm **guided onboarding card** that visually shows the exact System Settings switch, slides gracefully aside so nothing overlaps, and auto-detects authorization in 0.45s without restarting.
- **Native macOS Keystroke Visualization**:
  - **Shortcuts Only** *(default)* — quietly surfaces modifier chords like `⇧⌘P` or `⌃⌥␣` and stays completely invisible during normal typing.
  - **All Keys** — merges rapid typing into a single sleek obsidian capsule and collapses repeated keys into `×N`, fading out automatically after idle.
- **Live Typing Speed Telemetry**: Rolling-window **KPM** (Keys Per Minute / typing RPM), **WPM**, daily peak, and daily keystroke counter.
- **Restrained Obsidian Easter Eggs**: Subtle, non-intrusive surprise capsules for sustained speed breakthroughs (`180+ / 260+ / 340+ KPM`), daily milestones (`1,000 / 5,000 / 10,000`), and iconic clock moments (`09:41 Cupertino Time`, `10:24`, `11:11`, `13:37`, `22:22`, `00:00`) — strictly capped to once per day with cooldowns.
- **Privacy by Design**: Automatically pauses via macOS `IsSecureEventInputEnabled()` whenever you are inside a password or secure input field. Digits, underscores, and raw typed sentences are **never** logged.

### keybr-Inspired Typing Insights Dashboard & Unified Local Storage
- **Native SwiftUI + Swift Charts Dashboard (`⌘I` or double-click the KPM pill)**:
  - **Interactive Mac ANSI QWERTY Keyboard**: Switch between **Frequency Heatmap**, **keybr Confidence** (EMA inter-key latency vs. 300ms target), and **Finger Zones**. Click any keycap to inspect hits, smoothed ms latency, confidence %, and assigned finger.
  - **Strongest & Most-Pressed Keys + Top Words**: Highlights your fastest/most-proficient key, most-pressed key, active keyboard coverage (`X / 26` letters), and top privacy-filtered alphabetic words.
  - **Typing Profile & Rhythm**: Left/Right hand balance, 8-finger workload distribution, row breakdown, 24-hour typing rhythm bar chart, top apps, and top shortcuts.
  - **keybr Optimization Coaching**: Automatically detects your slowest / most error-prone bottleneck keys and generates targeted warm-up words.
- **Unified Fixed Local Storage**: Every build (Xcode, `swift run`, `build/ohmyclock.app`, or `/Applications/ohmyclock.app`) shares `~/Library/Application Support/ohmyclock/` (`settings.json` + `typing-stats.json`) with one-click **JSON Backup Export**, **Daily CSV Export**, and **Merge / Replace JSON Import**.

---

## Quick Start

### Option 1: Download Prebuilt App (Recommended)

Grab the latest `.dmg` or `.zip` from **[GitHub Releases](https://github.com/desonglll/ohmyclock/releases/latest)**:
1. Open `ohmyclock-v1.1.0-macos-arm64.dmg` and drag **ohmyclock.app** into **Applications** (or unzip `ohmyclock-v1.1.0-macos-arm64.zip`).
2. Since the release is ad-hoc signed (no paid Apple Developer notarization yet), if macOS Gatekeeper prompts on first launch, run:
   ```bash
   xattr -cr /Applications/ohmyclock.app
   open /Applications/ohmyclock.app
   ```

### Option 2: Build from Source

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
| **Hover over clock** | Reveal minimal hover pill (Style, Pin, direct 2×2 Corner Grid, Preferences) |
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
│       ├── Input/
│       │   ├── EasterEggEngine.swift           # Speed tiers, milestones & iconic time Easter Eggs
│       │   ├── KeyboardLayoutModel.swift       # Mac QWERTY geometry, finger zones & keybr analyzer
│       │   ├── KeyMonitorService.swift         # Native CGEventTap + Secure Input guard
│       │   ├── KeystrokeFormatter.swift        # Native Apple modifier glyph & heatmap key formatting
│       │   └── TypingMetricsEngine.swift       # Rolling KPM/WPM, EMA latency & word analytics
│       ├── Models/
│       │   ├── ClockSettings.swift             # @Observable unified JSON settings state
│       │   ├── ClockStyle.swift                # Digital/Analog modes & continuous scale geometry
│       │   ├── ClockTheme.swift                # StandBy color palettes
│       │   ├── ScreenCorner.swift              # Corner framing & magnetic snap math
│       │   └── TimeSnapshot.swift              # Deterministic time, date & analog hand math
│       ├── Storage/
│       │   ├── AppStoragePaths.swift           # Unified ~/Library/Application Support/ohmyclock/
│       │   └── TypingAnalyticsModels.swift     # Visualization-ready JSON/CSV schemas & merge logic
│       ├── Views/
│       │   ├── AnalogClockView.swift           # Canvas-rendered circular StandBy timepiece
│       │   ├── DigitalClockView.swift          # StandBy rounded heavy digital timepiece
│       │   ├── ClockRootView.swift             # Shape masking, hover overlay & context menu
│       │   ├── HoverControlOverlay.swift       # Micro hover bar with direct 2×2 corner picker
│       │   ├── KeystrokeHUDView.swift          # Independent KeyCastr, KPM & Easter Egg HUD
│       │   ├── PermissionOnboardingView.swift  # Guided Accessibility onboarding card
│       │   ├── TypingInsightsView.swift        # Native Swift Charts & QWERTY heatmap dashboard
│       │   ├── ClockSettingsView.swift         # Native macOS Preferences window
│       │   └── MenuBarMenuView.swift           # Native MenuBarExtra controls
│       └── Window/
│           └── ClockWindowController.swift     # Dual floating panels, onboarding & dashboard coordinator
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

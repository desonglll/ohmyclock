#!/usr/bin/env swift
import AppKit
import SwiftUI

struct DemoSceneState {
    let time: Double // 0.0 ... 6.0

    var phase: Int {
        if time < 2.0 { return 0 }       // Classic Digital + Typing
        if time < 4.0 { return 1 }       // Circular Analog + Shortcut
        return 2                         // Night Red + Bottom-Right Corner
    }

    var isAnalog: Bool { phase == 1 }
    var isNightRed: Bool { phase == 2 }

    // Smoothly interpolate clock corner: Top-Right -> Bottom-Right -> Top-Right
    var clockNormalizedPosition: CGPoint {
        if time < 3.8 {
            return CGPoint(x: 1.0, y: 0.0) // Top-Right
        } else if time < 4.3 {
            let t = smoothstep((time - 3.8) / 0.5)
            return CGPoint(x: 1.0, y: t)   // Glide down to Bottom-Right
        } else if time < 5.5 {
            return CGPoint(x: 1.0, y: 1.0) // Bottom-Right
        } else {
            let t = smoothstep((time - 5.5) / 0.5)
            return CGPoint(x: 1.0, y: 1.0 - t) // Glide back to Top-Right
        }
    }

    var clockCornerBadge: String {
        if time >= 4.05 && time < 5.75 { return "Bottom-Right" }
        return "Top-Right"
    }

    var caption: String {
        if time < 2.0 {
            return "StandBy Digital  ·  Decoupled KeyCastr & Live KPM/WPM HUD"
        } else if time < 4.0 {
            return "Double-Click → True Circular Analog  ·  Transparent Corners"
        } else {
            return "StandBy Night Red  ·  Instant 4-Corner Snapping"
        }
    }

    var currentSeconds: Int { 36 + Int(time) }

    var kpm: Int {
        if time < 0.5 { return 138 }
        if time < 1.2 { return 154 }
        if time < 2.2 { return 168 }
        if time < 3.4 { return 162 }
        if time < 4.2 { return 124 }
        return 0
    }

    var wpm: Int { Int(round(Double(kpm) / 5.0)) }

    var keystrokeLabel: String? {
        if time >= 0.45 && time < 1.70 { return "⇧⌘P" }
        if time >= 2.35 && time < 3.55 { return "⌘S" }
        return nil
    }

    var keystrokeRepeat: Int {
        if time >= 2.85 && time < 3.55 { return 2 }
        return 1
    }

    var keystrokeOpacity: Double {
        if time >= 0.45 && time < 1.70 {
            return fadeEnvelope(t: time, start: 0.45, end: 1.70)
        }
        if time >= 2.35 && time < 3.55 {
            return fadeEnvelope(t: time, start: 2.35, end: 3.55)
        }
        return 0.0
    }

    var sweepSecondDegrees: Double {
        let baseSec = 36.0 + time
        return (baseSec.truncatingRemainder(dividingBy: 60.0)) * 6.0
    }

    private func smoothstep(_ x: Double) -> Double {
        let c = min(max(x, 0), 1)
        return c * c * (3 - 2 * c)
    }

    private func fadeEnvelope(t: Double, start: Double, end: Double) -> Double {
        let fadeIn = min(max((t - start) / 0.14, 0), 1)
        let fadeOut = min(max((end - t) / 0.22, 0), 1)
        return min(fadeIn, fadeOut)
    }
}

struct DemoFrameView: View {
    let state: DemoSceneState

    var body: some View {
        ZStack {
            // macOS dark desktop wallpaper
            LinearGradient(
                colors: [
                    Color(red: 0.075, green: 0.088, blue: 0.135),
                    Color(red: 0.042, green: 0.048, blue: 0.074),
                    Color(red: 0.024, green: 0.026, blue: 0.038)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [Color(red: 0.22, green: 0.32, blue: 0.65).opacity(0.22), .clear],
                center: UnitPoint(x: 0.30, y: 0.28),
                startRadius: 20,
                endRadius: 340
            )
            RadialGradient(
                colors: [Color(red: 0.96, green: 0.45, blue: 0.10).opacity(0.10), .clear],
                center: UnitPoint(x: 0.80, y: 0.72),
                startRadius: 20,
                endRadius: 320
            )

            // Subtle macOS Menu Bar
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 11.5))
                    Text("Xcode")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text("File   Edit   View   Build")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.65))
                    Spacer()
                    Image(systemName: "clock.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Color(red: 1.0, green: 0.58, blue: 0.0))
                    Text("Tue 09:41")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.82))
                }
                .foregroundStyle(.white.opacity(0.88))
                .padding(.horizontal, 16)
                .frame(height: 26)
                .background(Color.black.opacity(0.38))

                Spacer()
            }

            // Minimal blurred background code editor window to give authentic desktop context
            backgroundEditorWindow
                .offset(x: -55, y: 6)

            // Floating Clock Panel (glides cleanly between Top-Right & Bottom-Right)
            GeometryReader { geo in
                let topY: CGFloat = 46
                let bottomY: CGFloat = geo.size.height - 62
                let clockSize = currentClockSize
                let x = geo.size.width - 26 - clockSize.width * 0.5
                let yTop = topY + clockSize.height * 0.5
                let yBottom = bottomY - clockSize.height * 0.5
                let y = yTop + (yBottom - yTop) * state.clockNormalizedPosition.y

                clockView
                    .position(x: x, y: y)
            }

            // Decoupled Floating KeyCastr & Typing KPM/WPM HUD in Bottom-Left
            VStack {
                Spacer()
                HStack {
                    decoupledHUD
                    Spacer()
                }
                .padding(.leading, 26)
                .padding(.bottom, 50)
            }

            // Clean bottom feature caption pill
            VStack {
                Spacer()
                HStack(spacing: 8) {
                    Circle()
                        .fill(state.isNightRed ? Color(red: 1.0, green: 0.25, blue: 0.2) : Color(red: 1.0, green: 0.58, blue: 0.0))
                        .frame(width: 6, height: 6)
                    Text(state.caption)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.78))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.black.opacity(0.45))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8))
                )
                .padding(.bottom, 12)
            }
        }
        .frame(width: 960, height: 540)
    }

    private var currentClockSize: CGSize {
        if state.isAnalog { return CGSize(width: 174, height: 174) }
        if state.isNightRed { return CGSize(width: 214, height: 96) }
        return CGSize(width: 264, height: 114)
    }

    private var backgroundEditorWindow: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34)).frame(width: 10, height: 10)
                Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18)).frame(width: 10, height: 10)
                Circle().fill(Color(red: 0.16, green: 0.78, blue: 0.25)).frame(width: 10, height: 10)
                Spacer()
                Text("OhMyClockApp.swift — ohmyclock")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 30)
            .background(Color.white.opacity(0.04))

            VStack(alignment: .leading, spacing: 8) {
                codeLine("import", " SwiftUI", Color(red: 0.99, green: 0.42, blue: 0.65))
                codeLine("@main", " struct OhMyClockApp: App {", Color(red: 0.68, green: 0.56, blue: 1.0))
                codeLine("    ", "var body: some Scene {", .white.opacity(0.65))
                codeLine("        ", "MenuBarExtra(\"ohmyclock\", systemImage: \"clock.fill\") {", Color(red: 0.40, green: 0.82, blue: 0.96))
                codeLine("            ", "MenuBarMenuView(settings: settings, actions: actions)", .white.opacity(0.55))
                codeLine("        ", "}", .white.opacity(0.45))
                codeLine("    ", "}", .white.opacity(0.45))
                codeLine("}", "", .white.opacity(0.45))
            }
            .padding(20)
            Spacer()
        }
        .frame(width: 560, height: 320)
        .background(Color(red: 0.08, green: 0.09, blue: 0.12).opacity(0.76))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.42), radius: 24, x: 0, y: 14)
    }

    private func codeLine(_ prefix: String, _ rest: String, _ accent: Color) -> some View {
        HStack(spacing: 0) {
            Text(prefix).foregroundStyle(accent)
            Text(rest).foregroundStyle(.white.opacity(0.68))
        }
        .font(.system(size: 12, weight: .regular, design: .monospaced))
    }

    @ViewBuilder
    private var clockView: some View {
        if state.isAnalog {
            analogClock
        } else if state.isNightRed {
            digitalClock(
                hour: "22",
                min: "15",
                sec: nil,
                meta: nil,
                bg: Color(red: 0.03, green: 0.01, blue: 0.01),
                ink: Color(red: 1.0, green: 0.23, blue: 0.19),
                accent: Color(red: 1.0, green: 0.32, blue: 0.24),
                border: Color(red: 1.0, green: 0.24, blue: 0.20).opacity(0.30),
                glow: Color(red: 0.95, green: 0.16, blue: 0.14).opacity(0.15),
                size: CGSize(width: 214, height: 96)
            )
        } else {
            digitalClock(
                hour: "09",
                min: "41",
                sec: String(format: "%02d", state.currentSeconds),
                meta: "Dec 15 · Tue",
                bg: Color(red: 0.04, green: 0.04, blue: 0.05),
                ink: Color(red: 0.97, green: 0.97, blue: 0.98),
                accent: Color(red: 1.0, green: 0.58, blue: 0.0),
                border: Color.white.opacity(0.16),
                glow: Color.white.opacity(0.06),
                size: CGSize(width: 264, height: 114)
            )
        }
    }

    private func digitalClock(
        hour: String,
        min: String,
        sec: String?,
        meta: String?,
        bg: Color,
        ink: Color,
        accent: Color,
        border: Color,
        glow: Color,
        size: CGSize
    ) -> some View {
        ZStack {
            bg
            RadialGradient(colors: [glow, .clear], center: .center, startRadius: 4, endRadius: 140)
            VStack(spacing: meta != nil ? 2 : 0) {
                if let meta {
                    Text(meta)
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(ink.opacity(0.68))
                }
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(hour)
                    Text(":")
                        .foregroundStyle(accent.opacity(state.currentSeconds % 2 == 0 ? 0.95 : 0.50))
                        .offset(y: -3)
                    Text(min)
                    if let sec {
                        Text(":")
                            .foregroundStyle(accent.opacity(state.currentSeconds % 2 == 0 ? 0.95 : 0.50))
                            .offset(y: -3)
                        Text(sec)
                            .foregroundStyle(accent.opacity(0.95))
                    }
                }
                .font(.system(size: sec != nil ? 45 : 58, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(ink)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(border, lineWidth: 1.1))
        .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 10)
    }

    private var analogClock: some View {
        let ink = Color(red: 0.97, green: 0.97, blue: 0.98)
        let accent = Color(red: 1.0, green: 0.58, blue: 0.0)
        let bg = Color(red: 0.04, green: 0.04, blue: 0.05)

        return ZStack {
            bg
            Canvas { ctx, size in
                let d = min(size.width, size.height)
                let r = d * 0.5
                let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                let outerR = r * 0.905

                for tick in 0..<60 {
                    let a = Double(tick) * 6.0 * .pi / 180.0 - .pi / 2.0
                    let isCard = tick % 15 == 0
                    let isHr = tick % 5 == 0
                    let len = isCard ? r * 0.115 : (isHr ? r * 0.088 : r * 0.044)
                    var p = Path()
                    p.move(to: CGPoint(x: c.x + CGFloat(cos(a)) * (outerR - len), y: c.y + CGFloat(sin(a)) * (outerR - len)))
                    p.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * outerR, y: c.y + CGFloat(sin(a)) * outerR))
                    ctx.stroke(p, with: .color(isCard ? ink : (isHr ? ink.opacity(0.75) : Color.white.opacity(0.28))), style: StrokeStyle(lineWidth: isCard ? 2.6 : (isHr ? 2.0 : 1.0), lineCap: .round))
                }

                for (lbl, ang) in [("12", -.pi / 2.0), ("3", 0.0), ("6", .pi / 2.0), ("9", .pi)] {
                    let pos = CGPoint(x: c.x + CGFloat(cos(ang)) * r * 0.665, y: c.y + CGFloat(sin(ang)) * r * 0.665)
                    ctx.draw(ctx.resolve(Text(lbl).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(ink.opacity(0.92))), at: pos, anchor: .center)
                }

                let compCenter = CGPoint(x: c.x, y: c.y + r * 0.325)
                let resolved = ctx.resolve(Text("12/15 TUE").font(.system(size: 10.5, weight: .semibold, design: .rounded)).foregroundStyle(ink.opacity(0.76)))
                let ts = resolved.measure(in: size)
                let pr = CGRect(x: compCenter.x - ts.width * 0.5 - 6, y: compCenter.y - ts.height * 0.5 - 2, width: ts.width + 12, height: ts.height + 4)
                ctx.fill(Path(roundedRect: pr, cornerRadius: pr.height * 0.5), with: .color(Color.white.opacity(0.11)))
                ctx.draw(resolved, at: compCenter, anchor: .center)

                func hand(deg: Double, len: CGFloat, w: CGFloat) {
                    let a = (deg - 90) * .pi / 180
                    let s = CGPoint(x: c.x + CGFloat(cos(a)) * r * 0.11, y: c.y + CGFloat(sin(a)) * r * 0.11)
                    let e = CGPoint(x: c.x + CGFloat(cos(a)) * len, y: c.y + CGFloat(sin(a)) * len)
                    var n = Path(); n.move(to: c); n.addLine(to: s)
                    ctx.stroke(n, with: .color(ink), style: StrokeStyle(lineWidth: w * 0.55, lineCap: .round))
                    var b = Path(); b.move(to: s); b.addLine(to: e)
                    ctx.stroke(b, with: .color(ink), style: StrokeStyle(lineWidth: w, lineCap: .round))
                }
                hand(deg: 304.5, len: r * 0.47, w: 5.5)
                hand(deg: 54.0, len: r * 0.72, w: 4.2)

                let sa = (state.sweepSecondDegrees - 90.0) * .pi / 180.0
                var sp = Path()
                sp.move(to: CGPoint(x: c.x - CGFloat(cos(sa)) * r * 0.17, y: c.y - CGFloat(sin(sa)) * r * 0.17))
                sp.addLine(to: CGPoint(x: c.x + CGFloat(cos(sa)) * r * 0.80, y: c.y + CGFloat(sin(sa)) * r * 0.80))
                ctx.stroke(sp, with: .color(accent), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))

                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)), with: .color(accent))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2, y: c.y - 2, width: 4, height: 4)), with: .color(bg))
            }
        }
        .frame(width: 174, height: 174)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1.1))
        .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 10)
    }

    private var decoupledHUD: some View {
        let isActive = state.kpm > 0
        return VStack(alignment: .leading, spacing: 8) {
            if let keyLabel = state.keystrokeLabel, state.keystrokeOpacity > 0.01 {
                HStack(spacing: 5) {
                    Text(keyLabel)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.97, green: 0.97, blue: 0.98))
                    if state.keystrokeRepeat > 1 {
                        Text("×\(state.keystrokeRepeat)")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.58, blue: 0.0))
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(Capsule(style: .continuous).fill(Color(red: 0.04, green: 0.04, blue: 0.05)))
                .overlay(Capsule(style: .continuous).strokeBorder(Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.55), lineWidth: 1.0))
                .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 5)
                .opacity(state.keystrokeOpacity)
                .scaleEffect(0.95 + 0.05 * state.keystrokeOpacity)
            } else {
                Color.clear.frame(width: 1, height: 32)
            }

            HStack(spacing: 7) {
                Circle()
                    .fill(isActive ? Color(red: 1.0, green: 0.58, blue: 0.0) : Color.white.opacity(0.28))
                    .frame(width: 6, height: 6)
                HStack(spacing: 5) {
                    Text("\(state.kpm)")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(isActive ? Color(red: 0.97, green: 0.97, blue: 0.98) : Color.white.opacity(0.65))
                    Text("KPM")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.38))
                    Text("·")
                        .foregroundStyle(Color.white.opacity(0.28))
                    Text("\(state.wpm)")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(isActive ? Color(red: 0.97, green: 0.97, blue: 0.98) : Color.white.opacity(0.65))
                    Text("WPM")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.38))
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(Capsule(style: .continuous).fill(Color(red: 0.04, green: 0.04, blue: 0.05)))
            .overlay(Capsule(style: .continuous).strokeBorder(Color.white.opacity(0.15), lineWidth: 1.0))
            .shadow(color: .black.opacity(0.45), radius: 10, x: 0, y: 5)
        }
    }
}

_ = NSApplication.shared
MainActor.assumeIsolated {
    let framesDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/ohmyclock_demo_frames"
    let fm = FileManager.default
    try? fm.removeItem(atPath: framesDir)
    try! fm.createDirectory(atPath: framesDir, withIntermediateDirectories: true)

    let fps = 18
    let totalSeconds = 6.0
    let totalFrames = Int(totalSeconds * Double(fps))

    for idx in 0..<totalFrames {
        let t = Double(idx) / Double(fps)
        let renderer = ImageRenderer(content: DemoFrameView(state: DemoSceneState(time: t)))
        renderer.scale = 1.0
        renderer.proposedSize = ProposedViewSize(width: 960, height: 540)
        guard let cg = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            fputs("Frame \(idx) render failed\n", stderr)
            exit(1)
        }
        let path = String(format: "%@/frame_%04d.png", framesDir, idx)
        try! data.write(to: URL(fileURLWithPath: path))
    }
    print("Rendered \(totalFrames) frames to \(framesDir)")
}

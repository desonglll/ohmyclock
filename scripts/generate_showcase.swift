#!/usr/bin/env swift
import AppKit
import SwiftUI

/// Renders a crisp 1600x920 Retina showcase banner featuring ohmyclock's real visual design:
/// StandBy Digital, Circular Analog (Classic + Night Red), and the decoupled KeyCastr + KPM/WPM HUD.
struct ShowcaseBannerView: View {
    var body: some View {
        ZStack {
            // Sleek macOS Sequoia/Tahoe-inspired deep studio gradient backdrop
            LinearGradient(
                colors: [
                    Color(red: 0.055, green: 0.062, blue: 0.088),
                    Color(red: 0.032, green: 0.036, blue: 0.052),
                    Color(red: 0.018, green: 0.020, blue: 0.028)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Soft subtle ambient studio spotlights
            RadialGradient(
                colors: [Color(red: 1.0, green: 0.56, blue: 0.04).opacity(0.11), .clear],
                center: UnitPoint(x: 0.24, y: 0.30),
                startRadius: 20,
                endRadius: 420
            )
            RadialGradient(
                colors: [Color(red: 0.96, green: 0.20, blue: 0.16).opacity(0.11), .clear],
                center: UnitPoint(x: 0.78, y: 0.65),
                startRadius: 20,
                endRadius: 420
            )

            VStack(spacing: 42) {
                // Header caption
                VStack(spacing: 8) {
                    Text("ohmyclock")
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.95))
                    Text("iPhone StandBy-inspired floating clock for macOS  ·  Zero distractions, pure focus")
                        .font(.system(size: 18, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.54))
                }

                // Main showcase stage: 3 clock styles + decoupled HUD
                HStack(spacing: 44) {
                    // 1. Classic Digital with Date & Weekday + Seconds
                    VStack(spacing: 14) {
                        digitalCard(
                            timeHour: "09",
                            timeMin: "41",
                            timeSec: "36",
                            meta: "Dec 15 · Tue",
                            bg: Color(red: 0.04, green: 0.04, blue: 0.05),
                            ink: Color(red: 0.97, green: 0.97, blue: 0.98),
                            accent: Color(red: 1.0, green: 0.58, blue: 0.0),
                            border: Color.white.opacity(0.16),
                            glow: Color.white.opacity(0.06)
                        )
                        Text("StandBy Classic · Digital")
                            .font(.system(size: 13.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.50))
                    }

                    // 2. Classic Circular Analog
                    VStack(spacing: 14) {
                        analogCard(
                            bg: Color(red: 0.04, green: 0.04, blue: 0.05),
                            ink: Color(red: 0.97, green: 0.97, blue: 0.98),
                            secondary: Color.white.opacity(0.38),
                            accent: Color(red: 1.0, green: 0.58, blue: 0.0),
                            border: Color.white.opacity(0.16),
                            dateLabel: "12/15 TUE"
                        )
                        Text("Circular Analog · True Circle")
                            .font(.system(size: 13.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.50))
                    }

                    // 3. Night Mode Red Digital
                    VStack(spacing: 14) {
                        digitalCard(
                            timeHour: "22",
                            timeMin: "15",
                            timeSec: nil,
                            meta: nil,
                            bg: Color(red: 0.03, green: 0.01, blue: 0.01),
                            ink: Color(red: 1.0, green: 0.23, blue: 0.19),
                            accent: Color(red: 1.0, green: 0.32, blue: 0.24),
                            border: Color(red: 1.0, green: 0.24, blue: 0.20).opacity(0.28),
                            glow: Color(red: 0.95, green: 0.16, blue: 0.14).opacity(0.16)
                        )
                        Text("Night Red · Pure Time")
                            .font(.system(size: 13.5, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.50))
                    }
                }

                // Decoupled Floating KeyCastr & Typing KPM/WPM HUD
                VStack(spacing: 14) {
                    HStack(spacing: 18) {
                        // KeyCastr shortcut pill
                        HStack(spacing: 6) {
                            Text("⇧⌘P")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(red: 0.97, green: 0.97, blue: 0.98))
                            Text("×2")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(Color(red: 1.0, green: 0.58, blue: 0.0))
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Capsule(style: .continuous).fill(Color(red: 0.04, green: 0.04, blue: 0.05)))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(Color(red: 1.0, green: 0.58, blue: 0.0).opacity(0.55), lineWidth: 1.2)
                        )
                        .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 6)

                        // Independent KPM/WPM pill
                        HStack(spacing: 9) {
                            Circle()
                                .fill(Color(red: 1.0, green: 0.58, blue: 0.0))
                                .frame(width: 7, height: 7)
                            HStack(spacing: 6) {
                                Text("168")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(Color(red: 0.97, green: 0.97, blue: 0.98))
                                Text("KPM")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.42))
                                Text("·")
                                    .foregroundStyle(Color.white.opacity(0.32))
                                Text("34")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(Color(red: 0.97, green: 0.97, blue: 0.98))
                                Text("WPM")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.42))
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Capsule(style: .continuous).fill(Color(red: 0.04, green: 0.04, blue: 0.05)))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1.1)
                        )
                        .shadow(color: .black.opacity(0.45), radius: 14, x: 0, y: 6)
                    }

                    Text("Decoupled Floating KeyCastr & Live KPM/WPM HUD  ·  100% Transparent Corners  ·  Auto-Fades When Idle")
                        .font(.system(size: 13.5, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.46))
                }
            }
            .padding(54)
        }
        .frame(width: 1440, height: 760)
    }

    private func digitalCard(
        timeHour: String,
        timeMin: String,
        timeSec: String?,
        meta: String?,
        bg: Color,
        ink: Color,
        accent: Color,
        border: Color,
        glow: Color
    ) -> some View {
        let width: CGFloat = timeSec != nil ? 330 : 270
        let height: CGFloat = meta != nil ? 150 : 128

        return ZStack {
            bg
            RadialGradient(colors: [glow, .clear], center: .center, startRadius: 6, endRadius: 190)

            VStack(spacing: meta != nil ? 4 : 0) {
                if let meta {
                    Text(meta)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .tracking(0.5)
                        .foregroundStyle(ink.opacity(0.68))
                }

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(timeHour)
                    Text(":")
                        .foregroundStyle(accent.opacity(0.92))
                        .offset(y: -4)
                    Text(timeMin)
                    if let timeSec {
                        Text(":")
                            .foregroundStyle(accent.opacity(0.92))
                            .offset(y: -4)
                        Text(timeSec)
                            .foregroundStyle(accent.opacity(0.95))
                    }
                }
                .font(.system(size: timeSec != nil ? 58 : 74, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(ink)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .strokeBorder(border, lineWidth: 1.4)
        )
        .shadow(color: .black.opacity(0.55), radius: 24, x: 0, y: 14)
    }

    private func analogCard(
        bg: Color,
        ink: Color,
        secondary: Color,
        accent: Color,
        border: Color,
        dateLabel: String
    ) -> some View {
        ZStack {
            bg
            RadialGradient(colors: [Color.white.opacity(0.055), .clear], center: .center, startRadius: 4, endRadius: 120)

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
                    let lw = isCard ? 3.5 : (isHr ? 2.6 : 1.3)
                    var p = Path()
                    p.move(to: CGPoint(x: c.x + CGFloat(cos(a)) * (outerR - len), y: c.y + CGFloat(sin(a)) * (outerR - len)))
                    p.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * outerR, y: c.y + CGFloat(sin(a)) * outerR))
                    ctx.stroke(p, with: .color(isCard ? ink : (isHr ? ink.opacity(0.78) : secondary.opacity(0.7))), style: StrokeStyle(lineWidth: lw, lineCap: .round))
                }

                for (lbl, ang) in [("12", -.pi / 2.0), ("3", 0.0), ("6", .pi / 2.0), ("9", .pi)] {
                    let pos = CGPoint(x: c.x + CGFloat(cos(ang)) * r * 0.66, y: c.y + CGFloat(sin(ang)) * r * 0.66)
                    ctx.draw(ctx.resolve(Text(lbl).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(ink.opacity(0.92))), at: pos, anchor: .center)
                }

                // Date pill
                let compCenter = CGPoint(x: c.x, y: c.y + r * 0.33)
                let resolved = ctx.resolve(Text(dateLabel).font(.system(size: 13.5, weight: .semibold, design: .rounded)).foregroundStyle(ink.opacity(0.78)))
                let ts = resolved.measure(in: size)
                let pr = CGRect(x: compCenter.x - ts.width * 0.5 - 8, y: compCenter.y - ts.height * 0.5 - 3, width: ts.width + 16, height: ts.height + 6)
                ctx.fill(Path(roundedRect: pr, cornerRadius: pr.height * 0.5), with: .color(secondary.opacity(0.24)))
                ctx.draw(resolved, at: compCenter, anchor: .center)

                // Hands (10:09:36)
                func hand(deg: Double, len: CGFloat, w: CGFloat) {
                    let a = (deg - 90) * .pi / 180
                    let s = CGPoint(x: c.x + CGFloat(cos(a)) * r * 0.12, y: c.y + CGFloat(sin(a)) * r * 0.12)
                    let e = CGPoint(x: c.x + CGFloat(cos(a)) * len, y: c.y + CGFloat(sin(a)) * len)
                    var n = Path(); n.move(to: c); n.addLine(to: s)
                    ctx.stroke(n, with: .color(ink), style: StrokeStyle(lineWidth: w * 0.55, lineCap: .round))
                    var b = Path(); b.move(to: s); b.addLine(to: e)
                    ctx.stroke(b, with: .color(ink), style: StrokeStyle(lineWidth: w, lineCap: .round))
                }
                hand(deg: 304.5, len: r * 0.47, w: 7.0)
                hand(deg: 54.0, len: r * 0.72, w: 5.5)

                let sa = (216.0 - 90.0) * .pi / 180.0
                var sp = Path()
                sp.move(to: CGPoint(x: c.x - CGFloat(cos(sa)) * r * 0.17, y: c.y - CGFloat(sin(sa)) * r * 0.17))
                sp.addLine(to: CGPoint(x: c.x + CGFloat(cos(sa)) * r * 0.80, y: c.y + CGFloat(sin(sa)) * r * 0.80))
                ctx.stroke(sp, with: .color(accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(accent))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2.5, y: c.y - 2.5, width: 5, height: 5)), with: .color(bg))
            }
        }
        .frame(width: 220, height: 220)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(border, lineWidth: 1.4))
        .shadow(color: .black.opacity(0.55), radius: 24, x: 0, y: 14)
    }
}

_ = NSApplication.shared
MainActor.assumeIsolated {
    let outPath = CommandLine.arguments.count > 1
        ? CommandLine.arguments[1]
        : FileManager.default.currentDirectoryPath + "/Assets/preview-showcase.png"

    let renderer = ImageRenderer(content: ShowcaseBannerView())
    renderer.scale = 2.0
    renderer.proposedSize = ProposedViewSize(width: 1440, height: 760)
    guard let cg = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
        fputs("Failed to render showcase\n", stderr)
        exit(1)
    }
    try! data.write(to: URL(fileURLWithPath: outPath))
    print("Generated: \(outPath)")
}

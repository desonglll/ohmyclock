#!/usr/bin/env swift
import AppKit
import SwiftUI

struct OhMyClockIconArtwork: View {
    var body: some View {
        ZStack {
            // 1024x1024 transparent canvas per Apple macOS App Icon HIG
            Color.clear

            // 824x824 continuous Apple macOS squircle with subtle natural drop shadow
            ZStack {
                // Base space-black anodized casing gradient
                LinearGradient(
                    colors: [
                        Color(red: 0.175, green: 0.182, blue: 0.202),
                        Color(red: 0.085, green: 0.088, blue: 0.100),
                        Color(red: 0.035, green: 0.037, blue: 0.044)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Subtle sapphire top-glass sheen
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.11),
                        Color.white.opacity(0.025),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: UnitPoint(x: 0.5, y: 0.48)
                )

                // Subtle outer bezel ring inside the squircle
                RoundedRectangle(cornerRadius: 185, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.32),
                                Color.white.opacity(0.08),
                                Color.white.opacity(0.03),
                                Color.white.opacity(0.12)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 4.0
                    )

                // Recessed OLED StandBy Circular Watch Dial
                Canvas { context, size in
                    drawWatchDial(in: &context, size: size)
                }
                .frame(width: 716, height: 716)
            }
            .frame(width: 824, height: 824)
            .clipShape(RoundedRectangle(cornerRadius: 185, style: .continuous))
            .shadow(color: Color.black.opacity(0.36), radius: 22, x: 0, y: 14)
        }
        .frame(width: 1024, height: 1024)
    }

    private func drawWatchDial(in context: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
        let dialRadius = size.width * 0.475

        // Outer metallic chamfer ring around the circular dial
        let chamferRect = CGRect(
            x: center.x - dialRadius - 8,
            y: center.y - dialRadius - 8,
            width: (dialRadius + 8) * 2,
            height: (dialRadius + 8) * 2
        )
        context.fill(
            Path(ellipseIn: chamferRect),
            with: .linearGradient(
                Gradient(colors: [
                    Color.black.opacity(0.75),
                    Color.white.opacity(0.13)
                ]),
                startPoint: CGPoint(x: center.x, y: chamferRect.minY),
                endPoint: CGPoint(x: center.x, y: chamferRect.maxY)
            )
        )

        // Deep OLED dial surface
        let dialRect = CGRect(
            x: center.x - dialRadius,
            y: center.y - dialRadius,
            width: dialRadius * 2,
            height: dialRadius * 2
        )
        context.fill(
            Path(ellipseIn: dialRect),
            with: .radialGradient(
                Gradient(colors: [
                    Color(red: 0.085, green: 0.088, blue: 0.102),
                    Color(red: 0.032, green: 0.033, blue: 0.040),
                    Color(red: 0.015, green: 0.016, blue: 0.020)
                ]),
                center: center,
                startRadius: 12,
                endRadius: dialRadius
            )
        )

        // Subtle inner rim highlight
        context.stroke(
            Path(ellipseIn: dialRect.insetBy(dx: 1.5, dy: 1.5)),
            with: .color(Color.white.opacity(0.12)),
            style: StrokeStyle(lineWidth: 2.5)
        )

        // 60 Precision Watch Ticks
        let outerTickRadius = dialRadius * 0.895
        for tick in 0..<60 {
            let angle = Double(tick) * 6.0 * .pi / 180.0 - .pi / 2.0
            let isCardinal = tick % 15 == 0
            let isHour = tick % 5 == 0

            let length: CGFloat = if isCardinal {
                dialRadius * 0.125
            } else if isHour {
                dialRadius * 0.095
            } else {
                dialRadius * 0.046
            }

            let lineWidth: CGFloat = if isCardinal {
                12.5
            } else if isHour {
                9.5
            } else {
                4.2
            }

            let innerTickRadius = outerTickRadius - length
            let p1 = CGPoint(
                x: center.x + CGFloat(cos(angle)) * innerTickRadius,
                y: center.y + CGFloat(sin(angle)) * innerTickRadius
            )
            let p2 = CGPoint(
                x: center.x + CGFloat(cos(angle)) * outerTickRadius,
                y: center.y + CGFloat(sin(angle)) * outerTickRadius
            )

            var tickPath = Path()
            tickPath.move(to: p1)
            tickPath.addLine(to: p2)

            let color: Color = if isCardinal {
                Color(red: 0.97, green: 0.97, blue: 0.99)
            } else if isHour {
                Color(red: 0.93, green: 0.94, blue: 0.96).opacity(0.84)
            } else {
                Color.white.opacity(0.30)
            }

            context.stroke(
                tickPath,
                with: .color(color),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
        }

        // Crisp Apple SF Rounded cardinal numerals (12, 3, 6, 9)
        let numeralRadius = dialRadius * 0.645
        let cardinals: [(String, Double)] = [
            ("12", -.pi / 2.0),
            ("3", 0.0),
            ("6", .pi / 2.0),
            ("9", .pi)
        ]
        for (label, angle) in cardinals {
            let pos = CGPoint(
                x: center.x + CGFloat(cos(angle)) * numeralRadius,
                y: center.y + CGFloat(sin(angle)) * numeralRadius
            )
            let text = Text(label)
                .font(.system(size: 62, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.95, green: 0.96, blue: 0.98).opacity(0.92))
            context.draw(context.resolve(text), at: pos, anchor: .center)
        }

        // Apple Watch signature 10:09:36 pose — balanced, unobstructed 3-way geometry
        let hourAngle = (304.5 - 90.0) * .pi / 180.0   // 10:09
        let minuteAngle = (54.0 - 90.0) * .pi / 180.0  // :09
        let secondAngle = (216.0 - 90.0) * .pi / 180.0 // :36

        // Hour hand
        drawSculptedHand(
            in: &context,
            center: center,
            angle: hourAngle,
            length: dialRadius * 0.48,
            stemLength: dialRadius * 0.125,
            width: 24.0,
            color: Color(red: 0.97, green: 0.97, blue: 0.99)
        )

        // Minute hand
        drawSculptedHand(
            in: &context,
            center: center,
            angle: minuteAngle,
            length: dialRadius * 0.72,
            stemLength: dialRadius * 0.13,
            width: 19.5,
            color: Color(red: 0.97, green: 0.97, blue: 0.99)
        )

        // Signature StandBy Orange second hand with counterweight tail
        let cosS = CGFloat(cos(secondAngle))
        let sinS = CGFloat(sin(secondAngle))
        let secTail = CGPoint(x: center.x - cosS * (dialRadius * 0.19), y: center.y - sinS * (dialRadius * 0.19))
        let secTip = CGPoint(x: center.x + cosS * (dialRadius * 0.805), y: center.y + sinS * (dialRadius * 0.805))

        var secContext = context
        secContext.addFilter(.shadow(color: Color(red: 1.0, green: 0.45, blue: 0.0).opacity(0.35), radius: 10, x: 0, y: 4))
        var secPath = Path()
        secPath.move(to: secTail)
        secPath.addLine(to: secTip)
        secContext.stroke(
            secPath,
            with: .color(Color(red: 1.0, green: 0.56, blue: 0.04)),
            style: StrokeStyle(lineWidth: 8.5, lineCap: .round)
        )

        // Multi-layer Precision Center Pinion
        let outerHubR: CGFloat = 22.0
        let midHubR: CGFloat = 15.0
        let coreHoleR: CGFloat = 6.5

        context.fill(
            Path(ellipseIn: CGRect(x: center.x - outerHubR, y: center.y - outerHubR, width: outerHubR * 2, height: outerHubR * 2)),
            with: .color(Color(red: 0.97, green: 0.97, blue: 0.99))
        )
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - midHubR, y: center.y - midHubR, width: midHubR * 2, height: midHubR * 2)),
            with: .color(Color(red: 1.0, green: 0.56, blue: 0.04))
        )
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - coreHoleR, y: center.y - coreHoleR, width: coreHoleR * 2, height: coreHoleR * 2)),
            with: .color(Color(red: 0.04, green: 0.04, blue: 0.05))
        )
    }

    private func drawSculptedHand(
        in context: inout GraphicsContext,
        center: CGPoint,
        angle: Double,
        length: CGFloat,
        stemLength: CGFloat,
        width: CGFloat,
        color: Color
    ) {
        let cosA = CGFloat(cos(angle))
        let sinA = CGFloat(sin(angle))
        let stemEnd = CGPoint(x: center.x + cosA * stemLength, y: center.y + sinA * stemLength)
        let tip = CGPoint(x: center.x + cosA * length, y: center.y + sinA * length)

        var neckPath = Path()
        neckPath.move(to: center)
        neckPath.addLine(to: stemEnd)
        context.stroke(
            neckPath,
            with: .color(color),
            style: StrokeStyle(lineWidth: width * 0.52, lineCap: .round)
        )

        var bladeContext = context
        bladeContext.addFilter(.shadow(color: .black.opacity(0.55), radius: 12, x: 0, y: 7))

        var bladePath = Path()
        bladePath.move(to: stemEnd)
        bladePath.addLine(to: tip)
        bladeContext.stroke(
            bladePath,
            with: .color(color),
            style: StrokeStyle(lineWidth: width, lineCap: .round)
        )
    }
}

@MainActor
func generateIcon() throws {
    let args = CommandLine.arguments
    let outputDir = args.count > 1 ? args[1] : FileManager.default.currentDirectoryPath + "/Assets"
    let fm = FileManager.default
    try fm.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

    let renderer = ImageRenderer(content: OhMyClockIconArtwork())
    renderer.scale = 1.0
    renderer.proposedSize = ProposedViewSize(width: 1024, height: 1024)

    guard let cgImage = renderer.cgImage else {
        fputs("Failed to render CGImage\n", stderr)
        exit(1)
    }

    let masterPNGPath = "\(outputDir)/AppIcon-1024.png"
    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fputs("Failed to encode PNG\n", stderr)
        exit(1)
    }
    try pngData.write(to: URL(fileURLWithPath: masterPNGPath))

    // Generate complete macOS .iconset
    let iconsetPath = "\(outputDir)/AppIcon.iconset"
    try? fm.removeItem(atPath: iconsetPath)
    try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

    let sizes: [(String, Int)] = [
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024)
    ]

    for (filename, pixelSize) in sizes {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixelSize,
            height: pixelSize,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { continue }

        ctx.interpolationQuality = .high
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
        guard let scaledCG = ctx.makeImage() else { continue }
        let scaledRep = NSBitmapImageRep(cgImage: scaledCG)
        if let data = scaledRep.representation(using: .png, properties: [:]) {
            try data.write(to: URL(fileURLWithPath: "\(iconsetPath)/\(filename)"))
        }
    }

    // Compile .icns via native macOS iconutil
    let icnsPath = "\(outputDir)/AppIcon.icns"
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    process.arguments = ["-c", "icns", iconsetPath, "-o", icnsPath]
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        fputs("iconutil failed with status \(process.terminationStatus)\n", stderr)
        exit(1)
    }

    try? fm.removeItem(atPath: iconsetPath)
    print("Generated: \(masterPNGPath)")
    print("Generated: \(icnsPath)")
}

// Boot minimal AppKit context so SwiftUI ImageRenderer can render SF Rounded typography crisply
_ = NSApplication.shared
try MainActor.assumeIsolated {
    try generateIcon()
}

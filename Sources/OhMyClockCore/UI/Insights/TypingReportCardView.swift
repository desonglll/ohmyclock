import AppKit
import SwiftUI

/// High-resolution Apple-style shareable obsidian Typing Report Card rendered via SwiftUI `ImageRenderer`.
public struct TypingReportCardView: View {
    public let summary: TypingInsightsSummary
    public let dateTitle: String
    public let customKeymap: CustomKeymapConfig?

    public init(summary: TypingInsightsSummary, dateTitle: String, customKeymap: CustomKeymapConfig? = nil) {
        self.summary = summary
        self.dateTitle = dateTitle
        self.customKeymap = customKeymap
    }

    public var body: some View {
        let maxHits = max(1, summary.allKeyReports.values.map(\.hitCount).max() ?? 1)

        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.055, green: 0.060, blue: 0.082),
                    Color(red: 0.025, green: 0.027, blue: 0.036)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [Color(red: 1.0, green: 0.56, blue: 0.04).opacity(0.14), .clear],
                center: UnitPoint(x: 0.85, y: 0.18),
                startRadius: 20,
                endRadius: 380
            )

            VStack(alignment: .leading, spacing: 22) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ohmyclock · Typing Report")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color(red: 1.0, green: 0.58, blue: 0.0))
                        Text(dateTitle)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Text("\(summary.layout.shortName) · macOS")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.65))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                }

                // Core 4 metrics
                HStack(spacing: 16) {
                    statBlock("Keystrokes", "\(summary.totalKeystrokes)", "Accuracy \(String(format: "%.1f%%", summary.estimatedAccuracy * 100))")
                    statBlock("Peak Speed", "\(summary.peakKPM) KPM", "Avg \(summary.averageKPM) KPM · \(summary.averageWPM) WPM")
                    statBlock(
                        "Strongest Key",
                        summary.strongestKey?.displayLabel ?? "--",
                        summary.strongestKey?.filteredLatencyMs.map { "\(Int(round($0))) ms latency" } ?? "Warming up"
                    )
                    statBlock(
                        "Keys Active",
                        "\(summary.activeLetterCount)/26",
                        "L \(Int(round(summary.leftHandShare * 100)))% · R \(Int(round(summary.rightHandShare * 100)))%"
                    )
                }

                // Compact layout-accurate letter heatmap strip
                let layoutRows = MacKeyboardLayout.rows(for: summary.layout, customConfig: customKeymap)
                VStack(spacing: 5) {
                    ForEach([1, 2, 3], id: \.self) { rowIndex in
                        let row = layoutRows[rowIndex].filter(\.isLetter)
                        HStack(spacing: 6) {
                            ForEach(row) { spec in
                                let hits = summary.allKeyReports[spec.id]?.hitCount ?? 0
                                let ratio = hits > 0 ? pow(Double(hits) / Double(maxHits), 0.55) : 0
                                Text(spec.displayLabel)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(hits > 0 ? .white : .white.opacity(0.32))
                                    .frame(width: 44, height: 34)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(
                                                hits > 0
                                                    ? Color(red: 0.24 + 0.76 * ratio, green: 0.16 + 0.38 * ratio, blue: 0.08 * (1 - ratio))
                                                    : Color.white.opacity(0.06)
                                            )
                                    )
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black.opacity(0.32))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                )

                // Footer: Top words + brand signature
                HStack {
                    if !summary.topWords.isEmpty {
                        HStack(spacing: 6) {
                            Text("Top Words:")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.5))
                            ForEach(summary.topWords.prefix(5), id: \.word) { item in
                                Text("\(item.word) (\(item.count))")
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.85))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Color.white.opacity(0.08)))
                            }
                        }
                    }
                    Spacer()
                    Text("github.com/desonglll/ohmyclock")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.42))
                }
            }
            .padding(32)
        }
        .frame(width: 820, height: 470)
    }

    private func statBlock(_ label: String, _ value: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.52))
            Text(value)
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(detail)
                .font(.system(size: 10.5))
                .foregroundStyle(.white.opacity(0.48))
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.055))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.white.opacity(0.09), lineWidth: 0.8))
        )
    }
}

/// Renders `TypingReportCardView` into Retina PNG bytes using native SwiftUI `ImageRenderer`.
public enum TypingReportCardRenderer {
    @MainActor
    public static func renderPNGData(
        summary: TypingInsightsSummary,
        dateTitle: String,
        customKeymap: CustomKeymapConfig? = nil
    ) -> Data? {
        let renderer = ImageRenderer(
            content: TypingReportCardView(summary: summary, dateTitle: dateTitle, customKeymap: customKeymap)
        )
        renderer.scale = 2.0
        renderer.proposedSize = ProposedViewSize(width: 820, height: 470)
        guard let cgImage = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:])
    }
}

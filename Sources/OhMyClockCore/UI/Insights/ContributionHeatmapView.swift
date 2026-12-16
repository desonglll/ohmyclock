import SwiftUI

/// Single day cell in the 365-day GitHub-style contribution heatmap.
public struct ContributionDayCell: Identifiable, Equatable, Sendable {
    public var id: String { dateKey }
    public let dateKey: String
    public let keystrokes: Int
    /// Intensity level `0...4` (0 = none, 1 = light, 2 = medium, 3 = high, 4 = peak).
    public let level: Int

    public init(dateKey: String, keystrokes: Int, level: Int) {
        self.dateKey = dateKey
        self.keystrokes = keystrokes
        self.level = level
    }
}

/// Pure, unit-testable builder for the 53-week × 7-day typing contribution calendar.
public enum ContributionHeatmapBuilder {
    public static func build(
        days: [String: DailyTypingRecord],
        endingAt endDate: Date = Date(),
        totalDays: Int = 364,
        calendar: Calendar = .current
    ) -> [[ContributionDayCell]] {
        let clampedTotal = max(7, totalDays)
        let maxCount = max(1, days.values.map(\.totalKeystrokes).max() ?? 1)

        var flat: [ContributionDayCell] = []
        flat.reserveCapacity(clampedTotal)

        for offset in stride(from: clampedTotal - 1, through: 0, by: -1) {
            let date = calendar.date(byAdding: .day, value: -offset, to: endDate) ?? endDate
            let key = TypingStatsArchive.dateKey(for: date, calendar: calendar)
            let count = days[key]?.totalKeystrokes ?? 0
            let level = intensityLevel(count: count, maxCount: maxCount)
            flat.append(ContributionDayCell(dateKey: key, keystrokes: count, level: level))
        }

        // Chunk into 7-day columns (weeks)
        var weeks: [[ContributionDayCell]] = []
        var idx = 0
        while idx < flat.count {
            let end = min(idx + 7, flat.count)
            weeks.append(Array(flat[idx..<end]))
            idx = end
        }
        return weeks
    }

    public static func intensityLevel(count: Int, maxCount: Int) -> Int {
        guard count > 0, maxCount > 0 else { return 0 }
        let ratio = Double(count) / Double(maxCount)
        if ratio >= 0.75 { return 4 }
        if ratio >= 0.45 { return 3 }
        if ratio >= 0.20 { return 2 }
        return 1
    }
}

/// GitHub-style 365-day typing activity contribution grid.
public struct ContributionHeatmapView: View {
    public let archive: TypingStatsArchive
    @State private var hoveredCell: ContributionDayCell?

    public init(archive: TypingStatsArchive) {
        self.archive = archive
    }

    public var body: some View {
        let weeks = ContributionHeatmapBuilder.build(days: archive.days)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.t("insights.heatmap.title"))
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                if let hoveredCell {
                    Text(L10n.tf("insights.heatmap.hover", hoveredCell.dateKey, hoveredCell.keystrokes))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                } else {
                    Text(L10n.tf("insights.heatmap.summary", archive.lifetime.activeDaysCount, archive.lifetime.longestStreakDays))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 3) {
                    ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                        VStack(spacing: 3) {
                            ForEach(week) { cell in
                                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                    .fill(cellColor(level: cell.level))
                                    .frame(width: 11, height: 11)
                                    .onHover { hovering in
                                        hoveredCell = hovering ? cell : nil
                                    }
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            HStack(spacing: 5) {
                Spacer()
                Text(L10n.t("insights.heatmap.less"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                ForEach(0...4, id: \.self) { level in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(cellColor(level: level))
                        .frame(width: 10, height: 10)
                }
                Text(L10n.t("insights.heatmap.more"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.8)
                )
        )
    }

    private func cellColor(level: Int) -> Color {
        switch level {
        case 0: return Color.primary.opacity(0.08)
        case 1: return Color.orange.opacity(0.28)
        case 2: return Color.orange.opacity(0.50)
        case 3: return Color.orange.opacity(0.75)
        default: return Color(red: 1.0, green: 0.56, blue: 0.04)
        }
    }
}

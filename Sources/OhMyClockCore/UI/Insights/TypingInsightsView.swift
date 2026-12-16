import Charts
import SwiftUI

private enum KeyboardLens: String, CaseIterable, Identifiable {
    case frequency
    case confidence
    case fingers

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .frequency: return L10n.t("insights.lens.frequency")
        case .confidence: return L10n.t("insights.lens.confidence")
        case .fingers: return L10n.t("insights.lens.fingers")
        }
    }
}

/// Native macOS Typing Insights & Visualization Dashboard inspired by keybr.com.
/// Projects all metrics onto the user's selected physical keyboard layout (QWERTY, Colemak-DH ANSI/Matrix, Colemak, Dvorak, Workman).
public struct TypingInsightsView: View {
    public let settings: ClockSettings
    public let metrics: TypingMetricsEngine
    public let onSelectKeyboardLayout: (KeyboardLayoutPreset) -> Void
    public let onOpenCustomKeymapEditor: () -> Void
    public let onRequestClearData: (ClearTypingDataScope) -> Void
    public let onExportJSON: () -> Void
    public let onExportCSV: () -> Void
    public let onImportData: () -> Void
    public let onCopyReportCard: (TypingInsightsSummary, String) -> Void
    public let onSaveReportCard: (TypingInsightsSummary, String) -> Void

    @State private var scope: TypingInsightsScope = .today
    @State private var lens: KeyboardLens = .frequency
    @State private var selectedKeyID: String?

    public init(
        settings: ClockSettings,
        metrics: TypingMetricsEngine,
        onSelectKeyboardLayout: @escaping (KeyboardLayoutPreset) -> Void,
        onOpenCustomKeymapEditor: @escaping () -> Void,
        onRequestClearData: @escaping (ClearTypingDataScope) -> Void,
        onExportJSON: @escaping () -> Void,
        onExportCSV: @escaping () -> Void,
        onImportData: @escaping () -> Void,
        onCopyReportCard: @escaping (TypingInsightsSummary, String) -> Void,
        onSaveReportCard: @escaping (TypingInsightsSummary, String) -> Void
    ) {
        self.settings = settings
        self.metrics = metrics
        self.onSelectKeyboardLayout = onSelectKeyboardLayout
        self.onOpenCustomKeymapEditor = onOpenCustomKeymapEditor
        self.onRequestClearData = onRequestClearData
        self.onExportJSON = onExportJSON
        self.onExportCSV = onExportCSV
        self.onImportData = onImportData
        self.onCopyReportCard = onCopyReportCard
        self.onSaveReportCard = onSaveReportCard
    }

    public var body: some View {
        let layout = settings.keyboardLayout
        let summary = metrics.makeInsights(scope: scope, layout: layout, customConfig: settings.customKeymap)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerBar(summary)
                kpiStrip(summary)
                keyboardSection(summary, layout: layout)
                layoutSimulatorCard(summary)
                ContributionHeatmapView(archive: metrics.archive)

                HStack(alignment: .top, spacing: 16) {
                    topWordsCard(summary)
                    typingProfileCard(summary)
                }

                HStack(alignment: .top, spacing: 16) {
                    hourlyRhythmCard(summary)
                    appsAndShortcutsCard(summary)
                }

                optimizationSection(summary)
            }
            .padding(20)
        }
        .frame(minWidth: 840, idealWidth: 920, minHeight: 660, idealHeight: 740)
        .background(Color(nsColor: .windowBackgroundColor))
        .id(settings.appLanguage)
    }

    // MARK: - Header

    private func headerBar(_ summary: TypingInsightsSummary) -> some View {
        let reportTitle = "\(scope.displayName) · \(TypingStatsArchive.dateKey(for: Date()))"
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.t("insights.header"))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text(L10n.t("insights.subtitle"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("", selection: $scope) {
                ForEach(TypingInsightsScope.allCases) { item in
                    Text(item.displayName).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 210)

            Menu {
                Button(L10n.t("action.shareReportCard")) {
                    onCopyReportCard(summary, reportTitle)
                }
                Button(L10n.t("action.saveReportCard")) {
                    onSaveReportCard(summary, reportTitle)
                }
                Divider()
                Button(L10n.t("action.exportJSON"), action: onExportJSON)
                Button(L10n.t("action.exportCSV"), action: onExportCSV)
                Divider()
                Button(L10n.t("action.importJSON"), action: onImportData)
                Divider()
                Button(L10n.t("clearData.scope.last24h"), role: .destructive) {
                    onRequestClearData(.last24Hours)
                }
                Button(L10n.t("clearData.scope.all"), role: .destructive) {
                    onRequestClearData(.allData)
                }
            } label: {
                Label(L10n.t("insights.menu.export"), systemImage: "square.and.arrow.up.on.square")
                    .font(.system(size: 12, weight: .medium))
            }
            .menuStyle(.borderedButton)
            .controlSize(.small)
        }
    }

    // MARK: - Top KPI Strip

    private func kpiStrip(_ summary: TypingInsightsSummary) -> some View {
        HStack(spacing: 12) {
            kpiCard(
                title: L10n.t("insights.kpi.keysAndTime"),
                primary: formatNumber(summary.totalKeystrokes),
                secondary: L10n.tf(
                    "insights.kpi.keysSub",
                    formatDuration(summary.activeSeconds),
                    String(format: "%.1f%%", summary.estimatedAccuracy * 100)
                ),
                accent: .orange
            )

            kpiCard(
                title: L10n.t("insights.kpi.speed"),
                primary: "\(summary.averageKPM) KPM",
                secondary: L10n.tf("insights.kpi.speedSub", summary.averageWPM, summary.peakKPM),
                accent: .blue
            )

            let strongestText = summary.strongestKey.map { key in
                let ms = key.filteredLatencyMs.map { "\(Int(round($0)))ms" } ?? ""
                return "\(key.displayLabel)  \(ms)"
            } ?? L10n.t("insights.kpi.warmingUp")
            let mostPressedText = summary.mostPressedKey.map {
                L10n.tf("insights.kpi.mostPressed", $0.displayLabel, $0.hitCount)
            } ?? L10n.t("insights.kpi.noData")

            kpiCard(
                title: L10n.t("insights.kpi.strongest"),
                primary: strongestText,
                secondary: mostPressedText,
                accent: .green
            )

            kpiCard(
                title: L10n.t("insights.kpi.coverage"),
                primary: L10n.tf("insights.kpi.coverageValue", summary.activeLetterCount, summary.totalLetterCount),
                secondary: L10n.tf(
                    "insights.kpi.coverageSub",
                    summary.activeKeyCount,
                    summary.focusSessionsCount,
                    summary.focusMinutes
                ),
                accent: .purple
            )
        }
    }

    private func kpiCard(title: String, primary: String, secondary: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(accent)
                    .frame(width: 6, height: 6)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(primary)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(secondary)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: - Interactive Multi-Layout Keyboard Heatmap

    private func keyboardSection(_ summary: TypingInsightsSummary, layout: KeyboardLayoutPreset) -> some View {
        let maxHits = max(1, summary.allKeyReports.values.map(\.hitCount).max() ?? 1)
        let inspectedReport: KeyProficiencyReport? = selectedKeyID.flatMap { summary.allKeyReports[$0] }
        let inspectedSpec: PhysicalKeySpec? = selectedKeyID.flatMap {
            MacKeyboardLayout.spec(for: $0, layout: layout, customConfig: settings.customKeymap)
        }
        let rows = MacKeyboardLayout.rows(for: layout, customConfig: settings.customKeymap)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("insights.keyboard.title"))
                        .font(.system(size: 14, weight: .semibold))
                    Text(L10n.t("insights.keyboard.subtitle"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Picker(L10n.t("menu.keyboardLayout"), selection: Binding(
                    get: { settings.keyboardLayout },
                    set: { onSelectKeyboardLayout($0) }
                )) {
                    ForEach(KeyboardLayoutPreset.allCases) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }
                .labelsHidden()
                .frame(width: 175)

                Button {
                    onOpenCustomKeymapEditor()
                } label: {
                    Image(systemName: "slider.horizontal.below.square.filled.and.square")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(L10n.t("keymap.editButton"))

                Picker("", selection: $lens) {
                    ForEach(KeyboardLens.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 248)
            }

            // Dynamic Physical Keyboard Rows (QWERTY / Colemak-DH / Matrix / Colemak / Dvorak / Workman)
            VStack(spacing: 5) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 5) {
                        ForEach(row) { spec in
                            let report = summary.allKeyReports[spec.id]
                            keycapView(
                                spec: spec,
                                report: report,
                                maxHits: maxHits,
                                isSelected: selectedKeyID == spec.id
                            )
                        }
                    }
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.28))
            )

            // Legend + Selected Key Inspector
            HStack(spacing: 12) {
                keyboardLegend

                Spacer()

                if let selectedKeyID {
                    let label = inspectedSpec?.displayLabel ?? selectedKeyID
                    let hits = inspectedReport?.hitCount ?? 0
                    let msText = inspectedReport?.filteredLatencyMs.map { "\(Int(round($0))) ms" } ?? "--"
                    let confText = inspectedReport?.confidence.map { "\(Int(round(min($0, 1.5) * 100)))%" } ?? "--"
                    let fingerText = inspectedSpec?.finger.displayName ?? L10n.t("insights.keyboard.other")

                    HStack(spacing: 8) {
                        Text(label)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 5).fill(Color.accentColor.opacity(0.22)))
                        Text(L10n.tf("insights.keyboard.inspector", hits, msText, confText, fingerText))
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(.primary.opacity(0.88))
                    }
                } else {
                    Text(L10n.t("insights.keyboard.hint"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(15)
        .background(cardBackground)
    }

    private func keycapView(
        spec: PhysicalKeySpec,
        report: KeyProficiencyReport?,
        maxHits: Int,
        isSelected: Bool
    ) -> some View {
        let hits = report?.hitCount ?? 0
        let fillColor = keycapColor(spec: spec, report: report, maxHits: maxHits)
        let unitWidth: CGFloat = 48.0
        let width = CGFloat(spec.widthUnits) * unitWidth + CGFloat(max(0, spec.widthUnits - 1.0)) * 4.0

        return Button {
            selectedKeyID = (selectedKeyID == spec.id) ? nil : spec.id
        } label: {
            VStack(spacing: 1.5) {
                Text(spec.displayLabel)
                    .font(.system(size: spec.displayLabel.count > 2 ? 10 : 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(hits > 0 || lens == .fingers ? Color.white : Color.white.opacity(0.42))
                    .lineLimit(1)

                if lens == .confidence, let conf = report?.confidence {
                    Text("\(Int(round(min(conf, 1.5) * 100)))%")
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.82))
                } else if hits > 0 {
                    Text(compactCount(hits))
                        .font(.system(size: 8.5, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.74))
                }
            }
            .frame(width: width, height: 42)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(fillColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.white : Color.white.opacity(hits > 0 ? 0.18 : 0.08),
                        lineWidth: isSelected ? 1.8 : 0.8
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func keycapColor(spec: PhysicalKeySpec, report: KeyProficiencyReport?, maxHits: Int) -> Color {
        switch lens {
        case .frequency:
            guard let hits = report?.hitCount, hits > 0 else {
                return Color(red: 0.14, green: 0.145, blue: 0.165)
            }
            let ratio = pow(Double(hits) / Double(maxHits), 0.55)
            return Color(
                red: 0.24 + 0.76 * ratio,
                green: 0.16 + 0.38 * ratio,
                blue: 0.10 * (1.0 - ratio)
            )

        case .confidence:
            guard let conf = report?.confidence else {
                return Color(red: 0.14, green: 0.145, blue: 0.165)
            }
            if conf >= 1.0 {
                return Color(red: 0.14, green: 0.62, blue: 0.38)
            } else if conf >= 0.65 {
                return Color(red: 0.78, green: 0.52, blue: 0.12)
            } else {
                return Color(red: 0.78, green: 0.24, blue: 0.22)
            }

        case .fingers:
            return fingerColor(spec.finger).opacity((report?.hitCount ?? 0) > 0 ? 0.82 : 0.34)
        }
    }

    private func fingerColor(_ finger: TypingFinger) -> Color {
        switch finger {
        case .leftPinky, .rightPinky: return Color(red: 0.78, green: 0.30, blue: 0.44)
        case .leftRing, .rightRing: return Color(red: 0.86, green: 0.50, blue: 0.18)
        case .leftMiddle, .rightMiddle: return Color(red: 0.22, green: 0.64, blue: 0.44)
        case .leftIndex: return Color(red: 0.20, green: 0.52, blue: 0.86)
        case .rightIndex: return Color(red: 0.46, green: 0.38, blue: 0.86)
        case .thumb: return Color(red: 0.42, green: 0.46, blue: 0.54)
        }
    }

    @ViewBuilder
    private var keyboardLegend: some View {
        HStack(spacing: 10) {
            switch lens {
            case .frequency:
                legendDot(Color(red: 0.14, green: 0.145, blue: 0.165), L10n.t("insights.legend.unused"))
                legendDot(Color(red: 0.62, green: 0.36, blue: 0.08), L10n.t("insights.legend.medium"))
                legendDot(Color(red: 1.0, green: 0.54, blue: 0.0), L10n.t("insights.legend.hot"))
            case .confidence:
                legendDot(Color(red: 0.14, green: 0.62, blue: 0.38), L10n.t("insights.legend.mastered"))
                legendDot(Color(red: 0.78, green: 0.52, blue: 0.12), L10n.t("insights.legend.learning"))
                legendDot(Color(red: 0.78, green: 0.24, blue: 0.22), L10n.t("insights.legend.weak"))
            case .fingers:
                legendDot(fingerColor(.leftPinky), L10n.t("finger.legend.pinky"))
                legendDot(fingerColor(.leftRing), L10n.t("finger.legend.ring"))
                legendDot(fingerColor(.leftMiddle), L10n.t("finger.legend.middle"))
                legendDot(fingerColor(.leftIndex), L10n.t("finger.legend.leftIndex"))
                legendDot(fingerColor(.rightIndex), L10n.t("finger.legend.rightIndex"))
                legendDot(fingerColor(.thumb), L10n.t("finger.legend.thumb"))
            }
        }
        .font(.system(size: 10.5))
        .foregroundStyle(.secondary)
    }

    private func legendDot(_ color: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2.5).fill(color).frame(width: 9, height: 9)
            Text(label)
        }
    }

    // MARK: - Multi-Layout "What-If" Ergonomic Simulator & SFB Bigrams

    private func layoutSimulatorCard(_ summary: TypingInsightsSummary) -> some View {
        let bestHome = summary.layoutComparisons.map(\.homeRowShare).max() ?? 0
        let bestSFB = summary.layoutComparisons.filter(\.hasBigramSamples).map(\.sfbShare).min()

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.t("insights.sim.title"))
                    .font(.system(size: 14, weight: .semibold))
                Text(L10n.t("insights.sim.subtitle"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            // Comparison table
            VStack(spacing: 5) {
                HStack(spacing: 8) {
                    Text(L10n.t("insights.sim.colLayout"))
                        .frame(width: 175, alignment: .leading)
                    Text(L10n.t("insights.sim.colHomeRow"))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(L10n.t("insights.sim.colBalance"))
                        .frame(width: 92, alignment: .center)
                    Text(L10n.t("insights.sim.colSFB"))
                        .frame(width: 74, alignment: .trailing)
                    Text(L10n.t("insights.sim.colAlternation"))
                        .frame(width: 82, alignment: .trailing)
                }
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)

                ForEach(summary.layoutComparisons) { item in
                    let isCurrent = item.layout == summary.layout
                    let isTopHome = summary.totalKeystrokes > 0 && abs(item.homeRowShare - bestHome) < 0.005
                    let isLowestSFB = item.hasBigramSamples && bestSFB.map { abs(item.sfbShare - $0) < 0.002 } == true

                    HStack(spacing: 8) {
                        HStack(spacing: 5) {
                            Text(item.layout.shortName)
                                .font(.system(size: 12, weight: isCurrent ? .bold : .medium))
                            if isCurrent {
                                Text(L10n.t("insights.sim.currentBadge"))
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(Color.orange))
                            }
                        }
                        .frame(width: 175, alignment: .leading)

                        // Home row percentage bar
                        HStack(spacing: 6) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.primary.opacity(0.08))
                                    Capsule()
                                        .fill(isTopHome ? Color.green.opacity(0.85) : Color.orange.opacity(0.75))
                                        .frame(width: max(4, geo.size.width * CGFloat(item.homeRowShare)))
                                }
                            }
                            .frame(height: 7)

                            Text("\(Int(round(item.homeRowShare * 100)))%")
                                .font(.system(size: 11, weight: isTopHome ? .bold : .medium, design: .monospaced))
                                .foregroundStyle(isTopHome ? .green : .primary)
                                .frame(width: 34, alignment: .trailing)
                        }
                        .frame(maxWidth: .infinity)

                        Text("\(Int(round(item.leftHandShare * 100))) / \(Int(round(item.rightHandShare * 100)))")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 92, alignment: .center)

                        Text(item.hasBigramSamples ? String(format: "%.1f%%", item.sfbShare * 100) : "--")
                            .font(.system(size: 11.5, weight: isLowestSFB ? .bold : .medium, design: .monospaced))
                            .foregroundStyle(isLowestSFB ? .green : .primary)
                            .frame(width: 74, alignment: .trailing)

                        Text(item.hasBigramSamples ? String(format: "%.1f%%", item.handAlternationShare * 100) : "--")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 82, alignment: .trailing)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isCurrent ? Color.orange.opacity(0.10) : Color.primary.opacity(0.03))
                    )
                }
            }

            Divider()

            // Same-Finger Bigram & Slowest Bigram Transitions strip
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(L10n.t("insights.sim.sfbTitle"))
                        .font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                    if summary.totalBigrams > 0 {
                        Text(
                            L10n.tf(
                                "insights.sim.sfbRate",
                                String(format: "%.1f%%", summary.sfbRatio * 100),
                                String(format: "%.1f%%", summary.handAlternationRatio * 100),
                                summary.totalBigrams
                            )
                        )
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                    }
                }

                if summary.slowestBigrams.isEmpty {
                    Text(L10n.t("insights.sim.needBigrams"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } else {
                    HStack(spacing: 8) {
                        ForEach(summary.slowestBigrams) { bg in
                            VStack(spacing: 3) {
                                HStack(spacing: 4) {
                                    Text(bg.displayLabel)
                                        .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                                    if bg.isSameFinger {
                                        Text(L10n.t("insights.sim.sfbBadge"))
                                            .font(.system(size: 8.5, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(Capsule().fill(Color.red.opacity(0.82)))
                                    }
                                }
                                Text("\(Int(round(bg.filteredLatencyMs))) ms · ×\(bg.count)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(bg.isSameFinger ? Color.red.opacity(0.09) : Color.primary.opacity(0.04))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(
                                                bg.isSameFinger ? Color.red.opacity(0.28) : Color.primary.opacity(0.08),
                                                lineWidth: 0.8
                                            )
                                    )
                            )
                        }
                    }
                }
            }
        }
        .padding(15)
        .background(cardBackground)
    }

    // MARK: - Top Words Card

    private func topWordsCard(_ summary: TypingInsightsSummary) -> some View {
        let maxWordCount = max(1, summary.topWords.first?.count ?? 1)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.t("insights.words.title"))
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("Top \(summary.topWords.count)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            if summary.topWords.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("insights.words.emptyTitle"))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(L10n.t("insights.words.emptyBody"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary.opacity(0.85))
                }
                .padding(.vertical, 24)
            } else {
                VStack(spacing: 7) {
                    ForEach(Array(summary.topWords.prefix(10).enumerated()), id: \.element.word) { idx, item in
                        HStack(spacing: 8) {
                            Text("\(idx + 1)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 18, alignment: .trailing)

                            Text(item.word)
                                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                .frame(width: 112, alignment: .leading)
                                .lineLimit(1)

                            GeometryReader { geo in
                                let ratio = CGFloat(item.count) / CGFloat(maxWordCount)
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.primary.opacity(0.07))
                                    Capsule()
                                        .fill(Color.orange.opacity(0.85))
                                        .frame(width: max(6, geo.size.width * ratio))
                                }
                            }
                            .frame(height: 8)

                            Text("\(item.count)")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 36, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: - Typing Profile & Finger Load Card

    private func typingProfileCard(_ summary: TypingInsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.t("insights.profile.title"))
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(summary.layout.shortName)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.orange.opacity(0.14)))
            }

            // Left vs Right hand balance bar
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(L10n.tf("insights.profile.leftHand", Int(round(summary.leftHandShare * 100))))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.blue)
                    Spacer()
                    Text(L10n.t("insights.profile.balance"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(L10n.tf("insights.profile.rightHand", Int(round(summary.rightHandShare * 100))))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.orange)
                }

                GeometryReader { geo in
                    HStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.blue.opacity(0.8))
                            .frame(width: max(4, geo.size.width * CGFloat(summary.leftHandShare)))
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.orange.opacity(0.85))
                    }
                }
                .frame(height: 9)
            }

            Divider()

            // Finger load bars
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("insights.profile.perFinger"))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)

                ForEach(summary.fingerLoads) { item in
                    HStack(spacing: 8) {
                        Text(item.finger.shortLabel)
                            .font(.system(size: 11, weight: .medium))
                            .frame(width: 44, alignment: .leading)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.07))
                                Capsule()
                                    .fill(fingerColor(item.finger).opacity(0.85))
                                    .frame(width: max(item.keystrokes > 0 ? 4 : 0, geo.size.width * CGFloat(min(1.0, item.share * 2.4))))
                            }
                        }
                        .frame(height: 7)

                        Text("\(Int(round(item.share * 100)))%")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .trailing)
                    }
                }
            }

            Divider()

            // Row distribution summary pills
            HStack(spacing: 6) {
                ForEach(summary.rowDistribution.prefix(4), id: \.row.id) { item in
                    VStack(spacing: 2) {
                        Text("\(Int(round(item.share * 100)))%")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        Text(item.row.shortName)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.05)))
                }
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: - 24h Rhythm Chart (Swift Charts)

    private func hourlyRhythmCard(_ summary: TypingInsightsSummary) -> some View {
        let chartPoints = (0..<24).map { hour in
            (hour: hour, count: hour < summary.hourlyKeystrokes.count ? summary.hourlyKeystrokes[hour] : 0)
        }

        return VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("insights.rhythm.title"))
                .font(.system(size: 14, weight: .semibold))

            Chart(chartPoints, id: \.hour) { point in
                BarMark(
                    x: .value(L10n.t("insights.rhythm.hourAxis"), point.hour),
                    y: .value(L10n.t("insights.rhythm.keysAxis"), point.count)
                )
                .foregroundStyle(Color.orange.gradient)
                .cornerRadius(3)
            }
            .chartXAxis {
                AxisMarks(values: [0, 4, 8, 12, 16, 20, 23]) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let h = value.as(Int.self) {
                            Text("\(h)h").font(.system(size: 10))
                        }
                    }
                }
            }
            .frame(height: 155)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: - Apps & Shortcuts Card

    private func appsAndShortcutsCard(_ summary: TypingInsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("insights.apps.title"))
                .font(.system(size: 14, weight: .semibold))

            if summary.topApps.isEmpty && summary.topShortcuts.isEmpty {
                Text(L10n.t("insights.apps.empty"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 20)
            } else {
                if !summary.topApps.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.t("insights.apps.byApp"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        ForEach(summary.topApps.prefix(4), id: \.bundleIdentifier) { app in
                            HStack {
                                Text(app.appName)
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                Spacer()
                                Text(L10n.tf("insights.apps.keysUnit", app.keystrokes))
                                    .font(.system(size: 11.5, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                if !summary.topShortcuts.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.t("insights.apps.topShortcuts"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], spacing: 6) {
                            ForEach(summary.topShortcuts.prefix(8), id: \.shortcut) { item in
                                HStack(spacing: 4) {
                                    Text(item.shortcut)
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    Spacer(minLength: 2)
                                    Text("\(item.count)")
                                        .font(.system(size: 10.5, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.06)))
                            }
                        }
                    }
                }
            }
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: - keybr-Inspired Improvement & Optimization Section

    private func optimizationSection(_ summary: TypingInsightsSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(L10n.t("insights.opt.title"), systemImage: "wand.and.stars")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text(L10n.t("insights.opt.target"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            if !summary.weakestKeys.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("insights.opt.bottleneck"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        ForEach(summary.weakestKeys) { key in
                            VStack(spacing: 3) {
                                Text(key.displayLabel)
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                Text(key.filteredLatencyMs.map { "\(Int(round($0))) ms" } ?? "--")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.orange)
                                Text(key.finger?.shortLabel ?? "")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.orange.opacity(0.10))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(Color.orange.opacity(0.28), lineWidth: 0.8)
                                    )
                            )
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(summary.focusRecommendations.enumerated()), id: \.offset) { _, tip in
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.orange)
                            .padding(.top, 2)
                        Text(tip)
                            .font(.system(size: 12))
                            .foregroundStyle(.primary.opacity(0.88))
                    }
                }
            }

            if !summary.practiceWords.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("insights.opt.warmupWords"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 6) {
                        ForEach(summary.practiceWords, id: \.self) { word in
                            Text(word)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.primary.opacity(0.07)))
                        }
                    }
                }
            }

            MicroPracticeView(practiceWords: summary.practiceWords)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // MARK: - Formatting Helpers

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color(nsColor: .controlBackgroundColor))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.8)
            )
    }

    private func formatNumber(_ value: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private func compactCount(_ value: Int) -> String {
        if value >= 1000 {
            return String(format: "%.1fk", Double(value) / 1000.0)
        }
        return "\(value)"
    }

    private func formatDuration(_ seconds: Int) -> String {
        if seconds < 60 { return L10n.tf("insights.duration.seconds", seconds) }
        let mins = seconds / 60
        if mins < 60 { return L10n.tf("insights.duration.minutes", mins) }
        let hours = mins / 60
        let remMins = mins % 60
        return L10n.tf("insights.duration.hoursMinutes", hours, remMins)
    }
}

import Charts
import SwiftUI

private enum KeyboardLens: String, CaseIterable, Identifiable {
    case frequency
    case confidence
    case fingers

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .frequency: return "敲击热力图"
        case .confidence: return "keybr 熟练度"
        case .fingers: return "指法分区"
        }
    }
}

/// Native macOS Typing Insights & Visualization Dashboard inspired by keybr.com.
/// Displays strongest/most-pressed keys, top words, QWERTY keyboard heatmap, finger load, hourly rhythm, and weak-key coaching.
public struct TypingInsightsView: View {
    public let metrics: TypingMetricsEngine
    public let onExportJSON: () -> Void
    public let onExportCSV: () -> Void
    public let onImportData: () -> Void

    @State private var scope: TypingInsightsScope = .today
    @State private var lens: KeyboardLens = .frequency
    @State private var selectedKeyID: String?

    public init(
        metrics: TypingMetricsEngine,
        onExportJSON: @escaping () -> Void,
        onExportCSV: @escaping () -> Void,
        onImportData: @escaping () -> Void
    ) {
        self.metrics = metrics
        self.onExportJSON = onExportJSON
        self.onExportCSV = onExportCSV
        self.onImportData = onImportData
    }

    public var body: some View {
        let summary = metrics.makeInsights(scope: scope)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerBar
                kpiStrip(summary)
                keyboardSection(summary)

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
        .frame(minWidth: 840, idealWidth: 900, minHeight: 640, idealHeight: 720)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("打字数据洞察")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text("基于 keybr.com 指数平滑与熟练度算法 · 实时本地分析")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("时间范围", selection: $scope) {
                ForEach(TypingInsightsScope.allCases) { item in
                    Text(item.displayName).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 210)

            Menu {
                Button("导出完整备份 (JSON)...", action: onExportJSON)
                Button("导出每日汇总 (CSV)...", action: onExportCSV)
                Divider()
                Button("导入数据 (JSON)...", action: onImportData)
            } label: {
                Label("导入 / 导出", systemImage: "square.and.arrow.up.on.square")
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
                title: "总击键 / 活跃时长",
                primary: formatNumber(summary.totalKeystrokes),
                secondary: "活跃 \(formatDuration(summary.activeSeconds)) · 估算准确度 \(String(format: "%.1f%%", summary.estimatedAccuracy * 100))",
                accent: .orange
            )

            kpiCard(
                title: "平均 / 峰值手速",
                primary: "\(summary.averageKPM) KPM",
                secondary: "\(summary.averageWPM) WPM · 峰值 \(summary.peakKPM) KPM",
                accent: .blue
            )

            let strongestText = summary.strongestKey.map { key in
                let ms = key.filteredLatencyMs.map { "\(Int(round($0)))ms" } ?? ""
                return "\(key.displayLabel)  \(ms)"
            } ?? "待积累"
            let mostPressedText = summary.mostPressedKey.map { "最常敲击：\($0.displayLabel) (\($0.hitCount)次)" } ?? "暂无数据"

            kpiCard(
                title: "最强按键（keybr 熟练度）",
                primary: strongestText,
                secondary: mostPressedText,
                accent: .green
            )

            kpiCard(
                title: "已用到按键覆盖",
                primary: "\(summary.activeLetterCount) / \(summary.totalLetterCount) 字母",
                secondary: "全键盘已触发 \(summary.activeKeyCount) 个键位",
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

    // MARK: - Interactive Mac QWERTY Keyboard Heatmap

    private func keyboardSection(_ summary: TypingInsightsSummary) -> some View {
        let maxHits = max(1, summary.allKeyReports.values.map(\.hitCount).max() ?? 1)
        let inspectedReport: KeyProficiencyReport? = selectedKeyID.flatMap { summary.allKeyReports[$0] }
        let inspectedSpec: PhysicalKeySpec? = selectedKeyID.flatMap { MacKeyboardLayout.spec(for: $0) }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("全键盘热力图与指法分布")
                        .font(.system(size: 14, weight: .semibold))
                    Text("点击任意按键查看敲击次数、keybr 平滑延迟（ms）、熟练度与对应手指")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Picker("视图模式", selection: $lens) {
                    ForEach(KeyboardLens.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 270)
            }

            // QWERTY Keyboard Rows
            VStack(spacing: 5) {
                ForEach(Array(MacKeyboardLayout.rows.enumerated()), id: \.offset) { _, row in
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
                    let fingerText = inspectedSpec?.finger.displayName ?? "其他"

                    HStack(spacing: 8) {
                        Text(label)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 5).fill(Color.accentColor.opacity(0.22)))
                        Text("敲击 \(hits) 次 · 延迟 \(msText) · 熟练度 \(confText) · \(fingerText)")
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(.primary.opacity(0.88))
                    }
                } else {
                    Text("提示：点击上方任意键帽可查看详细指标")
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
                return Color(red: 0.14, green: 0.62, blue: 0.38) // Mastered (keybr green)
            } else if conf >= 0.65 {
                return Color(red: 0.78, green: 0.52, blue: 0.12) // Warming up (amber)
            } else {
                return Color(red: 0.78, green: 0.24, blue: 0.22) // Slow / weak (coral red)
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
                legendDot(Color(red: 0.14, green: 0.145, blue: 0.165), "未敲击")
                legendDot(Color(red: 0.62, green: 0.36, blue: 0.08), "中频")
                legendDot(Color(red: 1.0, green: 0.54, blue: 0.0), "高频热点")
            case .confidence:
                legendDot(Color(red: 0.14, green: 0.62, blue: 0.38), "熟练 (≥100%)")
                legendDot(Color(red: 0.78, green: 0.52, blue: 0.12), "成长中 (65-99%)")
                legendDot(Color(red: 0.78, green: 0.24, blue: 0.22), "需强化 (<65%)")
            case .fingers:
                legendDot(fingerColor(.leftPinky), "小指")
                legendDot(fingerColor(.leftRing), "无名指")
                legendDot(fingerColor(.leftMiddle), "中指")
                legendDot(fingerColor(.leftIndex), "左食")
                legendDot(fingerColor(.rightIndex), "右食")
                legendDot(fingerColor(.thumb), "拇指")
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

    // MARK: - Top Words Card

    private func topWordsCard(_ summary: TypingInsightsSummary) -> some View {
        let maxWordCount = max(1, summary.topWords.first?.count ?? 1)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("最常输入的单词")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("Top \(summary.topWords.count)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            if summary.topWords.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("暂无词频数据")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("输入英文单词或代码标识符后会自动统计高频词；含数字、下划线或密码框的内容会自动跳过以保护隐私。")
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
            Text("打字偏好与指法负载")
                .font(.system(size: 14, weight: .semibold))

            // Left vs Right hand balance bar
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("左手 \(Int(round(summary.leftHandShare * 100)))%")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.blue)
                    Spacer()
                    Text("双手分工平衡")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("右手 \(Int(round(summary.rightHandShare * 100)))%")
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
                Text("各手指敲击占比")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)

                ForEach(summary.fingerLoads) { item in
                    HStack(spacing: 8) {
                        Text(item.finger.shortLabel)
                            .font(.system(size: 11, weight: .medium))
                            .frame(width: 38, alignment: .leading)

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
                        Text(item.row.displayName.components(separatedBy: " ").first ?? item.row.displayName)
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
            Text("24 小时打字节律")
                .font(.system(size: 14, weight: .semibold))

            Chart(chartPoints, id: \.hour) { point in
                BarMark(
                    x: .value("小时", point.hour),
                    y: .value("击键", point.count)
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
            Text("高频应用与快捷键")
                .font(.system(size: 14, weight: .semibold))

            if summary.topApps.isEmpty && summary.topShortcuts.isEmpty {
                Text("暂无应用与快捷键分布数据")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 20)
            } else {
                if !summary.topApps.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("按应用分布")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)

                        ForEach(summary.topApps.prefix(4), id: \.bundleIdentifier) { app in
                            HStack {
                                Text(app.appName)
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                Spacer()
                                Text("\(app.keystrokes) 键")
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
                        Text("高频快捷键")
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
                Label("keybr 算法提升与优化建议", systemImage: "wand.and.stars")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("目标基准：200 KPM (40 WPM / 300ms)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            if !summary.weakestKeys.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("建议优先强化的瓶颈键位（按熟练度与退格修正率综合排序）")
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
                    Text("针对你的薄弱键位生成的专属热身词组")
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
        if seconds < 60 { return "\(seconds)秒" }
        let mins = seconds / 60
        if mins < 60 { return "\(mins)分钟" }
        let hours = mins / 60
        let remMins = mins % 60
        return "\(hours)小时\(remMins)分"
    }
}

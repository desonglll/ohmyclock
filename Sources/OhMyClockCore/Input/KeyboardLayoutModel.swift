import Foundation

/// Standard touch-typing finger zones modeled after keybr-keyboard geometry.
public enum TypingFinger: String, CaseIterable, Identifiable, Codable, Sendable {
    case leftPinky
    case leftRing
    case leftMiddle
    case leftIndex
    case rightIndex
    case rightMiddle
    case rightRing
    case rightPinky
    case thumb

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .leftPinky: return "左手小指"
        case .leftRing: return "左手无名指"
        case .leftMiddle: return "左手中指"
        case .leftIndex: return "左手食指"
        case .rightIndex: return "右手食指"
        case .rightMiddle: return "右手中指"
        case .rightRing: return "右手无名指"
        case .rightPinky: return "右手小指"
        case .thumb: return "拇指"
        }
    }

    public var shortLabel: String {
        switch self {
        case .leftPinky: return "左小"
        case .leftRing: return "左无名"
        case .leftMiddle: return "左中"
        case .leftIndex: return "左食"
        case .rightIndex: return "右食"
        case .rightMiddle: return "右中"
        case .rightRing: return "右无名"
        case .rightPinky: return "右小"
        case .thumb: return "拇指"
        }
    }

    public var isLeftHand: Bool {
        switch self {
        case .leftPinky, .leftRing, .leftMiddle, .leftIndex: return true
        default: return false
        }
    }

    public var isRightHand: Bool {
        switch self {
        case .rightIndex, .rightMiddle, .rightRing, .rightPinky: return true
        default: return false
        }
    }
}

public enum KeyboardRow: String, CaseIterable, Identifiable, Sendable {
    case number
    case top
    case home
    case bottom
    case space

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .number: return "数字行"
        case .top: return "上排 (QWERTY)"
        case .home: return "基准行 (ASDF)"
        case .bottom: return "下排 (ZXCV)"
        case .space: return "功能 / 空格行"
        }
    }
}

/// Physical key descriptor on a standard Mac ANSI QWERTY keyboard.
public struct PhysicalKeySpec: Identifiable, Equatable, Sendable {
    public let id: String            // Matches `KeystrokeFormatter.canonicalHeatmapKey`
    public let displayLabel: String  // Short label rendered on keycap
    public let widthUnits: Double    // Standard keycap width multiplier (1.0 = letter key)
    public let row: KeyboardRow
    public let finger: TypingFinger
    public let isLetter: Bool

    public init(
        id: String,
        displayLabel: String,
        widthUnits: Double = 1.0,
        row: KeyboardRow,
        finger: TypingFinger,
        isLetter: Bool = false
    ) {
        self.id = id
        self.displayLabel = displayLabel
        self.widthUnits = widthUnits
        self.row = row
        self.finger = finger
        self.isLetter = isLetter
    }
}

/// Standard Mac ANSI QWERTY keyboard layout definition & lookup helpers.
public enum MacKeyboardLayout {
    public static let rows: [[PhysicalKeySpec]] = [
        // Row 0: Number row
        [
            PhysicalKeySpec(id: "`", displayLabel: "`", row: .number, finger: .leftPinky),
            PhysicalKeySpec(id: "1", displayLabel: "1", row: .number, finger: .leftPinky),
            PhysicalKeySpec(id: "2", displayLabel: "2", row: .number, finger: .leftRing),
            PhysicalKeySpec(id: "3", displayLabel: "3", row: .number, finger: .leftMiddle),
            PhysicalKeySpec(id: "4", displayLabel: "4", row: .number, finger: .leftIndex),
            PhysicalKeySpec(id: "5", displayLabel: "5", row: .number, finger: .leftIndex),
            PhysicalKeySpec(id: "6", displayLabel: "6", row: .number, finger: .rightIndex),
            PhysicalKeySpec(id: "7", displayLabel: "7", row: .number, finger: .rightIndex),
            PhysicalKeySpec(id: "8", displayLabel: "8", row: .number, finger: .rightMiddle),
            PhysicalKeySpec(id: "9", displayLabel: "9", row: .number, finger: .rightRing),
            PhysicalKeySpec(id: "0", displayLabel: "0", row: .number, finger: .rightPinky),
            PhysicalKeySpec(id: "-", displayLabel: "-", row: .number, finger: .rightPinky),
            PhysicalKeySpec(id: "=", displayLabel: "=", row: .number, finger: .rightPinky),
            PhysicalKeySpec(id: "Backspace", displayLabel: "⌫", widthUnits: 1.65, row: .number, finger: .rightPinky)
        ],
        // Row 1: Top letter row
        [
            PhysicalKeySpec(id: "Tab", displayLabel: "⇥", widthUnits: 1.45, row: .top, finger: .leftPinky),
            PhysicalKeySpec(id: "Q", displayLabel: "Q", row: .top, finger: .leftPinky, isLetter: true),
            PhysicalKeySpec(id: "W", displayLabel: "W", row: .top, finger: .leftRing, isLetter: true),
            PhysicalKeySpec(id: "E", displayLabel: "E", row: .top, finger: .leftMiddle, isLetter: true),
            PhysicalKeySpec(id: "R", displayLabel: "R", row: .top, finger: .leftIndex, isLetter: true),
            PhysicalKeySpec(id: "T", displayLabel: "T", row: .top, finger: .leftIndex, isLetter: true),
            PhysicalKeySpec(id: "Y", displayLabel: "Y", row: .top, finger: .rightIndex, isLetter: true),
            PhysicalKeySpec(id: "U", displayLabel: "U", row: .top, finger: .rightIndex, isLetter: true),
            PhysicalKeySpec(id: "I", displayLabel: "I", row: .top, finger: .rightMiddle, isLetter: true),
            PhysicalKeySpec(id: "O", displayLabel: "O", row: .top, finger: .rightRing, isLetter: true),
            PhysicalKeySpec(id: "P", displayLabel: "P", row: .top, finger: .rightPinky, isLetter: true),
            PhysicalKeySpec(id: "[", displayLabel: "[", row: .top, finger: .rightPinky),
            PhysicalKeySpec(id: "]", displayLabel: "]", row: .top, finger: .rightPinky),
            PhysicalKeySpec(id: "\\", displayLabel: "\\", widthUnits: 1.2, row: .top, finger: .rightPinky)
        ],
        // Row 2: Home row
        [
            PhysicalKeySpec(id: "Escape", displayLabel: "⎋", widthUnits: 1.75, row: .home, finger: .leftPinky),
            PhysicalKeySpec(id: "A", displayLabel: "A", row: .home, finger: .leftPinky, isLetter: true),
            PhysicalKeySpec(id: "S", displayLabel: "S", row: .home, finger: .leftRing, isLetter: true),
            PhysicalKeySpec(id: "D", displayLabel: "D", row: .home, finger: .leftMiddle, isLetter: true),
            PhysicalKeySpec(id: "F", displayLabel: "F", row: .home, finger: .leftIndex, isLetter: true),
            PhysicalKeySpec(id: "G", displayLabel: "G", row: .home, finger: .leftIndex, isLetter: true),
            PhysicalKeySpec(id: "H", displayLabel: "H", row: .home, finger: .rightIndex, isLetter: true),
            PhysicalKeySpec(id: "J", displayLabel: "J", row: .home, finger: .rightIndex, isLetter: true),
            PhysicalKeySpec(id: "K", displayLabel: "K", row: .home, finger: .rightMiddle, isLetter: true),
            PhysicalKeySpec(id: "L", displayLabel: "L", row: .home, finger: .rightRing, isLetter: true),
            PhysicalKeySpec(id: ";", displayLabel: ";", row: .home, finger: .rightPinky),
            PhysicalKeySpec(id: "'", displayLabel: "'", row: .home, finger: .rightPinky),
            PhysicalKeySpec(id: "Return", displayLabel: "↩", widthUnits: 1.9, row: .home, finger: .rightPinky)
        ],
        // Row 3: Bottom letter row
        [
            PhysicalKeySpec(id: "ShiftL", displayLabel: "⇧", widthUnits: 2.25, row: .bottom, finger: .leftPinky),
            PhysicalKeySpec(id: "Z", displayLabel: "Z", row: .bottom, finger: .leftPinky, isLetter: true),
            PhysicalKeySpec(id: "X", displayLabel: "X", row: .bottom, finger: .leftRing, isLetter: true),
            PhysicalKeySpec(id: "C", displayLabel: "C", row: .bottom, finger: .leftMiddle, isLetter: true),
            PhysicalKeySpec(id: "V", displayLabel: "V", row: .bottom, finger: .leftIndex, isLetter: true),
            PhysicalKeySpec(id: "B", displayLabel: "B", row: .bottom, finger: .leftIndex, isLetter: true),
            PhysicalKeySpec(id: "N", displayLabel: "N", row: .bottom, finger: .rightIndex, isLetter: true),
            PhysicalKeySpec(id: "M", displayLabel: "M", row: .bottom, finger: .rightIndex, isLetter: true),
            PhysicalKeySpec(id: ",", displayLabel: ",", row: .bottom, finger: .rightMiddle),
            PhysicalKeySpec(id: ".", displayLabel: ".", row: .bottom, finger: .rightRing),
            PhysicalKeySpec(id: "/", displayLabel: "/", row: .bottom, finger: .rightPinky),
            PhysicalKeySpec(id: "ShiftR", displayLabel: "⇧", widthUnits: 2.4, row: .bottom, finger: .rightPinky)
        ],
        // Row 4: Space & Arrows
        [
            PhysicalKeySpec(id: "Space", displayLabel: "Space", widthUnits: 6.4, row: .space, finger: .thumb),
            PhysicalKeySpec(id: "Left", displayLabel: "←", widthUnits: 1.0, row: .space, finger: .rightIndex),
            PhysicalKeySpec(id: "Up", displayLabel: "↑", widthUnits: 1.0, row: .space, finger: .rightMiddle),
            PhysicalKeySpec(id: "Down", displayLabel: "↓", widthUnits: 1.0, row: .space, finger: .rightMiddle),
            PhysicalKeySpec(id: "Right", displayLabel: "→", widthUnits: 1.0, row: .space, finger: .rightRing)
        ]
    ]

    public static let allKeys: [PhysicalKeySpec] = rows.flatMap { $0 }

    public static let keyByID: [String: PhysicalKeySpec] = Dictionary(
        uniqueKeysWithValues: allKeys.map { ($0.id, $0) }
    )

    public static let letterKeys: [PhysicalKeySpec] = allKeys.filter(\.isLetter)

    public static func spec(for canonicalKey: String) -> PhysicalKeySpec? {
        keyByID[canonicalKey]
    }
}

/// Per-key proficiency analytics derived directly from keybr.com's Exponential Moving Average (`makeFilter`)
/// and Target Confidence (`targetTimeToType / filteredTimeToType`) model.
public struct KeyProficiencyReport: Identifiable, Equatable, Sendable {
    public let id: String
    public let displayLabel: String
    public let finger: TypingFinger?
    public let hitCount: Int
    public let missProxyCount: Int
    /// Exponentially smoothed inter-key latency in milliseconds.
    public let filteredLatencyMs: Double?
    public let bestLatencyMs: Double?
    /// keybr.com confidence score: `targetTimeToTypeMs / filteredLatencyMs` (>= 1.0 means mastered).
    public let confidence: Double?

    public var estimatedKPM: Int? {
        guard let ms = filteredLatencyMs, ms > 0 else { return nil }
        return Int(round(60_000.0 / ms))
    }

    public var estimatedWPM: Int? {
        guard let kpm = estimatedKPM else { return nil }
        return Int(round(Double(kpm) / 5.0))
    }

    public var errorRate: Double {
        guard hitCount > 0 else { return 0 }
        return min(1.0, Double(missProxyCount) / Double(hitCount))
    }

    /// Composite weakness score (higher means more valuable to practice next, combining keybr low confidence + backspace corrections).
    public var weaknessScore: Double {
        let confPenalty = max(0.0, 1.35 - (confidence ?? 0.5))
        let errPenalty = errorRate * 2.5
        return confPenalty + errPenalty
    }
}

/// Finger workload summary for hand balance & ergonomics visualization.
public struct FingerLoadItem: Identifiable, Equatable, Sendable {
    public var id: String { finger.id }
    public let finger: TypingFinger
    public let keystrokes: Int
    public let share: Double
    public let averageConfidence: Double?
}

/// Actionable typing optimization summary modeled after keybr.com's guided focus algorithm.
public struct TypingInsightsSummary: Equatable, Sendable {
    public let totalKeystrokes: Int
    public let activeSeconds: Int
    public let averageKPM: Int
    public let averageWPM: Int
    public let peakKPM: Int
    public let backspaceRatio: Double
    public let estimatedAccuracy: Double
    public let activeKeyCount: Int
    public let activeLetterCount: Int
    public let totalLetterCount: Int
    public let strongestKey: KeyProficiencyReport?
    public let mostPressedKey: KeyProficiencyReport?
    public let weakestKeys: [KeyProficiencyReport]
    public let allKeyReports: [String: KeyProficiencyReport]
    public let topWords: [(word: String, count: Int)]
    public let topShortcuts: [(shortcut: String, count: Int)]
    public let topApps: [AppTypingRecord]
    public let hourlyKeystrokes: [Int]
    public let fingerLoads: [FingerLoadItem]
    public let leftHandShare: Double
    public let rightHandShare: Double
    public let rowDistribution: [(row: KeyboardRow, count: Int, share: Double)]
    public let focusRecommendations: [String]
    public let practiceWords: [String]

    public static func == (lhs: TypingInsightsSummary, rhs: TypingInsightsSummary) -> Bool {
        lhs.totalKeystrokes == rhs.totalKeystrokes
            && lhs.activeKeyCount == rhs.activeKeyCount
            && lhs.strongestKey == rhs.strongestKey
            && lhs.mostPressedKey == rhs.mostPressedKey
            && lhs.weakestKeys == rhs.weakestKeys
            && lhs.practiceWords == rhs.practiceWords
    }
}

/// Pure keybr-inspired analytics calculator operating over any set of `DailyTypingRecord`s.
public enum KeybrInsightsAnalyzer {
    /// keybr.com target speed baseline: 200 CPM (40 WPM) => 300ms per keystroke.
    public static let defaultTargetCPM: Double = 200.0
    public static let defaultTargetTimeMs: Double = 60_000.0 / defaultTargetCPM // 300 ms

    /// Computes keybr-style confidence: `targetTimeToType / filteredTimeToType`.
    public static func confidence(
        filteredLatencyMs: Double?,
        targetCPM: Double = defaultTargetCPM
    ) -> Double? {
        guard let ms = filteredLatencyMs, ms > 0, targetCPM > 0 else { return nil }
        let targetMs = 60_000.0 / targetCPM
        return targetMs / ms
    }

    /// Generates a full visualization & optimization report from one or more daily records.
    public static func analyze(
        records: [DailyTypingRecord],
        targetCPM: Double = defaultTargetCPM
    ) -> TypingInsightsSummary {
        var totalKeystrokes = 0
        var backspaceKeys = 0
        var activeSeconds = 0
        var peakKPM = 0
        var hourly = Array(repeating: 0, count: 24)
        var keyFreq: [String: Int] = [:]
        var keyLatencyAcc: [String: KeyLatencyStats] = [:]
        var wordFreq: [String: Int] = [:]
        var shortcutFreq: [String: Int] = [:]
        var appMap: [String: AppTypingRecord] = [:]

        for rec in records {
            totalKeystrokes += rec.totalKeystrokes
            backspaceKeys += rec.backspaceKeys
            activeSeconds += rec.activeSeconds
            peakKPM = max(peakKPM, rec.peakKPM)

            for h in 0..<min(24, rec.hourlyKeystrokes.count) {
                hourly[h] += rec.hourlyKeystrokes[h]
            }
            for (k, v) in rec.keyFrequency {
                keyFreq[k, default: 0] += v
            }
            for (k, stat) in rec.keyLatencyStats {
                if var cur = keyLatencyAcc[k] {
                    cur.merge(with: stat)
                    keyLatencyAcc[k] = cur
                } else {
                    keyLatencyAcc[k] = stat
                }
            }
            for (w, v) in rec.wordFrequency {
                wordFreq[w, default: 0] += v
            }
            for (s, v) in rec.shortcutFrequency {
                shortcutFreq[s, default: 0] += v
            }
            for (bid, app) in rec.appBreakdown {
                if var cur = appMap[bid] {
                    cur.keystrokes += app.keystrokes
                    cur.shortcuts += app.shortcuts
                    cur.activeSeconds += app.activeSeconds
                    appMap[bid] = cur
                } else {
                    appMap[bid] = app
                }
            }
        }

        // Build per-key keybr proficiency reports
        var reports: [String: KeyProficiencyReport] = [:]
        let allObservedKeys = Set(keyFreq.keys).union(keyLatencyAcc.keys)
        for key in allObservedKeys {
            let hits = keyFreq[key] ?? keyLatencyAcc[key]?.sampleCount ?? 0
            let lat = keyLatencyAcc[key]
            let spec = MacKeyboardLayout.spec(for: key)
            let conf = confidence(filteredLatencyMs: lat?.filteredTimeToTypeMs, targetCPM: targetCPM)
            reports[key] = KeyProficiencyReport(
                id: key,
                displayLabel: spec?.displayLabel ?? key,
                finger: spec?.finger,
                hitCount: hits,
                missProxyCount: lat?.missProxyCount ?? 0,
                filteredLatencyMs: lat?.filteredTimeToTypeMs,
                bestLatencyMs: lat?.bestTimeToTypeMs,
                confidence: conf
            )
        }

        // Strongest key (highest keybr confidence among keys with >= 3 latency samples, preferring letters)
        let latencyQualified = reports.values.filter { ($0.filteredLatencyMs ?? 0) > 0 && $0.hitCount >= 3 }
        let letterQualified = latencyQualified.filter { MacKeyboardLayout.spec(for: $0.id)?.isLetter == true }
        let strongestPool = letterQualified.isEmpty ? latencyQualified : letterQualified
        let strongestKey = strongestPool.max { a, b in
            let ca = a.confidence ?? 0
            let cb = b.confidence ?? 0
            if abs(ca - cb) > 0.02 { return ca < cb }
            return a.hitCount < b.hitCount
        }

        // Most frequently pressed key
        let mostPressedKey = reports.values.max { $0.hitCount < $1.hitCount }

        // Weakest / bottleneck keys (keybr guided focus: lowest confidence / highest error rate among sampled letter/symbol keys)
        let weakCandidates = reports.values.filter {
            $0.hitCount >= 3
                && ($0.filteredLatencyMs != nil || $0.missProxyCount > 0)
                && $0.id != "Backspace"
                && $0.id != "Return"
                && $0.id != "Space"
        }
        let weakestKeys = Array(
            weakCandidates
                .sorted { $0.weaknessScore > $1.weaknessScore }
                .prefix(5)
        )

        // Finger load & hand balance
        var fingerCounts: [TypingFinger: Int] = [:]
        var fingerConfSum: [TypingFinger: Double] = [:]
        var fingerConfN: [TypingFinger: Int] = [:]
        var rowCounts: [KeyboardRow: Int] = [:]

        for (key, count) in keyFreq {
            if let spec = MacKeyboardLayout.spec(for: key) {
                fingerCounts[spec.finger, default: 0] += count
                rowCounts[spec.row, default: 0] += count
                if let conf = reports[key]?.confidence {
                    fingerConfSum[spec.finger, default: 0] += conf
                    fingerConfN[spec.finger, default: 0] += 1
                }
            }
        }

        let mappedTotal = max(1, fingerCounts.values.reduce(0, +))
        let fingerLoads: [FingerLoadItem] = TypingFinger.allCases.map { finger in
            let count = fingerCounts[finger] ?? 0
            let avgConf: Double? = if let n = fingerConfN[finger], n > 0 {
                (fingerConfSum[finger] ?? 0) / Double(n)
            } else {
                nil
            }
            return FingerLoadItem(
                finger: finger,
                keystrokes: count,
                share: Double(count) / Double(mappedTotal),
                averageConfidence: avgConf
            )
        }

        let leftTotal = fingerLoads.filter { $0.finger.isLeftHand }.reduce(0) { $0 + $1.keystrokes }
        let rightTotal = fingerLoads.filter { $0.finger.isRightHand }.reduce(0) { $0 + $1.keystrokes }
        let handSum = max(1, leftTotal + rightTotal)
        let leftShare = Double(leftTotal) / Double(handSum)
        let rightShare = Double(rightTotal) / Double(handSum)

        let rowTotal = max(1, rowCounts.values.reduce(0, +))
        let rowDist = KeyboardRow.allCases.map { row in
            let c = rowCounts[row] ?? 0
            return (row: row, count: c, share: Double(c) / Double(rowTotal))
        }

        let activeLetters = MacKeyboardLayout.letterKeys.filter { (keyFreq[$0.id] ?? 0) > 0 }.count
        let activeMappedKeys = MacKeyboardLayout.allKeys.filter { (keyFreq[$0.id] ?? 0) > 0 }.count

        let avgKPM = activeSeconds > 0 ? Int(round((Double(totalKeystrokes) / Double(activeSeconds)) * 60.0)) : 0
        let avgWPM = activeSeconds > 0 ? Int(round((Double(totalKeystrokes) / Double(activeSeconds)) * 12.0)) : 0
        let backspaceRatio = totalKeystrokes > 0 ? Double(backspaceKeys) / Double(totalKeystrokes) : 0.0
        let estimatedAccuracy = max(0.0, min(1.0, 1.0 - backspaceRatio))

        let topWords = Array(
            wordFreq
                .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
                .prefix(15)
                .map { (word: $0.key, count: $0.value) }
        )

        let topShortcuts = Array(
            shortcutFreq
                .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
                .prefix(10)
                .map { (shortcut: $0.key, count: $0.value) }
        )

        let topApps = Array(appMap.values.sorted { $0.keystrokes > $1.keystrokes }.prefix(8))

        let (recommendations, practiceWords) = buildRecommendations(
            totalKeystrokes: totalKeystrokes,
            weakestKeys: weakestKeys,
            backspaceRatio: backspaceRatio,
            leftShare: leftShare,
            rightShare: rightShare,
            topWords: topWords
        )

        return TypingInsightsSummary(
            totalKeystrokes: totalKeystrokes,
            activeSeconds: activeSeconds,
            averageKPM: avgKPM,
            averageWPM: avgWPM,
            peakKPM: peakKPM,
            backspaceRatio: backspaceRatio,
            estimatedAccuracy: estimatedAccuracy,
            activeKeyCount: activeMappedKeys,
            activeLetterCount: activeLetters,
            totalLetterCount: MacKeyboardLayout.letterKeys.count,
            strongestKey: strongestKey,
            mostPressedKey: mostPressedKey,
            weakestKeys: weakestKeys,
            allKeyReports: reports,
            topWords: topWords,
            topShortcuts: topShortcuts,
            topApps: topApps,
            hourlyKeystrokes: hourly,
            fingerLoads: fingerLoads,
            leftHandShare: leftShare,
            rightHandShare: rightShare,
            rowDistribution: rowDist,
            focusRecommendations: recommendations,
            practiceWords: practiceWords
        )
    }

    private static func buildRecommendations(
        totalKeystrokes: Int,
        weakestKeys: [KeyProficiencyReport],
        backspaceRatio: Double,
        leftShare: Double,
        rightShare: Double,
        topWords: [(word: String, count: Int)]
    ) -> ([String], [String]) {
        guard totalKeystrokes >= 20 else {
            return (
                ["继续正常打字积累样本（建议 ≥ 50 次击键），系统将基于 keybr 指数平滑算法自动识别你的瓶颈键位与指法优化方向。"],
                []
            )
        }

        var tips: [String] = []
        if let slowest = weakestKeys.first {
            let msText = slowest.filteredLatencyMs.map { "\(Int(round($0))) ms" } ?? "偏慢"
            let fingerText = slowest.finger?.displayName ?? "对应手指"
            let confText = slowest.confidence.map { "\(Int(round(min($0, 1.5) * 100)))%" } ?? "--"
            tips.append("优先强化「\(slowest.displayLabel)」键（\(fingerText)）：当前平滑间隔 \(msText)，keybr 熟练度 \(confText)，提升它可显著降低连打停顿。")
        }

        if backspaceRatio > 0.085 {
            tips.append("当前退格修改率 \(Int(round(backspaceRatio * 100)))% 略高：参考 keybr 策略，先适当放慢 10% 节奏保持准确度，平滑速度反而会更快突破。")
        } else if totalKeystrokes >= 100 {
            tips.append("退格率仅 \(String(format: "%.1f", backspaceRatio * 100))%，准确度表现非常稳健，可以针对下方慢速键位做短时冲刺。")
        }

        if abs(leftShare - rightShare) > 0.24 {
            let heavier = leftShare > rightShare ? "左手" : "右手"
            tips.append("双手负载略有倾斜（左 \(Int(round(leftShare * 100)))% / 右 \(Int(round(rightShare * 100)))%），\(heavier)负担偏重，长时编码记得注意手腕放松。")
        }

        // Build keybr-style targeted practice words containing the weakest letters
        let weakLetters = weakestKeys
            .map { $0.id.lowercased() }
            .filter { $0.count == 1 && $0.first?.isLetter == true }

        var practice: [String] = []
        if !weakLetters.isEmpty {
            let curatedBank = [
                "function", "return", "import", "struct", "window", "clock", "swift",
                "quartz", "keyboard", "rhythm", "matrix", "config", "export", "layout",
                "profile", "filter", "metric", "vector", "shadow", "purple", "stream",
                "branch", "commit", "object", "async", "widget", "buffer", "scroll"
            ]
            let combinedCandidates = topWords.map(\.word) + curatedBank
            var seen = Set<String>()
            for word in combinedCandidates {
                guard seen.insert(word).inserted else { continue }
                if weakLetters.contains(where: { word.contains($0) }) {
                    practice.append(word)
                    if practice.count >= 8 { break }
                }
            }
        }

        return (tips, practice)
    }
}

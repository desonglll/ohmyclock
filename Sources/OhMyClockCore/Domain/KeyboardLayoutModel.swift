import Foundation

/// User-selectable physical keyboard layout for accurate heatmap geometry, finger load,
/// SFB (same-finger bigram) analysis, and hand-balance analytics — especially for hardware-remapped keyboards.
public enum KeyboardLayoutPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case qwerty
    case colemakDH
    case colemakDHMatrix
    case colemak
    case dvorak
    case workman
    case custom

    public var id: String { rawValue }

    /// Standard built-in presets available as base templates for custom keymaps and layout simulation.
    public static let standardPresets: [KeyboardLayoutPreset] = [
        .qwerty, .colemakDH, .colemakDHMatrix, .colemak, .dvorak, .workman
    ]

    public var displayName: String {
        switch self {
        case .qwerty: return L10n.t("layout.qwerty")
        case .colemakDH: return L10n.t("layout.colemakDH")
        case .colemakDHMatrix: return L10n.t("layout.colemakDHMatrix")
        case .colemak: return L10n.t("layout.colemak")
        case .dvorak: return L10n.t("layout.dvorak")
        case .workman: return L10n.t("layout.workman")
        case .custom: return L10n.t("layout.custom")
        }
    }

    public var shortName: String {
        switch self {
        case .qwerty: return "QWERTY"
        case .colemakDH: return "Colemak-DH"
        case .colemakDHMatrix: return "Colemak-DH Matrix"
        case .colemak: return "Colemak"
        case .dvorak: return "Dvorak"
        case .workman: return "Workman"
        case .custom: return "Custom"
        }
    }
}

/// Per-slot override for a user's custom QMK/VIA/ZMK keymap tweak.
public struct CustomKeySlotOverride: Codable, Equatable, Sendable {
    public var canonicalKey: String
    public var displayLabel: String
    public var finger: TypingFinger

    public init(canonicalKey: String, displayLabel: String? = nil, finger: TypingFinger) {
        self.canonicalKey = canonicalKey
        self.displayLabel = displayLabel ?? canonicalKey
        self.finger = finger
    }
}

/// Persisted custom keyboard layout built on top of any standard preset (`slotKey` format: `"row:col"`).
public struct CustomKeymapConfig: Codable, Equatable, Sendable {
    public var basePreset: KeyboardLayoutPreset
    public var overrides: [String: CustomKeySlotOverride]

    public init(
        basePreset: KeyboardLayoutPreset = .colemakDH,
        overrides: [String: CustomKeySlotOverride] = [:]
    ) {
        self.basePreset = basePreset == .custom ? .colemakDH : basePreset
        self.overrides = overrides
    }

    public static func slotKey(row: Int, col: Int) -> String {
        "\(row):\(col)"
    }
}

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
        case .leftPinky: return L10n.t("finger.leftPinky")
        case .leftRing: return L10n.t("finger.leftRing")
        case .leftMiddle: return L10n.t("finger.leftMiddle")
        case .leftIndex: return L10n.t("finger.leftIndex")
        case .rightIndex: return L10n.t("finger.rightIndex")
        case .rightMiddle: return L10n.t("finger.rightMiddle")
        case .rightRing: return L10n.t("finger.rightRing")
        case .rightPinky: return L10n.t("finger.rightPinky")
        case .thumb: return L10n.t("finger.thumb")
        }
    }

    public var shortLabel: String {
        switch self {
        case .leftPinky: return L10n.t("finger.short.leftPinky")
        case .leftRing: return L10n.t("finger.short.leftRing")
        case .leftMiddle: return L10n.t("finger.short.leftMiddle")
        case .leftIndex: return L10n.t("finger.short.leftIndex")
        case .rightIndex: return L10n.t("finger.short.rightIndex")
        case .rightMiddle: return L10n.t("finger.short.rightMiddle")
        case .rightRing: return L10n.t("finger.short.rightRing")
        case .rightPinky: return L10n.t("finger.short.rightPinky")
        case .thumb: return L10n.t("finger.short.thumb")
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
        case .number: return L10n.t("row.number")
        case .top: return L10n.t("row.top")
        case .home: return L10n.t("row.home")
        case .bottom: return L10n.t("row.bottom")
        case .space: return L10n.t("row.space")
        }
    }

    public var shortName: String {
        switch self {
        case .number: return L10n.t("row.short.number")
        case .top: return L10n.t("row.short.top")
        case .home: return L10n.t("row.short.home")
        case .bottom: return L10n.t("row.short.bottom")
        case .space: return L10n.t("row.short.space")
        }
    }
}

/// Physical key descriptor on a Mac ANSI or Matrix keyboard layout.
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

/// Multi-layout Mac keyboard geometry & finger mapping engine modeled after keybr-keyboard definitions.
public enum MacKeyboardLayout {
    private static let cachedRowsByLayout: [KeyboardLayoutPreset: [[PhysicalKeySpec]]] = {
        var map: [KeyboardLayoutPreset: [[PhysicalKeySpec]]] = [:]
        for preset in KeyboardLayoutPreset.standardPresets {
            map[preset] = buildRows(for: preset)
        }
        return map
    }()

    private static let cachedLookupByLayout: [KeyboardLayoutPreset: [String: PhysicalKeySpec]] = {
        var map: [KeyboardLayoutPreset: [String: PhysicalKeySpec]] = [:]
        for (preset, rows) in cachedRowsByLayout {
            var dict: [String: PhysicalKeySpec] = [:]
            for spec in rows.flatMap({ $0 }) {
                dict[spec.id] = spec
            }
            map[preset] = dict
        }
        return map
    }()

    /// Default QWERTY rows preserved for backward compatibility.
    public static var rows: [[PhysicalKeySpec]] {
        rows(for: .qwerty)
    }

    public static func rows(
        for layout: KeyboardLayoutPreset,
        customConfig: CustomKeymapConfig? = nil
    ) -> [[PhysicalKeySpec]] {
        if layout == .custom {
            let config = customConfig ?? CustomKeymapConfig()
            let basePreset = config.basePreset == .custom ? .colemakDH : config.basePreset
            let baseRows = cachedRowsByLayout[basePreset] ?? buildRows(for: .colemakDH)
            guard !config.overrides.isEmpty else { return baseRows }
            return baseRows.enumerated().map { rIdx, row in
                row.enumerated().map { cIdx, spec in
                    let key = CustomKeymapConfig.slotKey(row: rIdx, col: cIdx)
                    if let override = config.overrides[key] {
                        return PhysicalKeySpec(
                            id: override.canonicalKey,
                            displayLabel: override.displayLabel,
                            widthUnits: spec.widthUnits,
                            row: spec.row,
                            finger: override.finger,
                            isLetter: isASCIILetter(override.canonicalKey)
                        )
                    }
                    return spec
                }
            }
        }
        return cachedRowsByLayout[layout] ?? buildRows(for: .qwerty)
    }

    public static func allKeys(
        for layout: KeyboardLayoutPreset = .qwerty,
        customConfig: CustomKeymapConfig? = nil
    ) -> [PhysicalKeySpec] {
        rows(for: layout, customConfig: customConfig).flatMap { $0 }
    }

    public static func letterKeys(
        for layout: KeyboardLayoutPreset = .qwerty,
        customConfig: CustomKeymapConfig? = nil
    ) -> [PhysicalKeySpec] {
        allKeys(for: layout, customConfig: customConfig).filter(\.isLetter)
    }

    public static var allKeys: [PhysicalKeySpec] {
        allKeys(for: .qwerty)
    }

    public static var letterKeys: [PhysicalKeySpec] {
        letterKeys(for: .qwerty)
    }

    public static func spec(
        for canonicalKey: String,
        layout: KeyboardLayoutPreset = .qwerty,
        customConfig: CustomKeymapConfig? = nil
    ) -> PhysicalKeySpec? {
        if layout == .custom {
            let lookup = lookupMap(for: .custom, customConfig: customConfig)
            return lookup[canonicalKey]
        }
        return cachedLookupByLayout[layout]?[canonicalKey]
    }

    public static func lookupMap(
        for layout: KeyboardLayoutPreset,
        customConfig: CustomKeymapConfig? = nil
    ) -> [String: PhysicalKeySpec] {
        if layout != .custom, let cached = cachedLookupByLayout[layout] {
            return cached
        }
        let rows = rows(for: layout, customConfig: customConfig)
        let overrides = customConfig?.overrides ?? [:]
        var dict: [String: PhysicalKeySpec] = [:]
        // Populate base slots first, then apply explicit user overrides so remapped keys always win.
        for (rIdx, row) in rows.enumerated() {
            for (cIdx, spec) in row.enumerated() where overrides[CustomKeymapConfig.slotKey(row: rIdx, col: cIdx)] == nil {
                dict[spec.id] = spec
            }
        }
        for (rIdx, row) in rows.enumerated() {
            for (cIdx, spec) in row.enumerated() where overrides[CustomKeymapConfig.slotKey(row: rIdx, col: cIdx)] != nil {
                dict[spec.id] = spec
            }
        }
        return dict
    }

    // MARK: - Layout Builders

    private static func isASCIILetter(_ label: String) -> Bool {
        label.count == 1 && label.first?.isASCII == true && label.first?.isLetter == true
    }

    private static func makeSlotKeys(
        labels: [String],
        fingers: [TypingFinger],
        row: KeyboardRow
    ) -> [PhysicalKeySpec] {
        zip(labels, fingers).map { label, finger in
            PhysicalKeySpec(
                id: label,
                displayLabel: label,
                row: row,
                finger: finger,
                isLetter: isASCIILetter(label)
            )
        }
    }

    private static func buildRows(for layout: KeyboardLayoutPreset) -> [[PhysicalKeySpec]] {
        let standardNumberFingers: [TypingFinger] = [
            .leftPinky, .leftPinky, .leftRing, .leftMiddle, .leftIndex, .leftIndex,
            .rightIndex, .rightIndex, .rightMiddle, .rightRing, .rightPinky, .rightPinky, .rightPinky
        ]
        let standardTopFingers: [TypingFinger] = [
            .leftPinky, .leftRing, .leftMiddle, .leftIndex, .leftIndex,
            .rightIndex, .rightIndex, .rightMiddle, .rightRing, .rightPinky, .rightPinky, .rightPinky
        ]
        let standardHomeFingers: [TypingFinger] = [
            .leftPinky, .leftRing, .leftMiddle, .leftIndex, .leftIndex,
            .rightIndex, .rightIndex, .rightMiddle, .rightRing, .rightPinky, .rightPinky
        ]
        let standardBottomFingers: [TypingFinger] = [
            .leftPinky, .leftRing, .leftMiddle, .leftIndex, .leftIndex,
            .rightIndex, .rightIndex, .rightMiddle, .rightRing, .rightPinky
        ]
        // Official Colemak-DH ANSI Angle-Mod: left-hand bottom keys curl straight down diagonally
        // so X = Left Ring, C = Left Middle, D / V / Z = Left Index.
        let colemakDHANSIBottomFingers: [TypingFinger] = [
            .leftRing, .leftMiddle, .leftIndex, .leftIndex, .leftIndex,
            .rightIndex, .rightIndex, .rightMiddle, .rightRing, .rightPinky
        ]

        let numberLabels: [String]
        let topLabels: [String]
        let homeLabels: [String]
        let bottomLabels: [String]
        let bottomFingers: [TypingFinger]

        switch layout {
        case .qwerty:
            numberLabels = ["`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
            topLabels = ["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "[", "]"]
            homeLabels = ["A", "S", "D", "F", "G", "H", "J", "K", "L", ";", "'"]
            bottomLabels = ["Z", "X", "C", "V", "B", "N", "M", ",", ".", "/"]
            bottomFingers = standardBottomFingers

        case .colemakDH, .custom:
            numberLabels = ["`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
            topLabels = ["Q", "W", "F", "P", "B", "J", "L", "U", "Y", ";", "[", "]"]
            homeLabels = ["A", "R", "S", "T", "G", "M", "N", "E", "I", "O", "'"]
            bottomLabels = ["X", "C", "D", "V", "Z", "K", "H", ",", ".", "/"]
            bottomFingers = colemakDHANSIBottomFingers

        case .colemakDHMatrix:
            numberLabels = ["`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
            topLabels = ["Q", "W", "F", "P", "B", "J", "L", "U", "Y", ";", "[", "]"]
            homeLabels = ["A", "R", "S", "T", "G", "M", "N", "E", "I", "O", "'"]
            bottomLabels = ["Z", "X", "C", "D", "V", "K", "H", ",", ".", "/"]
            bottomFingers = standardBottomFingers

        case .colemak:
            numberLabels = ["`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
            topLabels = ["Q", "W", "F", "P", "G", "J", "L", "U", "Y", ";", "[", "]"]
            homeLabels = ["A", "R", "S", "T", "D", "H", "N", "E", "I", "O", "'"]
            bottomLabels = ["Z", "X", "C", "V", "B", "K", "M", ",", ".", "/"]
            bottomFingers = standardBottomFingers

        case .dvorak:
            numberLabels = ["`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "[", "]"]
            topLabels = ["'", ",", ".", "P", "Y", "F", "G", "C", "R", "L", "/", "="]
            homeLabels = ["A", "O", "E", "U", "I", "D", "H", "T", "N", "S", "-"]
            bottomLabels = [";", "Q", "J", "K", "X", "B", "M", "W", "V", "Z"]
            bottomFingers = standardBottomFingers

        case .workman:
            numberLabels = ["`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
            topLabels = ["Q", "D", "R", "W", "B", "J", "F", "U", "P", ";", "[", "]"]
            homeLabels = ["A", "S", "H", "T", "G", "Y", "N", "E", "O", "I", "'"]
            bottomLabels = ["Z", "X", "M", "C", "V", "K", "L", ",", ".", "/"]
            bottomFingers = standardBottomFingers
        }

        let row0 = makeSlotKeys(labels: numberLabels, fingers: standardNumberFingers, row: .number)
            + [PhysicalKeySpec(id: "Backspace", displayLabel: "⌫", widthUnits: 1.65, row: .number, finger: .rightPinky)]

        let row1 = [PhysicalKeySpec(id: "Tab", displayLabel: "⇥", widthUnits: 1.45, row: .top, finger: .leftPinky)]
            + makeSlotKeys(labels: topLabels, fingers: standardTopFingers, row: .top)
            + [PhysicalKeySpec(id: "\\", displayLabel: "\\", widthUnits: 1.2, row: .top, finger: .rightPinky)]

        let row2 = [PhysicalKeySpec(id: "Escape", displayLabel: "⎋", widthUnits: 1.75, row: .home, finger: .leftPinky)]
            + makeSlotKeys(labels: homeLabels, fingers: standardHomeFingers, row: .home)
            + [PhysicalKeySpec(id: "Return", displayLabel: "↩", widthUnits: 1.9, row: .home, finger: .rightPinky)]

        let row3 = [PhysicalKeySpec(id: "ShiftL", displayLabel: "⇧", widthUnits: 2.25, row: .bottom, finger: .leftPinky)]
            + makeSlotKeys(labels: bottomLabels, fingers: bottomFingers, row: .bottom)
            + [PhysicalKeySpec(id: "ShiftR", displayLabel: "⇧", widthUnits: 2.4, row: .bottom, finger: .rightPinky)]

        let row4: [PhysicalKeySpec] = [
            PhysicalKeySpec(id: "Space", displayLabel: "Space", widthUnits: 6.4, row: .space, finger: .thumb),
            PhysicalKeySpec(id: "Left", displayLabel: "←", widthUnits: 1.0, row: .space, finger: .rightIndex),
            PhysicalKeySpec(id: "Up", displayLabel: "↑", widthUnits: 1.0, row: .space, finger: .rightMiddle),
            PhysicalKeySpec(id: "Down", displayLabel: "↓", widthUnits: 1.0, row: .space, finger: .rightMiddle),
            PhysicalKeySpec(id: "Right", displayLabel: "→", widthUnits: 1.0, row: .space, finger: .rightRing)
        ]

        return [row0, row1, row2, row3, row4]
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

/// Adjacent 2-letter bigram report for spotting slow transitions and Same-Finger Bigrams (SFB).
public struct BigramProficiencyReport: Identifiable, Equatable, Sendable {
    public let id: String // e.g. "TH"
    public let displayLabel: String // e.g. "T → H"
    public let count: Int
    public let filteredLatencyMs: Double
    public let isSameFinger: Bool
    public let isHandAlternation: Bool

    public init(
        id: String,
        count: Int,
        filteredLatencyMs: Double,
        isSameFinger: Bool,
        isHandAlternation: Bool
    ) {
        self.id = id
        let chars = Array(id)
        self.displayLabel = chars.count == 2 ? "\(chars[0])→\(chars[1])" : id
        self.count = count
        self.filteredLatencyMs = filteredLatencyMs
        self.isSameFinger = isSameFinger
        self.isHandAlternation = isHandAlternation
    }
}

/// Projected ergonomic comparison of the user's real keystroke & bigram history onto a candidate keyboard layout.
public struct LayoutComparisonMetric: Identifiable, Equatable, Sendable {
    public var id: String { layout.id }
    public let layout: KeyboardLayoutPreset
    public let homeRowShare: Double
    public let leftHandShare: Double
    public let rightHandShare: Double
    public let sfbShare: Double
    public let handAlternationShare: Double
    public let hasBigramSamples: Bool

    public init(
        layout: KeyboardLayoutPreset,
        homeRowShare: Double,
        leftHandShare: Double,
        rightHandShare: Double,
        sfbShare: Double,
        handAlternationShare: Double,
        hasBigramSamples: Bool
    ) {
        self.layout = layout
        self.homeRowShare = homeRowShare
        self.leftHandShare = leftHandShare
        self.rightHandShare = rightHandShare
        self.sfbShare = sfbShare
        self.handAlternationShare = handAlternationShare
        self.hasBigramSamples = hasBigramSamples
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
    public let layout: KeyboardLayoutPreset
    public let totalKeystrokes: Int
    public let activeSeconds: Int
    public let focusSessionsCount: Int
    public let focusMinutes: Int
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
    public let sfbRatio: Double
    public let handAlternationRatio: Double
    public let totalBigrams: Int
    public let slowestBigrams: [BigramProficiencyReport]
    public let layoutComparisons: [LayoutComparisonMetric]
    public let focusRecommendations: [String]
    public let practiceWords: [String]

    public static func == (lhs: TypingInsightsSummary, rhs: TypingInsightsSummary) -> Bool {
        lhs.layout == rhs.layout
            && lhs.totalKeystrokes == rhs.totalKeystrokes
            && lhs.focusSessionsCount == rhs.focusSessionsCount
            && lhs.focusMinutes == rhs.focusMinutes
            && lhs.activeKeyCount == rhs.activeKeyCount
            && lhs.strongestKey == rhs.strongestKey
            && lhs.mostPressedKey == rhs.mostPressedKey
            && lhs.weakestKeys == rhs.weakestKeys
            && lhs.slowestBigrams == rhs.slowestBigrams
            && lhs.layoutComparisons == rhs.layoutComparisons
            && lhs.practiceWords == rhs.practiceWords
    }
}

/// Pure multi-layout "What-If" ergonomic simulator operating over recorded key & bigram histograms.
public enum LayoutComparisonSimulator {
    public static func evaluate(
        keyFrequency: [String: Int],
        bigramStats: [String: BigramStats],
        layout: KeyboardLayoutPreset,
        customConfig: CustomKeymapConfig? = nil
    ) -> LayoutComparisonMetric {
        let lookup = MacKeyboardLayout.lookupMap(for: layout, customConfig: customConfig)

        var homeCount = 0
        var letterRowTotal = 0
        var leftCount = 0
        var rightCount = 0

        for (key, count) in keyFrequency {
            guard let spec = lookup[key] else { continue }
            if spec.row == .top || spec.row == .home || spec.row == .bottom {
                letterRowTotal += count
                if spec.row == .home {
                    homeCount += count
                }
            }
            if spec.finger.isLeftHand {
                leftCount += count
            } else if spec.finger.isRightHand {
                rightCount += count
            }
        }

        let homeShare = letterRowTotal > 0 ? Double(homeCount) / Double(letterRowTotal) : 0.0
        let handTotal = leftCount + rightCount
        let leftShare = handTotal > 0 ? Double(leftCount) / Double(handTotal) : 0.5
        let rightShare = handTotal > 0 ? Double(rightCount) / Double(handTotal) : 0.5

        var bigramTotal = 0
        var sfbCount = 0
        var altCount = 0

        for (pair, stat) in bigramStats {
            let chars = Array(pair)
            guard chars.count == 2 else { continue }
            let a = String(chars[0])
            let b = String(chars[1])
            guard let specA = lookup[a], let specB = lookup[b] else { continue }
            bigramTotal += stat.count
            // Standard ergonomic definition: SFB counts two *different* keys hit by the exact same finger.
            if a != b && specA.finger == specB.finger {
                sfbCount += stat.count
            }
            if (specA.finger.isLeftHand && specB.finger.isRightHand)
                || (specA.finger.isRightHand && specB.finger.isLeftHand) {
                altCount += stat.count
            }
        }

        let sfbShare = bigramTotal > 0 ? Double(sfbCount) / Double(bigramTotal) : 0.0
        let altShare = bigramTotal > 0 ? Double(altCount) / Double(bigramTotal) : 0.0

        return LayoutComparisonMetric(
            layout: layout,
            homeRowShare: homeShare,
            leftHandShare: leftShare,
            rightHandShare: rightShare,
            sfbShare: sfbShare,
            handAlternationShare: altShare,
            hasBigramSamples: bigramTotal > 0
        )
    }

    public static func compareAll(
        keyFrequency: [String: Int],
        bigramStats: [String: BigramStats],
        customConfig: CustomKeymapConfig? = nil,
        includeCustom: Bool = false
    ) -> [LayoutComparisonMetric] {
        var candidates = KeyboardLayoutPreset.standardPresets
        if includeCustom {
            candidates.append(.custom)
        }
        return candidates.map { preset in
            evaluate(
                keyFrequency: keyFrequency,
                bigramStats: bigramStats,
                layout: preset,
                customConfig: preset == .custom ? customConfig : nil
            )
        }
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

    /// Generates a full visualization, bigram SFB, and layout simulation report from one or more daily records.
    public static func analyze(
        records: [DailyTypingRecord],
        layout: KeyboardLayoutPreset = .qwerty,
        customConfig: CustomKeymapConfig? = nil,
        targetCPM: Double = defaultTargetCPM
    ) -> TypingInsightsSummary {
        var totalKeystrokes = 0
        var backspaceKeys = 0
        var activeSeconds = 0
        var focusSessionsCount = 0
        var focusMinutes = 0
        var peakKPM = 0
        var hourly = Array(repeating: 0, count: 24)
        var keyFreq: [String: Int] = [:]
        var keyLatencyAcc: [String: KeyLatencyStats] = [:]
        var bigramAcc: [String: BigramStats] = [:]
        var wordFreq: [String: Int] = [:]
        var shortcutFreq: [String: Int] = [:]
        var appMap: [String: AppTypingRecord] = [:]

        for rec in records {
            totalKeystrokes += rec.totalKeystrokes
            backspaceKeys += rec.backspaceKeys
            activeSeconds += rec.activeSeconds
            focusSessionsCount += rec.focusSessionsCount
            focusMinutes += rec.focusMinutes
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
            for (pair, bStat) in rec.bigramStats {
                if var cur = bigramAcc[pair] {
                    cur.merge(with: bStat)
                    bigramAcc[pair] = cur
                } else {
                    bigramAcc[pair] = bStat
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

        let lookup = MacKeyboardLayout.lookupMap(for: layout, customConfig: customConfig)

        // Build per-key keybr proficiency reports using the selected physical keyboard layout
        var reports: [String: KeyProficiencyReport] = [:]
        let allObservedKeys = Set(keyFreq.keys).union(keyLatencyAcc.keys)
        for key in allObservedKeys {
            let hits = keyFreq[key] ?? keyLatencyAcc[key]?.sampleCount ?? 0
            let lat = keyLatencyAcc[key]
            let spec = lookup[key]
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
        let letterQualified = latencyQualified.filter { lookup[$0.id]?.isLetter == true }
        let strongestPool = letterQualified.isEmpty ? latencyQualified : letterQualified
        let strongestKey = strongestPool.max { a, b in
            let ca = a.confidence ?? 0
            let cb = b.confidence ?? 0
            if abs(ca - cb) > 0.02 { return ca < cb }
            return a.hitCount < b.hitCount
        }

        let mostPressedKey = reports.values.max { $0.hitCount < $1.hitCount }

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

        // Finger load & hand balance computed specifically for the user's selected physical layout
        var fingerCounts: [TypingFinger: Int] = [:]
        var fingerConfSum: [TypingFinger: Double] = [:]
        var fingerConfN: [TypingFinger: Int] = [:]
        var rowCounts: [KeyboardRow: Int] = [:]

        for (key, count) in keyFreq {
            if let spec = lookup[key] {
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

        // Bigram SFB, hand alternation & slowest bigrams
        let currentMetric = LayoutComparisonSimulator.evaluate(
            keyFrequency: keyFreq,
            bigramStats: bigramAcc,
            layout: layout,
            customConfig: customConfig
        )
        let totalBigrams = bigramAcc.values.reduce(0) { $0 + $1.count }
        let bigramReports: [BigramProficiencyReport] = bigramAcc.compactMap { pair, stat in
            guard stat.count >= 2, stat.filteredLatencyMs > 0 else { return nil }
            let chars = Array(pair)
            guard chars.count == 2 else { return nil }
            let a = String(chars[0])
            let b = String(chars[1])
            let specA = lookup[a]
            let specB = lookup[b]
            let isSFB = (a != b) && (specA?.finger != nil) && (specA?.finger == specB?.finger)
            let isAlt: Bool = if let fa = specA?.finger, let fb = specB?.finger {
                (fa.isLeftHand && fb.isRightHand) || (fa.isRightHand && fb.isLeftHand)
            } else {
                false
            }
            return BigramProficiencyReport(
                id: pair,
                count: stat.count,
                filteredLatencyMs: stat.filteredLatencyMs,
                isSameFinger: isSFB,
                isHandAlternation: isAlt
            )
        }
        let slowestBigrams = Array(
            bigramReports
                .sorted { $0.filteredLatencyMs > $1.filteredLatencyMs }
                .prefix(5)
        )

        let includeCustomInSim = (layout == .custom) || !(customConfig?.overrides.isEmpty ?? true)
        let comparisons = LayoutComparisonSimulator.compareAll(
            keyFrequency: keyFreq,
            bigramStats: bigramAcc,
            customConfig: customConfig,
            includeCustom: includeCustomInSim
        )

        let layoutLetters = MacKeyboardLayout.letterKeys(for: layout, customConfig: customConfig)
        let layoutAll = MacKeyboardLayout.allKeys(for: layout, customConfig: customConfig)
        let activeLetters = layoutLetters.filter { (keyFreq[$0.id] ?? 0) > 0 }.count
        let activeMappedKeys = layoutAll.filter { (keyFreq[$0.id] ?? 0) > 0 }.count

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
            layout: layout,
            totalKeystrokes: totalKeystrokes,
            activeSeconds: activeSeconds,
            focusSessionsCount: focusSessionsCount,
            focusMinutes: focusMinutes,
            averageKPM: avgKPM,
            averageWPM: avgWPM,
            peakKPM: peakKPM,
            backspaceRatio: backspaceRatio,
            estimatedAccuracy: estimatedAccuracy,
            activeKeyCount: activeMappedKeys,
            activeLetterCount: activeLetters,
            totalLetterCount: layoutLetters.count,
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
            sfbRatio: currentMetric.sfbShare,
            handAlternationRatio: currentMetric.handAlternationShare,
            totalBigrams: totalBigrams,
            slowestBigrams: slowestBigrams,
            layoutComparisons: comparisons,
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
                [L10n.t("insights.tip.needMoreSamples")],
                []
            )
        }

        var tips: [String] = []
        if let slowest = weakestKeys.first {
            let msText = slowest.filteredLatencyMs.map { "\(Int(round($0))) ms" } ?? L10n.t("insights.tip.slowFallback")
            let fingerText = slowest.finger?.displayName ?? L10n.t("insights.tip.otherFinger")
            let confText = slowest.confidence.map { "\(Int(round(min($0, 1.5) * 100)))%" } ?? "--"
            tips.append(L10n.tf("insights.tip.weakestKey", slowest.displayLabel, fingerText, msText, confText))
        }

        if backspaceRatio > 0.085 {
            tips.append(L10n.tf("insights.tip.highBackspace", Int(round(backspaceRatio * 100))))
        } else if totalKeystrokes >= 100 {
            tips.append(L10n.tf("insights.tip.steadyAccuracy", String(format: "%.1f", backspaceRatio * 100)))
        }

        if abs(leftShare - rightShare) > 0.24 {
            let heavier = leftShare > rightShare ? L10n.t("insights.hand.left") : L10n.t("insights.hand.right")
            tips.append(
                L10n.tf(
                    "insights.tip.handBalance",
                    Int(round(leftShare * 100)),
                    Int(round(rightShare * 100)),
                    heavier
                )
            )
        }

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

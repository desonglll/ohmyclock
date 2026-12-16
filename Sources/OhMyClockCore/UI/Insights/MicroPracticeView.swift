import SwiftUI

/// Pure, unit-testable evaluator for a short keybr-style weak-key warm-up drill.
public struct MicroPracticeEvaluator: Equatable, Sendable {
    public let targetText: String
    public var typedText: String
    public var startedAt: Date?
    public var finishedAt: Date?

    public init(words: [String]) {
        let cleaned = words.filter { !$0.isEmpty }
        let fallback = ["swift", "clock", "focus", "rhythm", "layout", "metric"]
        self.targetText = (cleaned.isEmpty ? fallback : Array(cleaned.prefix(8))).joined(separator: " ")
        self.typedText = ""
        self.startedAt = nil
        self.finishedAt = nil
    }

    public var isCompleted: Bool {
        typedText.count >= targetText.count && !targetText.isEmpty
    }

    public var correctCharacterCount: Int {
        zip(targetText, typedText).reduce(0) { $0 + ($1.0 == $1.1 ? 1 : 0) }
    }

    public var accuracy: Double {
        guard !typedText.isEmpty else { return 1.0 }
        return Double(correctCharacterCount) / Double(typedText.count)
    }

    public func estimatedWPM(at now: Date = Date()) -> Int {
        guard let startedAt, !typedText.isEmpty else { return 0 }
        let end = finishedAt ?? now
        let elapsed = max(1.0, end.timeIntervalSince(startedAt))
        let words = Double(correctCharacterCount) / 5.0
        return Int(round((words / elapsed) * 60.0))
    }

    public mutating func updateInput(_ newText: String, now: Date = Date()) {
        if startedAt == nil && !newText.isEmpty {
            startedAt = now
        }
        typedText = String(newText.prefix(targetText.count))
        if isCompleted && finishedAt == nil {
            finishedAt = now
        } else if !isCompleted {
            finishedAt = nil
        }
    }
}

/// Interactive keybr-inspired micro-practice card embedded right inside Typing Insights.
public struct MicroPracticeView: View {
    public let practiceWords: [String]
    @State private var session: MicroPracticeEvaluator
    @State private var inputBinding: String = ""

    public init(practiceWords: [String]) {
        self.practiceWords = practiceWords
        _session = State(initialValue: MicroPracticeEvaluator(words: practiceWords))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(L10n.t("insights.practice.title"), systemImage: "keyboard")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
                if session.startedAt != nil {
                    Text(L10n.tf("insights.practice.stats", session.estimatedWPM(), Int(round(session.accuracy * 100))))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(session.isCompleted ? .green : .orange)
                }
                Button(L10n.t("insights.practice.start")) {
                    resetDrill()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            // Highlighted prompt text showing exact character match vs error
            highlightedTargetText
                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.black.opacity(0.22))
                )

            TextField(L10n.t("insights.practice.placeholder"), text: $inputBinding)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13, design: .monospaced))
                .onChange(of: inputBinding) { _, newValue in
                    session.updateInput(newValue)
                }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.primary.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(
                            session.isCompleted ? Color.green.opacity(0.45) : Color.primary.opacity(0.08),
                            lineWidth: 1
                        )
                )
        )
    }

    private var highlightedTargetText: Text {
        let targetChars = Array(session.targetText)
        let typedChars = Array(session.typedText)
        var result = Text("")

        for idx in targetChars.indices {
            let ch = String(targetChars[idx])
            if idx < typedChars.count {
                let matched = typedChars[idx] == targetChars[idx]
                result = result + Text(ch).foregroundStyle(matched ? Color.green : Color.red)
            } else if idx == typedChars.count {
                result = result + Text(ch).foregroundStyle(Color.orange).underline()
            } else {
                result = result + Text(ch).foregroundStyle(Color.secondary.opacity(0.75))
            }
        }
        return result
    }

    private func resetDrill() {
        let shuffled = practiceWords.count > 1 ? practiceWords.shuffled() : practiceWords
        session = MicroPracticeEvaluator(words: shuffled)
        inputBinding = ""
    }
}

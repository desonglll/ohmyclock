import SwiftUI

/// Interactive Custom Keymap Editor allowing QMK / VIA / ZMK hardware keyboard users
/// to start from any standard layout and remap any physical keycap's character and finger zone.
public struct CustomKeymapEditorView: View {
    public let settings: ClockSettings
    public let onSave: (CustomKeymapConfig) -> Void
    public let onClose: () -> Void

    @State private var draft: CustomKeymapConfig
    @State private var selectedSlot: (row: Int, col: Int)?
    @State private var editingKeyLabel: String = ""
    @State private var editingFinger: TypingFinger = .leftIndex

    public init(
        settings: ClockSettings,
        onSave: @escaping (CustomKeymapConfig) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.settings = settings
        self.onSave = onSave
        self.onClose = onClose
        _draft = State(initialValue: settings.customKeymap)
    }

    public var body: some View {
        let rows = MacKeyboardLayout.rows(for: .custom, customConfig: draft)

        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.t("keymap.editorTitle"))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    Text(L10n.t("keymap.editorSubtitle"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !draft.overrides.isEmpty {
                    Text(L10n.tf("keymap.overridesCount", draft.overrides.count))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.orange.opacity(0.14)))
                }
            }

            // Base layout selector
            HStack(spacing: 10) {
                Text(L10n.t("keymap.basePreset"))
                    .font(.system(size: 12.5, weight: .medium))
                Picker(L10n.t("keymap.basePreset"), selection: Binding(
                    get: { draft.basePreset },
                    set: { newBase in
                        draft.basePreset = newBase
                        if let sel = selectedSlot {
                            syncSelectionEditor(row: sel.row, col: sel.col)
                        }
                    }
                )) {
                    ForEach(KeyboardLayoutPreset.standardPresets) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }
                .labelsHidden()
                .frame(width: 220)

                Spacer()

                Button(L10n.t("keymap.resetAll")) {
                    draft.overrides.removeAll()
                    if let sel = selectedSlot {
                        syncSelectionEditor(row: sel.row, col: sel.col)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(draft.overrides.isEmpty)
            }

            // Interactive keyboard grid
            VStack(spacing: 5) {
                ForEach(Array(rows.enumerated()), id: \.offset) { rIdx, row in
                    HStack(spacing: 5) {
                        ForEach(Array(row.enumerated()), id: \.offset) { cIdx, spec in
                            let slotKey = CustomKeymapConfig.slotKey(row: rIdx, col: cIdx)
                            let isOverridden = draft.overrides[slotKey] != nil
                            let isSelected = selectedSlot?.row == rIdx && selectedSlot?.col == cIdx
                            editorKeycap(
                                spec: spec,
                                isOverridden: isOverridden,
                                isSelected: isSelected
                            ) {
                                selectedSlot = (rIdx, cIdx)
                                editingKeyLabel = spec.id
                                editingFinger = spec.finger
                            }
                        }
                    }
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.28))
            )

            // Selected slot editor bar
            if let sel = selectedSlot {
                let slotKey = CustomKeymapConfig.slotKey(row: sel.row, col: sel.col)
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("keymap.keyLabel"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        TextField("A / ; / Backspace", text: $editingKeyLabel)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .frame(width: 130)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.t("keymap.assignedFinger"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        Picker(L10n.t("keymap.assignedFinger"), selection: $editingFinger) {
                            ForEach(TypingFinger.allCases) { finger in
                                Text(finger.displayName).tag(finger)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 165)
                    }

                    Spacer()

                    Button(L10n.t("keymap.resetSlot")) {
                        draft.overrides.removeValue(forKey: slotKey)
                        syncSelectionEditor(row: sel.row, col: sel.col)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(draft.overrides[slotKey] == nil)

                    Button(L10n.t("keymap.applySlot")) {
                        let cleaned = editingKeyLabel.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !cleaned.isEmpty else { return }
                        let canonical = cleaned.count == 1 ? cleaned.uppercased() : cleaned
                        draft.overrides[slotKey] = CustomKeySlotOverride(
                            canonicalKey: canonical,
                            displayLabel: canonical == "Backspace" ? "⌫" : canonical,
                            finger: editingFinger
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
            } else {
                Text(L10n.t("keymap.selectHint"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor))
                    )
            }

            Spacer(minLength: 0)

            // Footer
            HStack {
                Button(L10n.t("action.cancel"), action: onClose)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button(L10n.t("keymap.done")) {
                    onSave(draft)
                    onClose()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 820, height: 470)
        .background(Color(nsColor: .windowBackgroundColor))
        .id(settings.appLanguage)
    }

    private func syncSelectionEditor(row: Int, col: Int) {
        let rows = MacKeyboardLayout.rows(for: .custom, customConfig: draft)
        guard row < rows.count, col < rows[row].count else { return }
        let spec = rows[row][col]
        editingKeyLabel = spec.id
        editingFinger = spec.finger
    }

    private func editorKeycap(
        spec: PhysicalKeySpec,
        isOverridden: Bool,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let unitWidth: CGFloat = 46.0
        let width = CGFloat(spec.widthUnits) * unitWidth + CGFloat(max(0, spec.widthUnits - 1.0)) * 4.0

        return Button(action: action) {
            VStack(spacing: 1) {
                Text(spec.displayLabel)
                    .font(.system(size: spec.displayLabel.count > 2 ? 9.5 : 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(spec.finger.shortLabel)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
            }
            .frame(width: width, height: 40)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(fingerColor(spec.finger).opacity(isOverridden ? 0.95 : 0.56))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color.white : (isOverridden ? Color.yellow : Color.white.opacity(0.16)),
                        lineWidth: isSelected ? 2.0 : (isOverridden ? 1.4 : 0.8)
                    )
            )
        }
        .buttonStyle(.plain)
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
}

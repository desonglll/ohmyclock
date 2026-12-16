import AppKit
import SwiftUI

/// Click-to-record native macOS global shortcut recorder row (Esc cancels; requires ⌘, ⌥, or ⌃).
public struct HotKeyRecorderRow: View {
    public let action: GlobalHotKeyAction
    public let currentBinding: HotKeyBinding
    public let onRecord: (HotKeyBinding) -> Void

    @State private var isRecording = false
    @State private var monitorToken: Any?

    public init(
        action: GlobalHotKeyAction,
        currentBinding: HotKeyBinding,
        onRecord: @escaping (HotKeyBinding) -> Void
    ) {
        self.action = action
        self.currentBinding = currentBinding
        self.onRecord = onRecord
    }

    public var body: some View {
        HStack {
            Text(action.displayName)
                .font(.system(size: 12))
            Spacer()
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Text(isRecording ? L10n.t("hotkey.recording") : currentBinding.displayString)
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isRecording ? .orange : .primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .frame(minWidth: 96)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isRecording ? Color.orange.opacity(0.14) : Color.primary.opacity(0.07))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(
                                        isRecording ? Color.orange : Color.primary.opacity(0.14),
                                        lineWidth: 1.0
                                    )
                            )
                    )
            }
            .buttonStyle(.plain)
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        monitorToken = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // Escape cancels recording
                stopRecording()
                return nil
            }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let carbonMods = HotKeyBinding.carbonModifiers(
                command: flags.contains(.command),
                option: flags.contains(.option),
                control: flags.contains(.control),
                shift: flags.contains(.shift)
            )
            let candidate = HotKeyBinding(keyCode: UInt32(event.keyCode), carbonModifiers: carbonMods)
            if candidate.isValidGlobalShortcut {
                onRecord(candidate)
                stopRecording()
                return nil
            }
            NSSound.beep()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let token = monitorToken {
            NSEvent.removeMonitor(token)
            monitorToken = nil
        }
    }
}

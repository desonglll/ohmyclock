import Carbon.HIToolbox
import Foundation

/// Global hotkey actions registered via native Carbon `RegisterEventHotKey` (zero polling, zero Accessibility required).
public enum GlobalHotKeyAction: UInt32, CaseIterable, Identifiable, Sendable {
    case toggleClock = 1
    case toggleKeyCastr = 2
    case toggleFullscreenStandBy = 3
    case toggleQuickFocus = 4
    case togglePrivacyPause = 5

    public var id: UInt32 { rawValue }

    public var persistenceKey: String {
        switch self {
        case .toggleClock: return "toggleClock"
        case .toggleKeyCastr: return "toggleKeyCastr"
        case .toggleFullscreenStandBy: return "toggleFullscreenStandBy"
        case .toggleQuickFocus: return "toggleQuickFocus"
        case .togglePrivacyPause: return "togglePrivacyPause"
        }
    }

    public var displayName: String {
        switch self {
        case .toggleClock: return L10n.t("hotkey.toggleClock")
        case .toggleKeyCastr: return L10n.t("hotkey.toggleKeyCastr")
        case .toggleFullscreenStandBy: return L10n.t("hotkey.toggleStandBy")
        case .toggleQuickFocus: return L10n.t("hotkey.toggleQuickFocus")
        case .togglePrivacyPause: return L10n.t("hotkey.togglePrivacyPause")
        }
    }

    public var keyCode: UInt32 {
        switch self {
        case .toggleClock: return UInt32(kVK_ANSI_C)
        case .toggleKeyCastr: return UInt32(kVK_ANSI_K)
        case .toggleFullscreenStandBy: return UInt32(kVK_ANSI_S)
        case .toggleQuickFocus: return UInt32(kVK_ANSI_F)
        case .togglePrivacyPause: return UInt32(kVK_ANSI_P)
        }
    }

    public var defaultBinding: HotKeyBinding {
        HotKeyBinding(keyCode: keyCode, carbonModifiers: HotKeyBinding.defaultModifiers)
    }

    public func resolvedBinding(overrides: [String: HotKeyBinding]) -> HotKeyBinding {
        if let custom = overrides[persistenceKey], custom.isValidGlobalShortcut {
            return custom
        }
        return defaultBinding
    }

    public var shortcutDisplay: String {
        defaultBinding.displayString
    }
}

private final class HotKeyCallbackBox: @unchecked Sendable {
    var onAction: (@MainActor (GlobalHotKeyAction) -> Void)?
}

private func ohMyClockHotKeyHandler(
    nextHandler: EventHandlerCallRef?,
    event: EventRef?,
    userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event, let userData else {
        return OSStatus(eventNotHandledErr)
    }

    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )

    guard status == noErr, let action = GlobalHotKeyAction(rawValue: hotKeyID.id) else {
        return OSStatus(eventNotHandledErr)
    }

    let box = Unmanaged<HotKeyCallbackBox>.fromOpaque(userData).takeUnretainedValue()
    if let handler = box.onAction {
        Task { @MainActor in
            handler(action)
        }
    }
    return noErr
}

/// Manages system-wide shortcuts cleanly using macOS native Carbon Event HotKeys with runtime re-binding.
@MainActor
public final class GlobalHotKeyService {
    private static let signature: OSType = 0x4F4D434B // 'OMCK'

    private var eventHandlerRef: EventHandlerRef?
    private var registeredRefs: [EventHotKeyRef] = []
    private var callbackBox: HotKeyCallbackBox?

    public init() {}

    public func register(
        overrides: [String: HotKeyBinding] = [:],
        onAction: @escaping @MainActor (GlobalHotKeyAction) -> Void
    ) {
        unregister()

        let box = HotKeyCallbackBox()
        box.onAction = onAction
        self.callbackBox = box

        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            ohMyClockHotKeyHandler,
            1,
            &eventSpec,
            Unmanaged.passUnretained(box).toOpaque(),
            &eventHandlerRef
        )
        guard installStatus == noErr else { return }

        for action in GlobalHotKeyAction.allCases {
            let binding = action.resolvedBinding(overrides: overrides)
            var hotKeyRef: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: action.rawValue)
            let regStatus = RegisterEventHotKey(
                binding.keyCode,
                binding.carbonModifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &hotKeyRef
            )
            if regStatus == noErr, let hotKeyRef {
                registeredRefs.append(hotKeyRef)
            }
        }
    }

    public func unregister() {
        for ref in registeredRefs {
            UnregisterEventHotKey(ref)
        }
        registeredRefs.removeAll()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        callbackBox = nil
    }
}

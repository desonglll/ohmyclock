import AppKit

/// Base borderless, non-activating floating panel with deterministic AppKit dragging & double-click handling.
/// Works identically across macOS 14 Sonoma, macOS 15 Sequoia, and macOS 26 Tahoe — even with `⌥ Option` held —
/// without SwiftUI's `NSHostingView` gesture recognizers swallowing drag events or stealing keyboard focus.
@MainActor
open class DraggableFloatingPanel: NSPanel {
    public var onDoubleClick: (() -> Void)?
    public var onOptionMiddleClick: (() -> Void)?
    public var onDragMoved: (() -> Void)?
    public var onDragFinished: (() -> Void)?
    /// Optional bottom inset reserved for hover buttons so rapid clicks inside the hover pill don't trigger double-click.
    public var doubleClickExcludedBottomInset: CGFloat = 0

    private var dragStartMouseLocation: NSPoint?
    private var dragStartWindowOrigin: NSPoint = .zero
    private var isDraggingWindow: Bool = false

    public init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        // Managed explicitly in `sendEvent` so macOS 14/15/26 NSHostingView never blocks dragging
        // and holding Option never conflicts with WindowServer background drag behavior.
        isMovableByWindowBackground = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }

    public override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            if event.modifierFlags.contains(.control) {
                dragStartMouseLocation = nil
                isDraggingWindow = false
                super.sendEvent(event)
                return
            }
            dragStartMouseLocation = NSEvent.mouseLocation
            dragStartWindowOrigin = frame.origin
            isDraggingWindow = false
            super.sendEvent(event)

        case .leftMouseDragged:
            guard let startMouse = dragStartMouseLocation else {
                super.sendEvent(event)
                return
            }
            let currentMouse = NSEvent.mouseLocation
            let dx = currentMouse.x - startMouse.x
            let dy = currentMouse.y - startMouse.y
            if !isDraggingWindow && hypot(dx, dy) >= 3.0 {
                isDraggingWindow = true
            }
            if isDraggingWindow {
                let targetOrigin = NSPoint(
                    x: round(dragStartWindowOrigin.x + dx),
                    y: round(dragStartWindowOrigin.y + dy)
                )
                setFrameOrigin(targetOrigin)
                onDragMoved?()
                return
            }
            super.sendEvent(event)

        case .leftMouseUp:
            let wasDragging = isDraggingWindow
            dragStartMouseLocation = nil
            isDraggingWindow = false

            if wasDragging {
                onDragFinished?()
                return
            }

            if event.clickCount == 2 && event.locationInWindow.y > doubleClickExcludedBottomInset {
                onDoubleClick?()
                return
            }
            super.sendEvent(event)

        case .otherMouseDown:
            if event.buttonNumber == OptionMiddleClickTrigger.middleButtonNumber,
               let onOptionMiddleClick {
                let masked = event.modifierFlags.intersection([.command, .control, .shift, .option])
                let cgFlags = CGEventSource.flagsState(.combinedSessionState)
                let optionDown = masked.contains(.option) || cgFlags.contains(.maskAlternate)
                let otherModsDown = masked.contains(.command)
                    || masked.contains(.control)
                    || masked.contains(.shift)
                    || cgFlags.contains(.maskCommand)
                    || cgFlags.contains(.maskControl)
                    || cgFlags.contains(.maskShift)
                if optionDown && !otherModsDown {
                    onOptionMiddleClick()
                    return
                }
            }
            super.sendEvent(event)

        default:
            super.sendEvent(event)
        }
    }
}

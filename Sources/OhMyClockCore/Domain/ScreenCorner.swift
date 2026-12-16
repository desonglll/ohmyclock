import CoreGraphics
import Foundation
import SwiftUI

/// Screen corners where the floating clock can dock persistently.
public enum ScreenCorner: String, CaseIterable, Identifiable, Codable, Sendable {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .topLeft: return L10n.t("corner.topLeft")
        case .topRight: return L10n.t("corner.topRight")
        case .bottomLeft: return L10n.t("corner.bottomLeft")
        case .bottomRight: return L10n.t("corner.bottomRight")
        }
    }

    public var shortDisplayName: String {
        switch self {
        case .topLeft: return L10n.t("corner.short.topLeft")
        case .topRight: return L10n.t("corner.short.topRight")
        case .bottomLeft: return L10n.t("corner.short.bottomLeft")
        case .bottomRight: return L10n.t("corner.short.bottomRight")
        }
    }

    public var symbolName: String {
        switch self {
        case .topLeft: return "arrow.up.left"
        case .topRight: return "arrow.up.right"
        case .bottomLeft: return "arrow.down.left"
        case .bottomRight: return "arrow.down.right"
        }
    }

    /// Cycle clockwise through the four corners for quick repositioning.
    public var nextClockwise: ScreenCorner {
        switch self {
        case .topLeft: return .topRight
        case .topRight: return .bottomRight
        case .bottomRight: return .bottomLeft
        case .bottomLeft: return .topLeft
        }
    }

    /// Computes the AppKit window frame (origin at bottom-left of screen coordinates)
    /// docked inside `visibleFrame` with `margin` padding.
    public func frame(
        for windowSize: CGSize,
        in visibleFrame: CGRect,
        margin: CGFloat = 20
    ) -> CGRect {
        let clampedWidth = min(windowSize.width, max(0, visibleFrame.width - margin * 2))
        let clampedHeight = min(windowSize.height, max(0, visibleFrame.height - margin * 2))
        let size = CGSize(width: clampedWidth, height: clampedHeight)

        let x: CGFloat
        let y: CGFloat

        switch self {
        case .topLeft:
            x = visibleFrame.minX + margin
            y = visibleFrame.maxY - margin - size.height
        case .topRight:
            x = visibleFrame.maxX - margin - size.width
            y = visibleFrame.maxY - margin - size.height
        case .bottomLeft:
            x = visibleFrame.minX + margin
            y = visibleFrame.minY + margin
        case .bottomRight:
            x = visibleFrame.maxX - margin - size.width
            y = visibleFrame.minY + margin
        }

        return CGRect(origin: CGPoint(x: round(x), y: round(y)), size: size)
    }

    /// Detects if `currentFrame` is within `snapThreshold` of any corner in `visibleFrame`.
    /// Returns the closest corner within the threshold, or `nil` if the user placed the clock freely.
    public static func nearestSnapCorner(
        for currentFrame: CGRect,
        in visibleFrame: CGRect,
        margin: CGFloat = 20,
        snapThreshold: CGFloat = 64
    ) -> ScreenCorner? {
        var bestCorner: ScreenCorner?
        var bestDistance = CGFloat.greatestFiniteMagnitude

        for corner in ScreenCorner.allCases {
            let target = corner.frame(for: currentFrame.size, in: visibleFrame, margin: margin)
            let dx = currentFrame.origin.x - target.origin.x
            let dy = currentFrame.origin.y - target.origin.y
            let distance = hypot(dx, dy)
            if distance <= snapThreshold && distance < bestDistance {
                bestDistance = distance
                bestCorner = corner
            }
        }

        return bestCorner
    }

    /// Computes an anchored frame when changing window size without a docked corner,
    /// keeping the window center stationary and clamped inside `visibleFrame`.
    public static func resizedFrame(
        from currentFrame: CGRect,
        to newSize: CGSize,
        clampedTo visibleFrame: CGRect,
        margin: CGFloat = 12
    ) -> CGRect {
        let centerX = currentFrame.midX
        let centerY = currentFrame.midY

        var originX = centerX - newSize.width / 2
        var originY = centerY - newSize.height / 2

        let minX = visibleFrame.minX + margin
        let maxX = max(minX, visibleFrame.maxX - margin - newSize.width)
        let minY = visibleFrame.minY + margin
        let maxY = max(minY, visibleFrame.maxY - margin - newSize.height)

        originX = min(max(originX, minX), maxX)
        originY = min(max(originY, minY), maxY)

        return CGRect(
            origin: CGPoint(x: round(originX), y: round(originY)),
            size: newSize
        )
    }
}

/// Horizontal alignment of the KeyCastr / Typing Speed HUD when magnetically attached to the floating clock panel.
public enum HUDClockAlignment: String, CaseIterable, Identifiable, Codable, Sendable {
    case leading
    case center
    case trailing

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .leading: return L10n.t("hud.align.leading")
        case .center: return L10n.t("hud.align.center")
        case .trailing: return L10n.t("hud.align.trailing")
        }
    }

    public var symbolName: String {
        switch self {
        case .leading: return "align.horizontal.left"
        case .center: return "align.horizontal.center"
        case .trailing: return "align.horizontal.right"
        }
    }

    public var swiftUIAlignment: HorizontalAlignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }

    /// Computes the exact AppKit frame and vertical stacking direction (`placeAbove`) for a HUD panel
    /// magnetically anchored directly above or below `clockFrame` inside `visibleFrame`.
    /// - When `placeAbove == true`, the KPM pill hugs the bottom of `frame` (so it sits exactly `gap` pt above the clock).
    /// - When `placeAbove == false`, the KPM pill hugs the top of `frame` (so it sits exactly `gap` pt below the clock).
    public static func attachedHUDLayout(
        hudSize: CGSize,
        clockFrame: CGRect,
        in visibleFrame: CGRect,
        alignment: HUDClockAlignment,
        gap: CGFloat = 10,
        edgeMargin: CGFloat = 8
    ) -> (frame: CGRect, placeAbove: Bool) {
        let roomAbove = visibleFrame.maxY - clockFrame.maxY
        let roomBelow = clockFrame.minY - visibleFrame.minY
        let neededHeight = hudSize.height + gap

        // Prefer above when clock sits in the lower half (matches StandBy desk aesthetic);
        // prefer below when clock sits near the top (e.g. Top-Right below Menu Bar).
        let preferAbove = clockFrame.midY < visibleFrame.midY
        let placeAbove: Bool
        if preferAbove {
            placeAbove = (roomAbove >= neededHeight) || (roomAbove >= roomBelow)
        } else {
            placeAbove = (roomBelow < neededHeight) && (roomAbove > roomBelow)
        }

        let rawX: CGFloat = switch alignment {
        case .leading:
            clockFrame.minX
        case .center:
            clockFrame.midX - hudSize.width * 0.5
        case .trailing:
            clockFrame.maxX - hudSize.width
        }

        let minX = visibleFrame.minX + edgeMargin
        let maxX = max(minX, visibleFrame.maxX - edgeMargin - hudSize.width)
        let clampedX = min(max(rawX, minX), maxX)

        let rawY: CGFloat = placeAbove
            ? (clockFrame.maxY + gap)
            : (clockFrame.minY - gap - hudSize.height)
        let minY = visibleFrame.minY + edgeMargin
        let maxY = max(minY, visibleFrame.maxY - edgeMargin - hudSize.height)
        let clampedY = min(max(rawY, minY), maxY)

        return (
            CGRect(origin: CGPoint(x: round(clampedX), y: round(clampedY)), size: hudSize),
            placeAbove
        )
    }

    /// Detects whether a manually dropped HUD pill is within the clock's magnetic docking zone,
    /// returning `.leading`, `.center`, or `.trailing` based on horizontal drop position, or `nil` if detached.
    public static func magneticSnapAlignment(
        pillCenterX: CGFloat,
        pillYRange: ClosedRange<CGFloat>,
        clockFrame: CGRect,
        verticalThreshold: CGFloat = 48,
        horizontalPadding: CGFloat = 40
    ) -> HUDClockAlignment? {
        guard pillCenterX >= clockFrame.minX - horizontalPadding,
              pillCenterX <= clockFrame.maxX + horizontalPadding else {
            return nil
        }

        let distToTop = abs(pillYRange.lowerBound - clockFrame.maxY)
        let distToBottom = abs(clockFrame.minY - pillYRange.upperBound)
        let overlapsVertically = pillYRange.upperBound >= clockFrame.minY && pillYRange.lowerBound <= clockFrame.maxY

        guard min(distToTop, distToBottom) <= verticalThreshold || overlapsVertically else {
            return nil
        }

        let relativeX = (pillCenterX - clockFrame.minX) / max(1, clockFrame.width)
        if relativeX < 0.34 {
            return .leading
        } else if relativeX > 0.66 {
            return .trailing
        } else {
            return .center
        }
    }
}

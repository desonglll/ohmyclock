import SwiftUI

/// Ultra-minimal translucent pill that appears only while hovering over the clock.
/// Includes a direct 2x2 four-corner picker and a one-click Quick Focus Timer trigger.
public struct HoverControlOverlay: View {
    public let settings: ClockSettings
    public let isFocusing: Bool
    public let onToggleStyle: () -> Void
    public let onToggleAlwaysOnTop: () -> Void
    public let onDockToCorner: (ScreenCorner) -> Void
    public let onToggleQuickFocus: () -> Void
    public let onOpenSettings: () -> Void

    public init(
        settings: ClockSettings,
        isFocusing: Bool = false,
        onToggleStyle: @escaping () -> Void,
        onToggleAlwaysOnTop: @escaping () -> Void,
        onDockToCorner: @escaping (ScreenCorner) -> Void,
        onToggleQuickFocus: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.settings = settings
        self.isFocusing = isFocusing
        self.onToggleStyle = onToggleStyle
        self.onToggleAlwaysOnTop = onToggleAlwaysOnTop
        self.onDockToCorner = onDockToCorner
        self.onToggleQuickFocus = onToggleQuickFocus
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        HStack(spacing: 5) {
            hoverButton(
                systemImage: settings.style.toggled.symbolName,
                help: L10n.t("hover.cycleStyle"),
                isActive: false,
                action: onToggleStyle
            )

            hoverButton(
                systemImage: "timer",
                help: L10n.t("hover.quickFocus"),
                isActive: isFocusing,
                action: onToggleQuickFocus
            )

            hoverButton(
                systemImage: settings.isAlwaysOnTop ? "pin.fill" : "pin.slash",
                help: settings.isAlwaysOnTop ? L10n.t("hover.unpin") : L10n.t("hover.pin"),
                isActive: settings.isAlwaysOnTop,
                action: onToggleAlwaysOnTop
            )

            // Direct 2x2 four-corner selector (one click straight to any corner)
            directCornerGrid

            hoverButton(
                systemImage: "slider.horizontal.3",
                help: L10n.t("hover.openSettings"),
                isActive: false,
                action: onOpenSettings
            )
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.78))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.75)
                )
        )
    }

    private var directCornerGrid: some View {
        VStack(spacing: 2) {
            HStack(spacing: 2) {
                cornerCell(.topLeft)
                cornerCell(.topRight)
            }
            HStack(spacing: 2) {
                cornerCell(.bottomLeft)
                cornerCell(.bottomRight)
            }
        }
        .padding(2.5)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6)
                )
        )
    }

    private func cornerCell(_ corner: ScreenCorner) -> some View {
        let isSelected = settings.dockedCorner == corner
        return Button {
            onDockToCorner(corner)
        } label: {
            RoundedRectangle(cornerRadius: 1.8, style: .continuous)
                .fill(isSelected ? settings.theme.accentColor : Color.white.opacity(0.38))
                .frame(width: 8, height: 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(L10n.tf("hover.dockTo", corner.displayName))
    }

    private func hoverButton(
        systemImage: String,
        help: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(isActive ? settings.theme.accentColor : Color.white.opacity(0.88))
                .frame(width: 19, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

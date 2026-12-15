import SwiftUI

/// Ultra-minimal translucent pill that appears only while hovering over the clock.
/// Includes a direct 2x2 four-corner picker so the user can jump straight to any corner.
public struct HoverControlOverlay: View {
    public let settings: ClockSettings
    public let onToggleStyle: () -> Void
    public let onToggleAlwaysOnTop: () -> Void
    public let onDockToCorner: (ScreenCorner) -> Void
    public let onOpenSettings: () -> Void

    public init(
        settings: ClockSettings,
        onToggleStyle: @escaping () -> Void,
        onToggleAlwaysOnTop: @escaping () -> Void,
        onDockToCorner: @escaping (ScreenCorner) -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.settings = settings
        self.onToggleStyle = onToggleStyle
        self.onToggleAlwaysOnTop = onToggleAlwaysOnTop
        self.onDockToCorner = onDockToCorner
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        HStack(spacing: 6) {
            hoverButton(
                systemImage: settings.style == .digital ? "clock" : "rectangle.roundedtop",
                help: settings.style == .digital ? "切换为圆形时钟（也可双击表盘）" : "切换为长方形数码表（也可双击表盘）",
                isActive: false,
                action: onToggleStyle
            )

            hoverButton(
                systemImage: settings.isAlwaysOnTop ? "pin.fill" : "pin.slash",
                help: settings.isAlwaysOnTop ? "取消固定最前端" : "固定在最前端",
                isActive: settings.isAlwaysOnTop,
                action: onToggleAlwaysOnTop
            )

            // Direct 2x2 four-corner selector (one click straight to any corner)
            directCornerGrid

            hoverButton(
                systemImage: "slider.horizontal.3",
                help: "打开偏好设置（尺寸 / 显示信息 / 角落 / 主题）",
                isActive: false,
                action: onOpenSettings
            )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.76))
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
        .help("停靠到\(corner.displayName)")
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

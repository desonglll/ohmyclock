import SwiftUI

/// Isolated, Metal GPU-accelerated leaf view for organic Audio Reactive Ambient Luminance.
/// Reads `audioMonitor.metrics` and `audioMonitor.phase` strictly inside its own body so parent clock views
/// (including `.contextMenu`, controls, and `FullscreenStandByView`) incur ZERO invalidations during playback.
public struct AudioAmbientAuraLayer: View {
    public let settings: ClockSettings
    public let audioMonitor: SystemAudioMonitorService
    public let isFullscreen: Bool

    public init(
        settings: ClockSettings,
        audioMonitor: SystemAudioMonitorService,
        isFullscreen: Bool = false
    ) {
        self.settings = settings
        self.audioMonitor = audioMonitor
        self.isFullscreen = isFullscreen
    }

    public var body: some View {
        let shouldRender = settings.enableAudioGlow || audioMonitor.isPreviewActive
        if shouldRender {
            AudioAmbientAuraView(
                theme: settings.effectiveTheme(),
                metrics: audioMonitor.metrics,
                phase: audioMonitor.phase,
                intensity: settings.audioGlowIntensity,
                isFullscreen: isFullscreen
            )
        }
    }
}

/// Isolated, Metal GPU-accelerated leaf view for Apple-Intelligence-style bezel glass refraction.
/// Keeps parent `ClockRootView` & `.contextMenu` 100% free of high-frequency SwiftUI redraws.
public struct AudioRimRefractionLayer: View {
    public let settings: ClockSettings
    public let audioMonitor: SystemAudioMonitorService
    public let isCircular: Bool
    public let cornerRadius: CGFloat

    public init(
        settings: ClockSettings,
        audioMonitor: SystemAudioMonitorService,
        isCircular: Bool,
        cornerRadius: CGFloat
    ) {
        self.settings = settings
        self.audioMonitor = audioMonitor
        self.isCircular = isCircular
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        let theme = settings.effectiveTheme()
        let active = settings.enableAudioGlow || audioMonitor.isPreviewActive
        AudioRimRefractionOverlay(
            isCircular: isCircular,
            cornerRadius: cornerRadius,
            theme: theme,
            metrics: active ? audioMonitor.metrics : .silent,
            phase: active ? audioMonitor.phase : 0,
            intensity: settings.audioGlowIntensity,
            isHourlyPulsing: settings.isHourlyPulseActive
        )
    }
}

/// Apple-grade organic liquid ambient luminance driven by smoothed 3-band system audio.
/// Rendered strictly on the Metal GPU via `.drawingGroup()` (zero CPU CoreGraphics rasterization).
public struct AudioAmbientAuraView: View {
    public let theme: ClockTheme
    public let metrics: AudioFrameMetrics
    public let phase: Double
    public let intensity: AudioGlowIntensity
    public let isFullscreen: Bool

    public init(
        theme: ClockTheme,
        metrics: AudioFrameMetrics,
        phase: Double,
        intensity: AudioGlowIntensity,
        isFullscreen: Bool = false
    ) {
        self.theme = theme
        self.metrics = metrics
        self.phase = phase
        self.intensity = intensity
        self.isFullscreen = isFullscreen
    }

    public var body: some View {
        let palette = theme.audioAuraPalette
        let presence = min(1.0, max(metrics.energy, metrics.beatPulse * 0.72))

        if metrics.isAudible && presence > 0.003 {
            let masterScale = intensity.luminanceScale * palette.opacityScale * (isFullscreen ? 0.90 : 1.0)
            let t = phase * palette.driftSpeed * intensity.motionScale
            let presenceCurve = pow(presence, 0.82)

            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height
                let maxDim = max(w, h)
                let minDim = min(w, h)

                let deepOpacity = min(0.44, (0.16 + 0.24 * metrics.bass + 0.10 * metrics.beatPulse) * masterScale * presence)
                let orb1Opacity = min(0.52, (0.16 + 0.28 * metrics.bass + 0.12 * metrics.beatPulse) * masterScale * presenceCurve)
                let orb2Opacity = min(0.44, (0.13 + 0.26 * metrics.mid) * masterScale * presenceCurve)
                let orb3Opacity = min(0.28, (0.06 + 0.19 * metrics.treble) * masterScale * presence)

                ZStack {
                    // 1. Deep volumetric foundation wash (slow breathing depth)
                    liquidOrb(
                        color: palette.deep,
                        peakOpacity: deepOpacity,
                        diameter: maxDim * CGFloat(1.16 + 0.34 * metrics.bass)
                    )
                    .offset(
                        x: w * CGFloat(0.16 * cos(t * 0.42 + 0.5)),
                        y: h * CGFloat(0.08 + 0.14 * sin(t * 0.36))
                    )

                    // 2. Primary Solaris / Ember / Gold / Titanium liquid bloom driven by Bass expansion
                    liquidOrb(
                        color: palette.primary,
                        peakOpacity: orb1Opacity,
                        diameter: maxDim * CGFloat(0.88 + 0.42 * metrics.bass + 0.18 * metrics.beatPulse)
                    )
                    .offset(
                        x: w * CGFloat(0.26 * cos(t * 0.72)),
                        y: h * CGFloat(0.24 * sin(t * 0.54 + 0.3))
                    )

                    // 3. Counter-orbiting harmonic silk ribbon driven by Midrange / Vocals
                    liquidOrb(
                        color: palette.secondary,
                        peakOpacity: orb2Opacity,
                        diameter: maxDim * CGFloat(0.76 + 0.38 * metrics.mid)
                    )
                    .offset(
                        x: w * CGFloat(0.28 * sin(t * 0.58 + 2.05)),
                        y: h * CGFloat(0.26 * cos(t * 0.78 + 0.95))
                    )

                    // 4. Delicate gossamer treble caustic mist (high-frequency air & sparkle)
                    liquidOrb(
                        color: palette.highlight,
                        peakOpacity: orb3Opacity,
                        diameter: minDim * CGFloat(0.82 + 0.46 * metrics.treble)
                    )
                    .offset(
                        x: w * CGFloat(0.30 * cos(t * 0.95 + 3.6)),
                        y: h * CGFloat(-0.06 + 0.22 * sin(t * 0.86 + 1.4))
                    )
                }
                .frame(width: w, height: h)
                .drawingGroup(opaque: false)
            }
            .allowsHitTesting(false)
        }
    }

    private func liquidOrb(color: Color, peakOpacity: Double, diameter: CGFloat) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    gradient: Gradient(stops: [
                        .init(color: color.opacity(peakOpacity), location: 0.00),
                        .init(color: color.opacity(peakOpacity * 0.56), location: 0.34),
                        .init(color: color.opacity(peakOpacity * 0.18), location: 0.68),
                        .init(color: .clear, location: 1.00)
                    ]),
                    center: .center,
                    startRadius: 0,
                    endRadius: max(1, diameter * 0.5)
                )
            )
            .frame(width: max(2, diameter), height: max(2, diameter))
            .blendMode(.plusLighter)
    }
}

/// Fluid Apple-Intelligence-style bezel glass refraction that glides continuously around the clock silhouette.
/// GPU-accelerated via `.drawingGroup()` so smooth angular sheen & inner caustics cost almost zero CPU.
public struct AudioRimRefractionOverlay: View {
    public let isCircular: Bool
    public let cornerRadius: CGFloat
    public let theme: ClockTheme
    public let metrics: AudioFrameMetrics
    public let phase: Double
    public let intensity: AudioGlowIntensity
    public let isHourlyPulsing: Bool

    public init(
        isCircular: Bool,
        cornerRadius: CGFloat,
        theme: ClockTheme,
        metrics: AudioFrameMetrics,
        phase: Double,
        intensity: AudioGlowIntensity,
        isHourlyPulsing: Bool
    ) {
        self.isCircular = isCircular
        self.cornerRadius = cornerRadius
        self.theme = theme
        self.metrics = metrics
        self.phase = phase
        self.intensity = intensity
        self.isHourlyPulsing = isHourlyPulsing
    }

    public var body: some View {
        let palette = theme.audioAuraPalette
        let presence = min(1.0, max(metrics.energy, metrics.beatPulse * 0.72))
        let isAudioActive = metrics.isAudible && presence > 0.004
        let scale = intensity.luminanceScale * palette.opacityScale

        ZStack {
            // 1. Base hairline glass bezel (or top-of-hour chime accent)
            if isHourlyPulsing {
                rimShape
                    .strokeBorder(theme.accentColor.opacity(0.92), lineWidth: 2.4)
            } else {
                rimShape
                    .strokeBorder(theme.bezelBorderColor, lineWidth: 1.0)
            }

            // 2. Flowing liquid glass refraction along the inner bezel when audio is present
            if isAudioActive && !isHourlyPulsing {
                let angle = Angle.radians(phase * 0.82 * palette.driftSpeed * intensity.motionScale)
                let presenceCurve = pow(presence, 0.78)
                let shimmer = min(1.0, (0.34 + 0.54 * metrics.treble + 0.36 * metrics.mid) * scale * presenceCurve)
                let causticStrength = min(0.90, (0.26 + 0.46 * metrics.bass + 0.26 * metrics.beatPulse) * scale * presenceCurve)

                let silkGradient = AngularGradient(
                    gradient: Gradient(stops: [
                        .init(color: palette.primary.opacity(0.10), location: 0.00),
                        .init(color: palette.primary.opacity(0.84 * shimmer), location: 0.16),
                        .init(color: palette.highlight.opacity(0.98 * shimmer), location: 0.28),
                        .init(color: palette.secondary.opacity(0.74 * shimmer), location: 0.44),
                        .init(color: palette.deep.opacity(0.24 * shimmer), location: 0.62),
                        .init(color: palette.primary.opacity(0.48 * shimmer), location: 0.80),
                        .init(color: palette.primary.opacity(0.10), location: 1.00)
                    ]),
                    center: .center,
                    angle: angle
                )

                ZStack {
                    // Soft inner glass caustic bloom (GPU Metal Gaussian blur inside drawingGroup)
                    rimShape
                        .strokeBorder(silkGradient, lineWidth: CGFloat(2.8 + metrics.bass * 3.2 + metrics.beatPulse * 1.5))
                        .blur(radius: CGFloat(4.0 + metrics.bass * 2.8))
                        .opacity(causticStrength)

                    // Crisp anodized specular rim ribbon
                    rimShape
                        .strokeBorder(silkGradient, lineWidth: CGFloat(1.15 + metrics.treble * 0.55))
                        .opacity(min(0.95, shimmer * 1.08))
                }
                .clipShape(rimShape)
                .drawingGroup(opaque: false)
                .blendMode(.plusLighter)
            }
        }
        .clipShape(rimShape)
        .allowsHitTesting(false)
    }

    private var rimShape: AnyInsettableShape {
        if isCircular {
            return AnyInsettableShape(Circle())
        } else {
            return AnyInsettableShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

/// Type-erased InsettableShape helper so Circle and RoundedRectangle share one clean `strokeBorder` path.
private struct AnyInsettableShape: InsettableShape {
    private let pathBuilder: @Sendable (CGRect) -> Path
    private let insetBuilder: @Sendable (CGFloat) -> AnyInsettableShape

    init<S: InsettableShape & Sendable>(_ shape: S) {
        self.pathBuilder = { rect in shape.path(in: rect) }
        self.insetBuilder = { amount in AnyInsettableShape(shape.inset(by: amount)) }
    }

    func path(in rect: CGRect) -> Path {
        pathBuilder(rect)
    }

    func inset(by amount: CGFloat) -> AnyInsettableShape {
        insetBuilder(amount)
    }
}

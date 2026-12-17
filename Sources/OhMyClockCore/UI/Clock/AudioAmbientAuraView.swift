import SwiftUI

/// Isolated, Metal GPU-accelerated leaf view for 5-voice stereo spatial Audio Reactive Ambient Luminance.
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

/// Apple-grade multi-voice stereo spatial luminance with 6 distinct optical liquid blooms:
/// 1. Sub-Kick Foundation (lower-center depth)
/// 2. Bassline Atmospheric Bed (broad velvet undertow)
/// 3. Left-Channel Stereo Instrument Bloom (left arc)
/// 4. Right-Channel Stereo Instrument Bloom (right arc)
/// 5. Center Vocal / Lead Core (central heart)
/// 6. High-Frequency Air Specular Pearl (upper arc steered by real stereo pan)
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
        let presence = min(1.0, max(metrics.energy, metrics.beatPulse * 0.72, metrics.instrumentLeft * 0.75, metrics.instrumentRight * 0.75))

        if metrics.isAudible && presence > 0.003 {
            let masterScale = intensity.luminanceScale * palette.opacityScale * (isFullscreen ? 0.90 : 1.0)
            let t = phase * palette.driftSpeed * intensity.motionScale

            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height
                let maxDim = max(w, h)
                let minDim = min(w, h)

                // Individual voice opacities shaped with soft perceptual curves so multiple blooms stay distinct
                let kickOpacity = min(0.50, (0.08 + 0.38 * metrics.subKick + 0.12 * metrics.beatPulse) * masterScale * pow(max(metrics.subKick, presence * 0.4), 0.75))
                let bassBedOpacity = min(0.34, (0.08 + 0.22 * metrics.bass) * masterScale * presence)
                let vocalOpacity = min(0.46, (0.06 + 0.36 * metrics.vocalCenter) * masterScale * pow(max(metrics.vocalCenter, 0.01), 0.78))
                let leftOpacity = min(0.52, (0.04 + 0.44 * metrics.instrumentLeft) * masterScale * pow(max(metrics.instrumentLeft, 0.01), 0.80))
                let rightOpacity = min(0.52, (0.04 + 0.44 * metrics.instrumentRight) * masterScale * pow(max(metrics.instrumentRight, 0.01), 0.80))
                let airOpacity = min(0.44, (0.03 + 0.38 * metrics.airShimmer) * masterScale * pow(max(metrics.airShimmer, 0.01), 0.82))

                ZStack {
                    // 1. Broad velvet Bassline atmospheric undertow
                    liquidOrb(
                        coreColor: palette.deep,
                        haloColor: palette.deep,
                        peakOpacity: bassBedOpacity,
                        diameter: maxDim * CGFloat(1.05 + 0.30 * metrics.bass),
                        tightCore: false
                    )
                    .offset(
                        x: w * CGFloat(0.12 * cos(t * 0.38 + 0.6)),
                        y: h * CGFloat(0.10 + 0.10 * sin(t * 0.32))
                    )

                    // 2. Sub-Kick grounding pulse bloom (lower-center depth)
                    liquidOrb(
                        coreColor: palette.primary,
                        haloColor: palette.deep,
                        peakOpacity: kickOpacity,
                        diameter: maxDim * CGFloat(0.62 + 0.38 * metrics.subKick + 0.14 * metrics.beatPulse),
                        tightCore: true
                    )
                    .offset(
                        x: w * CGFloat(0.06 * sin(t * 0.45)),
                        y: h * CGFloat(0.32 - 0.06 * metrics.subKick)
                    )

                    // 3. Left-Channel Stereo Instrument Highlight (distinct luminous bloom on LEFT side)
                    liquidOrb(
                        coreColor: palette.highlight,
                        haloColor: palette.secondary,
                        peakOpacity: leftOpacity,
                        diameter: minDim * CGFloat(0.64 + 0.48 * metrics.instrumentLeft),
                        tightCore: true
                    )
                    .offset(
                        x: w * CGFloat(-0.33 - 0.05 * metrics.instrumentLeft + 0.04 * cos(t * 0.66)),
                        y: h * CGFloat(-0.06 + 0.16 * sin(t * 0.58 + 0.4))
                    )

                    // 4. Right-Channel Stereo Instrument Highlight (distinct luminous bloom on RIGHT side)
                    liquidOrb(
                        coreColor: palette.highlight,
                        haloColor: palette.primary,
                        peakOpacity: rightOpacity,
                        diameter: minDim * CGFloat(0.64 + 0.48 * metrics.instrumentRight),
                        tightCore: true
                    )
                    .offset(
                        x: w * CGFloat(0.33 + 0.05 * metrics.instrumentRight + 0.04 * sin(t * 0.62 + 1.5)),
                        y: h * CGFloat(0.05 + 0.16 * cos(t * 0.54 + 1.1))
                    )

                    // 5. Center Vocal / Lead Heart Bloom (warm central glow when singer/melody enters)
                    liquidOrb(
                        coreColor: palette.highlight,
                        haloColor: palette.primary,
                        peakOpacity: vocalOpacity,
                        diameter: minDim * CGFloat(0.72 + 0.44 * metrics.vocalCenter),
                        tightCore: false
                    )
                    .offset(
                        x: w * CGFloat(0.05 * cos(t * 0.52 + 2.1)),
                        y: h * CGFloat(-0.02 + 0.08 * sin(t * 0.48))
                    )

                    // 6. High-Frequency Air / Cymbal Specular Pearl (glides left/right with real stereo airPan!)
                    liquidOrb(
                        coreColor: palette.highlight,
                        haloColor: palette.secondary,
                        peakOpacity: airOpacity,
                        diameter: minDim * CGFloat(0.38 + 0.34 * metrics.airShimmer),
                        tightCore: true
                    )
                    .offset(
                        x: w * CGFloat(metrics.airPan * 0.34 + 0.05 * sin(t * 0.92)),
                        y: h * CGFloat(-0.28 + 0.07 * cos(t * 0.84 + 0.7))
                    )
                }
                .frame(width: w, height: h)
                .drawingGroup(opaque: false)
            }
            .allowsHitTesting(false)
        }
    }

    /// Optical crystal bloom: soft luminous pearl core melting smoothly into a wide atmospheric halo.
    private func liquidOrb(
        coreColor: Color,
        haloColor: Color,
        peakOpacity: Double,
        diameter: CGFloat,
        tightCore: Bool
    ) -> some View {
        let stops: [Gradient.Stop] = tightCore
            ? [
                .init(color: coreColor.opacity(peakOpacity), location: 0.00),
                .init(color: haloColor.opacity(peakOpacity * 0.68), location: 0.24),
                .init(color: haloColor.opacity(peakOpacity * 0.24), location: 0.58),
                .init(color: .clear, location: 1.00)
            ]
            : [
                .init(color: coreColor.opacity(peakOpacity * 0.88), location: 0.00),
                .init(color: haloColor.opacity(peakOpacity * 0.56), location: 0.34),
                .init(color: haloColor.opacity(peakOpacity * 0.18), location: 0.68),
                .init(color: .clear, location: 1.00)
            ]

        return Circle()
            .fill(
                RadialGradient(
                    gradient: Gradient(stops: stops),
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
        let presence = min(1.0, max(metrics.energy, metrics.beatPulse * 0.72, metrics.instrumentLeft * 0.75, metrics.instrumentRight * 0.75))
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

            // 2. Flowing liquid glass refraction along the inner bezel modulated by stereo left/right & air shimmer
            if isAudioActive && !isHourlyPulsing {
                let stereoTilt = (metrics.instrumentRight - metrics.instrumentLeft) * 0.45
                let angle = Angle.radians(phase * 0.82 * palette.driftSpeed * intensity.motionScale + stereoTilt)
                let presenceCurve = pow(presence, 0.78)
                let shimmer = min(1.0, (0.34 + 0.56 * metrics.airShimmer + 0.34 * metrics.vocalCenter) * scale * presenceCurve)
                let causticStrength = min(0.92, (0.26 + 0.48 * metrics.subKick + 0.28 * metrics.beatPulse) * scale * presenceCurve)

                let silkGradient = AngularGradient(
                    gradient: Gradient(stops: [
                        .init(color: palette.primary.opacity(0.10), location: 0.00),
                        .init(color: palette.primary.opacity(0.86 * shimmer), location: 0.15),
                        .init(color: palette.highlight.opacity(0.98 * shimmer), location: 0.28),
                        .init(color: palette.secondary.opacity(0.78 * shimmer), location: 0.44),
                        .init(color: palette.deep.opacity(0.24 * shimmer), location: 0.62),
                        .init(color: palette.highlight.opacity(0.70 * shimmer * (0.4 + 0.6 * metrics.instrumentLeft)), location: 0.78),
                        .init(color: palette.primary.opacity(0.10), location: 1.00)
                    ]),
                    center: .center,
                    angle: angle
                )

                ZStack {
                    // Soft inner glass caustic bloom (GPU Metal Gaussian blur inside drawingGroup)
                    rimShape
                        .strokeBorder(silkGradient, lineWidth: CGFloat(2.8 + metrics.subKick * 3.4 + metrics.beatPulse * 1.6))
                        .blur(radius: CGFloat(4.0 + metrics.subKick * 2.8))
                        .opacity(causticStrength)

                    // Crisp anodized specular rim ribbon
                    rimShape
                        .strokeBorder(silkGradient, lineWidth: CGFloat(1.15 + metrics.airShimmer * 0.60))
                        .opacity(min(0.96, shimmer * 1.08))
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

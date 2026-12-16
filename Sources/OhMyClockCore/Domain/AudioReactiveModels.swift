import Accelerate
import Foundation

/// Restrained luminance intensity presets for Audio Reactive Ambient Glow.
public enum AudioGlowIntensity: String, CaseIterable, Identifiable, Codable, Sendable {
    case subtle
    case balanced
    case vivid

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .subtle: return L10n.t("audioGlow.intensity.subtle")
        case .balanced: return L10n.t("audioGlow.intensity.balanced")
        case .vivid: return L10n.t("audioGlow.intensity.vivid")
        }
    }

    /// Opacity multiplier applied to the liquid nebula wash & specular rim refraction.
    public var luminanceScale: Double {
        switch self {
        case .subtle: return 0.68
        case .balanced: return 1.00
        case .vivid: return 1.38
        }
    }

    /// Motion multiplier controlling how much music accelerates the silk orbital drift.
    public var motionScale: Double {
        switch self {
        case .subtle: return 0.72
        case .balanced: return 1.00
        case .vivid: return 1.28
        }
    }
}

/// Runtime state of the native macOS Core Audio Process Tap capture service.
public enum AudioCaptureStatus: Equatable, Sendable {
    case idle
    case active
    case permissionDenied
    case unsupportedOS
    case error(String)
}

/// Psychoacoustically smoothed 3-band audio envelope used to drive organic liquid luminance.
/// All values are normalized to `[0, 1]` with velvet attack/release curves — never harsh strobe spikes.
public struct AudioFrameMetrics: Equatable, Sendable {
    public static let silent = AudioFrameMetrics()

    /// Sub-bass & bass (`20–220 Hz`): drives deep breathing expansion and warm volumetric depth.
    public var bass: Double
    /// Midrange & vocals (`220–2400 Hz`): drives liquid orbital velocity and harmonic chroma flow.
    public var mid: Double
    /// Presence & air (`2400–12000 Hz`): drives delicate specular rim refraction along the glass bezel.
    public var treble: Double
    /// Perceptually weighted overall energy (`0...1`).
    public var energy: Double
    /// Soft rhythmic onset swell (`0...1`) — smooth wave on musical accents, never an abrupt flash.
    public var beatPulse: Double
    /// True while audible signal exceeds the quiet-room noise floor or is gently cooling down.
    public var isAudible: Bool

    public init(
        bass: Double = 0,
        mid: Double = 0,
        treble: Double = 0,
        energy: Double = 0,
        beatPulse: Double = 0,
        isAudible: Bool = false
    ) {
        self.bass = bass
        self.mid = mid
        self.treble = treble
        self.energy = energy
        self.beatPulse = beatPulse
        self.isAudible = isAudible
    }
}

/// Zero-dependency, Apple `Accelerate` (`vDSP`) 1024-point real FFT spectrum analyzer
/// with adaptive soft-knee AGC and asymmetric physical envelope smoothing for Apple-grade fluid motion.
public final class AudioSpectrumAnalyzer: @unchecked Sendable {
    public static let fftSize = 1024
    private static let halfFFT = fftSize / 2
    private static let log2N = vDSP_Length(10)

    private let fftSetup: vDSP_DFT_Setup?
    private let hannWindow: [Float]
    private var ringBuffer: [Float]
    private var ringWriteIndex: Int = 0
    private var hasFilledRing: Bool = false

    // Scratch buffers (reused across frames to avoid heap churn on audio queue)
    private var windowedSamples: [Float]
    private var realIn: [Float]
    private var imagIn: [Float]
    private var realOut: [Float]
    private var imagOut: [Float]
    private var magnitudes: [Float]

    // Adaptive gain & asymmetric physical smoothing state
    private var agcReference: Double = 0.06
    private var slowEnergyFloor: Double = 0.0
    private var smoothedBass: Double = 0.0
    private var smoothedMid: Double = 0.0
    private var smoothedTreble: Double = 0.0
    private var smoothedBeat: Double = 0.0
    private var silenceHoldSeconds: Double = 2.0

    public init() {
        self.fftSetup = vDSP_DFT_zrop_CreateSetup(nil, vDSP_Length(Self.fftSize), .FORWARD)
        var window = [Float](repeating: 0, count: Self.fftSize)
        vDSP_hann_window(&window, vDSP_Length(Self.fftSize), Int32(vDSP_HANN_NORM))
        self.hannWindow = window

        self.ringBuffer = [Float](repeating: 0, count: Self.fftSize)
        self.windowedSamples = [Float](repeating: 0, count: Self.fftSize)
        self.realIn = [Float](repeating: 0, count: Self.halfFFT)
        self.imagIn = [Float](repeating: 0, count: Self.halfFFT)
        self.realOut = [Float](repeating: 0, count: Self.halfFFT)
        self.imagOut = [Float](repeating: 0, count: Self.halfFFT)
        self.magnitudes = [Float](repeating: 0, count: Self.halfFFT)
    }

    deinit {
        if let fftSetup {
            vDSP_DFT_DestroySetup(fftSetup)
        }
    }

    public func reset() {
        ringBuffer = [Float](repeating: 0, count: Self.fftSize)
        ringWriteIndex = 0
        hasFilledRing = false
        agcReference = 0.06
        slowEnergyFloor = 0
        smoothedBass = 0
        smoothedMid = 0
        smoothedTreble = 0
        smoothedBeat = 0
        silenceHoldSeconds = 2.0
    }

    /// Processes a chunk of mono Float32 PCM samples and returns smoothly damped 3-band metrics.
    public func process(samples: [Float], sampleRate: Double, dt: Double) -> AudioFrameMetrics {
        guard !samples.isEmpty else {
            return stepIdleDecay(dt: dt)
        }
        return samples.withUnsafeBufferPointer { ptr in
            process(pointer: ptr.baseAddress, count: ptr.count, sampleRate: sampleRate, dt: dt)
        }
    }

    /// Zero-copy pointer overload suitable for Core Audio IOProc callbacks.
    public func process(
        pointer: UnsafePointer<Float>?,
        count: Int,
        sampleRate: Double,
        dt: Double
    ) -> AudioFrameMetrics {
        guard let pointer, count > 0, sampleRate > 1000 else {
            return stepIdleDecay(dt: dt)
        }

        let safeDT = min(max(dt, 1.0 / 240.0), 0.12)

        // Append incoming PCM samples into the 1024-sample circular buffer
        for i in 0..<count {
            let s = pointer[i]
            ringBuffer[ringWriteIndex] = s.isFinite ? s : 0
            ringWriteIndex += 1
            if ringWriteIndex >= Self.fftSize {
                ringWriteIndex = 0
                hasFilledRing = true
            }
        }

        // Linearize circular buffer into windowedSamples
        let firstPart = Self.fftSize - ringWriteIndex
        if hasFilledRing {
            for i in 0..<firstPart {
                windowedSamples[i] = ringBuffer[ringWriteIndex + i] * hannWindow[i]
            }
            for i in 0..<ringWriteIndex {
                windowedSamples[firstPart + i] = ringBuffer[i] * hannWindow[firstPart + i]
            }
        } else {
            for i in 0..<Self.fftSize {
                windowedSamples[i] = ringBuffer[i] * hannWindow[i]
            }
        }

        // Check broadband RMS noise gate (~ -58 dBFS)
        var rms: Float = 0
        vDSP_rmsqv(windowedSamples, 1, &rms, vDSP_Length(Self.fftSize))
        let rmsDouble = Double(rms)

        guard rmsDouble > 0.0012 else {
            silenceHoldSeconds += safeDT
            return stepIdleDecay(dt: safeDT)
        }

        silenceHoldSeconds = 0

        // Execute real-to-complex DFT via Accelerate vDSP
        guard let fftSetup else {
            return stepIdleDecay(dt: safeDT)
        }

        for i in 0..<Self.halfFFT {
            realIn[i] = windowedSamples[2 * i]
            imagIn[i] = windowedSamples[2 * i + 1]
        }

        vDSP_DFT_Execute(fftSetup, &realIn, &imagIn, &realOut, &imagOut)

        let normScale = Float(1.0 / Double(Self.fftSize))
        for i in 0..<Self.halfFFT {
            let r = realOut[i] * normScale
            let im = imagOut[i] * normScale
            magnitudes[i] = sqrt(r * r + im * im)
        }

        // Map FFT bins to perceptual frequency bands
        let binHz = sampleRate / Double(Self.fftSize)
        let bassRaw = bandEnergy(fromHz: 28, toHz: 220, binHz: binHz)
        let midRaw = bandEnergy(fromHz: 220, toHz: 2400, binHz: binHz)
        let trebleRaw = bandEnergy(fromHz: 2400, toHz: 11500, binHz: binHz)

        // Adaptive Automatic Gain Control (AGC):
        // Fast upward adaptation so loud tracks never clip; slow downward recovery so quiet acoustic tracks breathe nicely.
        let instantRef = max(bassRaw * 0.95, midRaw * 1.15, trebleRaw * 1.35, 0.015)
        let agcTau = instantRef > agcReference ? 0.25 : 3.2
        let agcAlpha = 1.0 - exp(-safeDT / agcTau)
        agcReference += (instantRef - agcReference) * agcAlpha
        let gainDenom = max(agcReference * 1.35, 0.022)

        // Soft-knee hyperbolic tangent compression keeps light lush and prevents harsh white-outs
        let bassNorm = softKnee(bassRaw / gainDenom, drive: 1.45)
        let midNorm = softKnee((midRaw * 1.15) / gainDenom, drive: 1.50)
        let trebleNorm = softKnee((trebleRaw * 1.35) / gainDenom, drive: 1.55)

        // Asymmetric physical envelope smoothing (silky attack, velvet release — zero blinking!)
        smoothedBass = asymmetricSmooth(current: smoothedBass, target: bassNorm, attackTau: 0.095, releaseTau: 0.46, dt: safeDT)
        smoothedMid = asymmetricSmooth(current: smoothedMid, target: midNorm, attackTau: 0.115, releaseTau: 0.38, dt: safeDT)
        smoothedTreble = asymmetricSmooth(current: smoothedTreble, target: trebleNorm, attackTau: 0.085, releaseTau: 0.28, dt: safeDT)

        // Rhythmic onset swell: measures gentle upward surge over slow harmonic bed
        let rhythmicDrive = smoothedBass * 0.62 + smoothedMid * 0.38
        let floorAlpha = 1.0 - exp(-safeDT / 0.85)
        slowEnergyFloor += (rhythmicDrive - slowEnergyFloor) * floorAlpha
        let rawOnset = max(0.0, (rhythmicDrive - slowEnergyFloor * 0.92) * 2.4)
        let targetBeat = min(1.0, tanh(rawOnset))
        smoothedBeat = asymmetricSmooth(current: smoothedBeat, target: targetBeat, attackTau: 0.065, releaseTau: 0.42, dt: safeDT)

        return currentMetrics()
    }

    /// Gracefully cools all light envelopes back to zero when audio stops or pauses.
    public func stepIdleDecay(dt: Double) -> AudioFrameMetrics {
        let safeDT = min(max(dt, 1.0 / 240.0), 0.15)
        let decay = exp(-safeDT / 0.42)
        smoothedBass *= decay
        smoothedMid *= decay
        smoothedTreble *= decay
        smoothedBeat *= exp(-safeDT / 0.35)
        slowEnergyFloor *= exp(-safeDT / 0.65)

        if smoothedBass < 0.002 { smoothedBass = 0 }
        if smoothedMid < 0.002 { smoothedMid = 0 }
        if smoothedTreble < 0.002 { smoothedTreble = 0 }
        if smoothedBeat < 0.002 { smoothedBeat = 0 }

        return currentMetrics()
    }

    /// Generates a lush, organic 6-second musical preview wave for Settings testing without active audio.
    public static func syntheticDemoMetrics(at elapsed: Double, duration: Double = 6.0) -> AudioFrameMetrics {
        guard elapsed >= 0, elapsed <= duration else { return .silent }
        // Smooth fade-in (0.8s) and velvet fade-out (1.4s)
        let fadeIn = min(1.0, elapsed / 0.85)
        let fadeOut = min(1.0, max(0.0, (duration - elapsed) / 1.4))
        let envelope = smoothstep(fadeIn) * smoothstep(fadeOut)

        let bass = (0.48 + 0.34 * sin(elapsed * 2.2 - 0.4) + 0.14 * sin(elapsed * 4.4)) * envelope
        let mid = (0.44 + 0.30 * sin(elapsed * 3.1 + 0.9) + 0.14 * cos(elapsed * 1.7)) * envelope
        let treble = (0.36 + 0.28 * sin(elapsed * 4.7 + 1.8) + 0.12 * sin(elapsed * 2.5)) * envelope
        let beat = max(0, sin(elapsed * 2.2 - 0.2)) * 0.65 * envelope
        let energy = min(1.0, bass * 0.45 + mid * 0.35 + treble * 0.20)

        return AudioFrameMetrics(
            bass: clamp01(bass),
            mid: clamp01(mid),
            treble: clamp01(treble),
            energy: clamp01(energy),
            beatPulse: clamp01(beat),
            isAudible: energy > 0.005
        )
    }

    private func bandEnergy(fromHz: Double, toHz: Double, binHz: Double) -> Double {
        let lowBin = max(1, Int(floor(fromHz / binHz)))
        let highBin = min(Self.halfFFT - 1, Int(ceil(toHz / binHz)))
        guard highBin >= lowBin else { return 0 }

        var sumSquares: Double = 0
        for bin in lowBin...highBin {
            let m = Double(magnitudes[bin])
            sumSquares += m * m
        }
        // RMS of spectral magnitudes in band — naturally stable across band widths
        return sqrt(sumSquares / Double(highBin - lowBin + 1))
    }

    private func softKnee(_ x: Double, drive: Double) -> Double {
        let clamped = max(0.0, x)
        return min(1.0, tanh(clamped * drive))
    }

    private func asymmetricSmooth(
        current: Double,
        target: Double,
        attackTau: Double,
        releaseTau: Double,
        dt: Double
    ) -> Double {
        let tau = target > current ? attackTau : releaseTau
        let alpha = 1.0 - exp(-dt / tau)
        return current + (target - current) * alpha
    }

    private func currentMetrics() -> AudioFrameMetrics {
        let energy = Self.clamp01(smoothedBass * 0.46 + smoothedMid * 0.36 + smoothedTreble * 0.18)
        let audible = energy > 0.004 || smoothedBeat > 0.004
        return AudioFrameMetrics(
            bass: Self.clamp01(smoothedBass),
            mid: Self.clamp01(smoothedMid),
            treble: Self.clamp01(smoothedTreble),
            energy: energy,
            beatPulse: Self.clamp01(smoothedBeat),
            isAudible: audible
        )
    }

    private static func smoothstep(_ x: Double) -> Double {
        let t = clamp01(x)
        return t * t * (3.0 - 2.0 * t)
    }

    private static func clamp01(_ x: Double) -> Double {
        min(max(x, 0.0), 1.0)
    }
}

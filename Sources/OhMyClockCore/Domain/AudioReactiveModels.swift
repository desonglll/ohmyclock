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
        case .subtle: return 0.70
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

/// Psychoacoustically smoothed 5-voice stereo spatial envelope used to drive multi-bloom organic liquid luminance.
/// Separates Sub-Kick, Bassline, Center Vocals, Left/Right Stereo Instruments, and High-Frequency Air Shimmer
/// with snappy attack (12–22ms) and velvet release (220–360ms) — never harsh strobe spikes.
public struct AudioFrameMetrics: Equatable, Sendable {
    public static let silent = AudioFrameMetrics()

    /// Sub-kick / drum impact (`28–110 Hz`, center-weighted): drives lower-center grounding depth bloom.
    public var subKick: Double
    /// Warm bassline body (`110–280 Hz`): drives broad volumetric under-wash.
    public var bass: Double
    /// Center vocals & lead melody (`280–1400 Hz`, Mid-channel isolated): drives central heart bloom.
    public var vocalCenter: Double
    /// Left-panned guitars, keys & synths (`500–4500 Hz`, Left stereo enhanced): lights up the left bloom.
    public var instrumentLeft: Double
    /// Right-panned guitars, keys & synths (`500–4500 Hz`, Right stereo enhanced): lights up the right bloom.
    public var instrumentRight: Double
    /// High-frequency cymbals, strings & air (`4500–13500 Hz`): drives upper crystalline specular pearl & bezel sheen.
    public var airShimmer: Double
    /// Smooth stereo pan (`-1.0` full left ... `+1.0` full right) for high-frequency air shimmer positioning.
    public var airPan: Double

    /// Aggregated midrange energy (`0...1`) for compatibility and orbital velocity.
    public var mid: Double
    /// Aggregated treble energy (`0...1`) equal to `airShimmer`.
    public var treble: Double
    /// Perceptually weighted overall energy (`0...1`).
    public var energy: Double
    /// Instant rhythmic onset swell (`0...1`) — smooth organic bloom on musical accents, never an abrupt flash.
    public var beatPulse: Double
    /// True while audible signal exceeds the quiet-room noise floor or is gently cooling down.
    public var isAudible: Bool

    public init(
        subKick: Double = 0,
        bass: Double = 0,
        vocalCenter: Double = 0,
        instrumentLeft: Double = 0,
        instrumentRight: Double = 0,
        airShimmer: Double = 0,
        airPan: Double = 0,
        mid: Double = 0,
        treble: Double = 0,
        energy: Double = 0,
        beatPulse: Double = 0,
        isAudible: Bool = false
    ) {
        self.subKick = subKick
        self.bass = bass
        self.vocalCenter = vocalCenter
        self.instrumentLeft = instrumentLeft
        self.instrumentRight = instrumentRight
        self.airShimmer = airShimmer
        self.airPan = airPan
        self.mid = mid
        self.treble = treble
        self.energy = energy
        self.beatPulse = beatPulse
        self.isAudible = isAudible
    }
}

/// Zero-dependency Apple `Accelerate` (`vDSP`) true-stereo dual-channel 1024-point real FFT analyzer.
/// Exploits DFT linearity (`Mid = 0.5*(L+R)`, `Side = 0.5*(L-R)`) from just 2 real FFTs to separate
/// Sub-Kick, Bassline, Center Vocals, Left/Right Stereo Instruments, and High-Frequency Air + Stereo Pan in ~15µs.
public final class AudioSpectrumAnalyzer: @unchecked Sendable {
    public static let fftSize = 1024
    private static let halfFFT = fftSize / 2

    private let fftSetup: vDSP_DFT_Setup?
    private let hannWindow: [Float]

    // Dual-channel circular sample buffers
    private var leftRing: [Float]
    private var rightRing: [Float]
    private var ringWriteIndex: Int = 0
    private var hasFilledRing: Bool = false

    // Reusable scratch buffers (zero heap allocation in Core Audio callback)
    private var windowedL: [Float]
    private var windowedR: [Float]
    private var realInL: [Float]
    private var imagInL: [Float]
    private var realOutL: [Float]
    private var imagOutL: [Float]
    private var realInR: [Float]
    private var imagInR: [Float]
    private var realOutR: [Float]
    private var imagOutR: [Float]

    private var magL: [Float]
    private var magR: [Float]
    private var magMid: [Float]
    private var magSide: [Float]

    // Adaptive AGC & 5-voice asymmetric physical smoothing state
    private var agcReference: Double = 0.055
    private var slowEnergyFloor: Double = 0.0
    private var smoothedSubKick: Double = 0.0
    private var smoothedBass: Double = 0.0
    private var smoothedVocal: Double = 0.0
    private var smoothedInstLeft: Double = 0.0
    private var smoothedInstRight: Double = 0.0
    private var smoothedAir: Double = 0.0
    private var smoothedAirPan: Double = 0.0
    private var smoothedBeat: Double = 0.0

    public init() {
        self.fftSetup = vDSP_DFT_zrop_CreateSetup(nil, vDSP_Length(Self.fftSize), .FORWARD)
        var window = [Float](repeating: 0, count: Self.fftSize)
        vDSP_hann_window(&window, vDSP_Length(Self.fftSize), Int32(vDSP_HANN_NORM))
        self.hannWindow = window

        self.leftRing = [Float](repeating: 0, count: Self.fftSize)
        self.rightRing = [Float](repeating: 0, count: Self.fftSize)
        self.windowedL = [Float](repeating: 0, count: Self.fftSize)
        self.windowedR = [Float](repeating: 0, count: Self.fftSize)

        self.realInL = [Float](repeating: 0, count: Self.halfFFT)
        self.imagInL = [Float](repeating: 0, count: Self.halfFFT)
        self.realOutL = [Float](repeating: 0, count: Self.halfFFT)
        self.imagOutL = [Float](repeating: 0, count: Self.halfFFT)

        self.realInR = [Float](repeating: 0, count: Self.halfFFT)
        self.imagInR = [Float](repeating: 0, count: Self.halfFFT)
        self.realOutR = [Float](repeating: 0, count: Self.halfFFT)
        self.imagOutR = [Float](repeating: 0, count: Self.halfFFT)

        self.magL = [Float](repeating: 0, count: Self.halfFFT)
        self.magR = [Float](repeating: 0, count: Self.halfFFT)
        self.magMid = [Float](repeating: 0, count: Self.halfFFT)
        self.magSide = [Float](repeating: 0, count: Self.halfFFT)
    }

    deinit {
        if let fftSetup {
            vDSP_DFT_DestroySetup(fftSetup)
        }
    }

    public func reset() {
        leftRing = [Float](repeating: 0, count: Self.fftSize)
        rightRing = [Float](repeating: 0, count: Self.fftSize)
        ringWriteIndex = 0
        hasFilledRing = false
        agcReference = 0.055
        slowEnergyFloor = 0
        smoothedSubKick = 0
        smoothedBass = 0
        smoothedVocal = 0
        smoothedInstLeft = 0
        smoothedInstRight = 0
        smoothedAir = 0
        smoothedAirPan = 0
        smoothedBeat = 0
    }

    /// Processes a mono Float32 array (duplicated to stereo for compatibility and unit tests).
    public func process(samples: [Float], sampleRate: Double, dt: Double) -> AudioFrameMetrics {
        guard !samples.isEmpty else {
            return stepIdleDecay(dt: dt)
        }
        return samples.withUnsafeBufferPointer { ptr in
            processStereo(left: ptr.baseAddress, right: ptr.baseAddress, count: ptr.count, sampleRate: sampleRate, dt: dt)
        }
    }

    /// Processes stereo Float32 arrays (for unit tests and stereo PCM pipelines).
    public func processStereo(left: [Float], right: [Float], sampleRate: Double, dt: Double) -> AudioFrameMetrics {
        let count = min(left.count, right.count)
        guard count > 0 else { return stepIdleDecay(dt: dt) }
        return left.withUnsafeBufferPointer { lPtr in
            right.withUnsafeBufferPointer { rPtr in
                processStereo(left: lPtr.baseAddress, right: rPtr.baseAddress, count: count, sampleRate: sampleRate, dt: dt)
            }
        }
    }

    /// Zero-copy mono pointer overload.
    public func process(
        pointer: UnsafePointer<Float>?,
        count: Int,
        sampleRate: Double,
        dt: Double
    ) -> AudioFrameMetrics {
        processStereo(left: pointer, right: pointer, count: count, sampleRate: sampleRate, dt: dt)
    }

    /// Zero-copy dual-channel stereo pointer overload suitable for Core Audio IOProc callbacks.
    public func processStereo(
        left: UnsafePointer<Float>?,
        right: UnsafePointer<Float>?,
        count: Int,
        sampleRate: Double,
        dt: Double
    ) -> AudioFrameMetrics {
        guard let left, count > 0, sampleRate > 1000 else {
            return stepIdleDecay(dt: dt)
        }
        let rightPtr = right ?? left
        let safeDT = min(max(dt, 1.0 / 240.0), 0.12)

        // 1. Append stereo PCM samples into circular buffers
        for i in 0..<count {
            let ls = left[i]
            let rs = rightPtr[i]
            leftRing[ringWriteIndex] = ls.isFinite ? ls : 0
            rightRing[ringWriteIndex] = rs.isFinite ? rs : 0
            ringWriteIndex += 1
            if ringWriteIndex >= Self.fftSize {
                ringWriteIndex = 0
                hasFilledRing = true
            }
        }

        // 2. Linearize circular buffers with Hann window
        let firstPart = Self.fftSize - ringWriteIndex
        if hasFilledRing {
            for i in 0..<firstPart {
                let w = hannWindow[i]
                windowedL[i] = leftRing[ringWriteIndex + i] * w
                windowedR[i] = rightRing[ringWriteIndex + i] * w
            }
            for i in 0..<ringWriteIndex {
                let w = hannWindow[firstPart + i]
                windowedL[firstPart + i] = leftRing[i] * w
                windowedR[firstPart + i] = rightRing[i] * w
            }
        } else {
            for i in 0..<Self.fftSize {
                let w = hannWindow[i]
                windowedL[i] = leftRing[i] * w
                windowedR[i] = rightRing[i] * w
            }
        }

        // 3. Instantaneous RMS silence gate on newest incoming stereo packet (~5ms onset!)
        var recentRMSL: Float = 0
        var recentRMSR: Float = 0
        var winRMSL: Float = 0
        var winRMSR: Float = 0
        vDSP_rmsqv(left, 1, &recentRMSL, vDSP_Length(count))
        vDSP_rmsqv(rightPtr, 1, &recentRMSR, vDSP_Length(count))
        vDSP_rmsqv(windowedL, 1, &winRMSL, vDSP_Length(Self.fftSize))
        vDSP_rmsqv(windowedR, 1, &winRMSR, vDSP_Length(Self.fftSize))
        let rmsDouble = Double(max(recentRMSL, recentRMSR, winRMSL, winRMSR))

        guard rmsDouble > 0.0010, let fftSetup else {
            return stepIdleDecay(dt: safeDT)
        }

        // 4. Execute dual real-to-complex DFTs (Left & Right) via Accelerate vDSP
        for i in 0..<Self.halfFFT {
            realInL[i] = windowedL[2 * i]
            imagInL[i] = windowedL[2 * i + 1]
            realInR[i] = windowedR[2 * i]
            imagInR[i] = windowedR[2 * i + 1]
        }

        vDSP_DFT_Execute(fftSetup, &realInL, &imagInL, &realOutL, &imagOutL)
        vDSP_DFT_Execute(fftSetup, &realInR, &imagInR, &realOutR, &imagOutR)

        // 5. Derive Left, Right, Center(Mid), and Stereo-Width(Side) magnitudes via DFT linearity
        let normScale = Float(1.0 / Double(Self.fftSize))
        for i in 0..<Self.halfFFT {
            let rl = realOutL[i] * normScale
            let il = imagOutL[i] * normScale
            let rr = realOutR[i] * normScale
            let ir = imagOutR[i] * normScale

            let rm = 0.5 * (rl + rr)
            let im = 0.5 * (il + ir)
            let rs = 0.5 * (rl - rr)
            let iside = 0.5 * (il - ir)

            magL[i] = sqrt(rl * rl + il * il)
            magR[i] = sqrt(rr * rr + ir * ir)
            magMid[i] = sqrt(rm * rm + im * im)
            magSide[i] = sqrt(rs * rs + iside * iside)
        }

        // 6. Extract 5 musically distinct voices + stereo spatial separation
        let binHz = sampleRate / Double(Self.fftSize)

        // Voice 1: Sub-Kick (28–110 Hz, center-weighted kick impact)
        let subKickRaw = bandEnergy(in: magMid, fromHz: 28, toHz: 110, binHz: binHz)
        // Voice 2: Bassline body (110–280 Hz)
        let bassBodyRaw = bandEnergy(in: magMid, fromHz: 110, toHz: 280, binHz: binHz)
        // Voice 3: Center Vocals / Lead (280–1400 Hz, center-dominant isolation: Mid minus side bleed)
        let vocalMidRaw = bandEnergy(in: magMid, fromHz: 280, toHz: 1400, binHz: binHz)
        let vocalSideRaw = bandEnergy(in: magSide, fromHz: 280, toHz: 1400, binHz: binHz)
        let vocalCenterRaw = max(0.0, vocalMidRaw - vocalSideRaw * 0.35)

        // Voice 4L & 4R: Stereo Instruments (500–4500 Hz, Left & Right with spatial contrast boost)
        let instLRaw = bandEnergy(in: magL, fromHz: 500, toHz: 4500, binHz: binHz)
        let instRRaw = bandEnergy(in: magR, fromHz: 500, toHz: 4500, binHz: binHz)
        let instLeftEnhanced = instLRaw + max(0.0, instLRaw - instRRaw) * 0.85
        let instRightEnhanced = instRRaw + max(0.0, instRRaw - instLRaw) * 0.85

        // Voice 5: High-Frequency Air / Hi-Hats / Cymbals (4500–13500 Hz) + stereo pan
        let airLRaw = bandEnergy(in: magL, fromHz: 4500, toHz: 13500, binHz: binHz)
        let airRRaw = bandEnergy(in: magR, fromHz: 4500, toHz: 13500, binHz: binHz)
        let airRaw = 0.5 * (airLRaw + airRRaw)
        let targetAirPan = (airRRaw - airLRaw) / max(airLRaw + airRRaw, 1e-5)

        // 7. Adaptive AGC with soft-knee compression so both delicate acoustic tracks and dense mixes shine
        let instantRef = max(
            subKickRaw * 0.85,
            bassBodyRaw * 0.95,
            vocalCenterRaw * 1.15,
            max(instLeftEnhanced, instRightEnhanced) * 1.25,
            airRaw * 1.55,
            0.014
        )
        let agcTau = instantRef > agcReference ? 0.14 : 2.5
        let agcAlpha = 1.0 - exp(-safeDT / agcTau)
        agcReference += (instantRef - agcReference) * agcAlpha
        let gainDenom = max(agcReference * 1.28, 0.019)

        let subKickNorm = softKnee(subKickRaw / gainDenom, drive: 1.55)
        let bassNorm = softKnee((bassBodyRaw * 1.05 + subKickRaw * 0.35) / gainDenom, drive: 1.48)
        let vocalNorm = softKnee((vocalCenterRaw * 1.18) / gainDenom, drive: 1.58)
        let instLNorm = softKnee((instLeftEnhanced * 1.28) / gainDenom, drive: 1.62)
        let instRNorm = softKnee((instRightEnhanced * 1.28) / gainDenom, drive: 1.62)
        let airNorm = softKnee((airRaw * 1.55) / gainDenom, drive: 1.65)

        // 8. Snappy Attack (12–22ms) + Velvet Release (220–360ms) per independent voice!
        smoothedSubKick = asymmetricSmooth(current: smoothedSubKick, target: subKickNorm, attackTau: 0.014, releaseTau: 0.28, dt: safeDT)
        smoothedBass = asymmetricSmooth(current: smoothedBass, target: bassNorm, attackTau: 0.018, releaseTau: 0.36, dt: safeDT)
        smoothedVocal = asymmetricSmooth(current: smoothedVocal, target: vocalNorm, attackTau: 0.020, releaseTau: 0.32, dt: safeDT)
        smoothedInstLeft = asymmetricSmooth(current: smoothedInstLeft, target: instLNorm, attackTau: 0.016, releaseTau: 0.26, dt: safeDT)
        smoothedInstRight = asymmetricSmooth(current: smoothedInstRight, target: instRNorm, attackTau: 0.016, releaseTau: 0.26, dt: safeDT)
        smoothedAir = asymmetricSmooth(current: smoothedAir, target: airNorm, attackTau: 0.014, releaseTau: 0.22, dt: safeDT)

        let panAlpha = 1.0 - exp(-safeDT / 0.09)
        smoothedAirPan += (min(max(targetAirPan, -1.0), 1.0) - smoothedAirPan) * panAlpha

        // Rhythmic accent bloom driven by instant sub-kick + vocal onset over slow energy floor
        let rhythmicDrive = subKickNorm * 0.52 + bassNorm * 0.24 + vocalNorm * 0.24
        let floorAlpha = 1.0 - exp(-safeDT / 0.60)
        slowEnergyFloor += (rhythmicDrive - slowEnergyFloor) * floorAlpha
        let rawOnset = max(0.0, (rhythmicDrive - slowEnergyFloor * 0.88) * 2.6)
        let targetBeat = min(1.0, tanh(rawOnset))
        smoothedBeat = asymmetricSmooth(current: smoothedBeat, target: targetBeat, attackTau: 0.011, releaseTau: 0.28, dt: safeDT)

        return currentMetrics()
    }

    /// Gracefully cools all 5 voice envelopes back to zero when audio stops or pauses.
    public func stepIdleDecay(dt: Double) -> AudioFrameMetrics {
        let safeDT = min(max(dt, 1.0 / 240.0), 0.15)
        let decay = exp(-safeDT / 0.36)
        smoothedSubKick *= exp(-safeDT / 0.28)
        smoothedBass *= decay
        smoothedVocal *= decay
        smoothedInstLeft *= exp(-safeDT / 0.30)
        smoothedInstRight *= exp(-safeDT / 0.30)
        smoothedAir *= exp(-safeDT / 0.24)
        smoothedAirPan *= exp(-safeDT / 0.45)
        smoothedBeat *= exp(-safeDT / 0.28)
        slowEnergyFloor *= exp(-safeDT / 0.60)

        if smoothedSubKick < 0.002 { smoothedSubKick = 0 }
        if smoothedBass < 0.002 { smoothedBass = 0 }
        if smoothedVocal < 0.002 { smoothedVocal = 0 }
        if smoothedInstLeft < 0.002 { smoothedInstLeft = 0 }
        if smoothedInstRight < 0.002 { smoothedInstRight = 0 }
        if smoothedAir < 0.002 { smoothedAir = 0 }
        if smoothedBeat < 0.002 { smoothedBeat = 0 }

        return currentMetrics()
    }

    /// Generates a lush 6-second multi-voice stereo preview wave showcasing independent kick, vocal, left/right instrument, and air pearls.
    public static func syntheticDemoMetrics(at elapsed: Double, duration: Double = 6.0) -> AudioFrameMetrics {
        guard elapsed >= 0, elapsed <= duration else { return .silent }
        let fadeIn = min(1.0, elapsed / 0.65)
        let fadeOut = min(1.0, max(0.0, (duration - elapsed) / 1.3))
        let envelope = smoothstep(fadeIn) * smoothstep(fadeOut)

        let kick = max(0, pow(max(0, sin(elapsed * 3.14)), 2.2)) * 0.85 * envelope
        let bass = (0.38 + 0.32 * sin(elapsed * 2.0 - 0.3)) * envelope
        let vocal = (0.36 + 0.44 * sin(elapsed * 1.65 + 0.5) * sin(elapsed * 1.65 + 0.5)) * envelope
        // Alternating left / right stereo phrases so the user immediately sees spatial multi-bloom separation!
        let leftInst = max(0, sin(elapsed * 2.35)) * 0.82 * envelope
        let rightInst = max(0, sin(elapsed * 2.35 + .pi)) * 0.82 * envelope
        let air = (0.28 + 0.45 * pow(max(0, sin(elapsed * 5.2 + 0.8)), 2.0)) * envelope
        let airPan = sin(elapsed * 1.9)
        let mid = clamp01(max(vocal, (leftInst + rightInst) * 0.65))
        let energy = clamp01(kick * 0.28 + bass * 0.22 + vocal * 0.22 + max(leftInst, rightInst) * 0.16 + air * 0.12)

        return AudioFrameMetrics(
            subKick: clamp01(kick),
            bass: clamp01(bass),
            vocalCenter: clamp01(vocal),
            instrumentLeft: clamp01(leftInst),
            instrumentRight: clamp01(rightInst),
            airShimmer: clamp01(air),
            airPan: airPan,
            mid: mid,
            treble: clamp01(air),
            energy: energy,
            beatPulse: clamp01(kick * 0.82),
            isAudible: energy > 0.005
        )
    }

    private func bandEnergy(in spectrum: [Float], fromHz: Double, toHz: Double, binHz: Double) -> Double {
        let lowBin = max(1, Int(floor(fromHz / binHz)))
        let highBin = min(Self.halfFFT - 1, Int(ceil(toHz / binHz)))
        guard highBin >= lowBin else { return 0 }

        var sumSquares: Double = 0
        for bin in lowBin...highBin {
            let m = Double(spectrum[bin])
            sumSquares += m * m
        }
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
        let midCombined = Self.clamp01(max(smoothedVocal, (smoothedInstLeft + smoothedInstRight) * 0.65))
        let bassCombined = Self.clamp01(max(smoothedBass, smoothedSubKick * 0.92))
        let energy = Self.clamp01(
            smoothedSubKick * 0.24
                + smoothedBass * 0.18
                + smoothedVocal * 0.24
                + max(smoothedInstLeft, smoothedInstRight) * 0.20
                + smoothedAir * 0.14
        )
        let audible = energy > 0.004 || smoothedBeat > 0.004 || smoothedInstLeft > 0.01 || smoothedInstRight > 0.01
        return AudioFrameMetrics(
            subKick: Self.clamp01(smoothedSubKick),
            bass: bassCombined,
            vocalCenter: Self.clamp01(smoothedVocal),
            instrumentLeft: Self.clamp01(smoothedInstLeft),
            instrumentRight: Self.clamp01(smoothedInstRight),
            airShimmer: Self.clamp01(smoothedAir),
            airPan: min(max(smoothedAirPan, -1.0), 1.0),
            mid: midCombined,
            treble: Self.clamp01(smoothedAir),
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

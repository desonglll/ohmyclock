import AppKit
import AudioToolbox
import CoreAudio
import Foundation
import Observation
import os

/// Thread-safe handoff box between the Core Audio DSP queue and the MainActor 30 fps visual clock.
private final class AudioSharedState: @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock()
    private var latestMetrics: AudioFrameMetrics = .silent
    private var lastCallbackTime: CFAbsoluteTime = 0
    private var wasAudible: Bool = false

    func update(metrics: AudioFrameMetrics, now: CFAbsoluteTime) -> Bool {
        lock.withLock {
            let becameAudible = metrics.isAudible && !wasAudible
            latestMetrics = metrics
            lastCallbackTime = now
            wasAudible = metrics.isAudible
            return becameAudible
        }
    }

    func snapshot() -> (metrics: AudioFrameMetrics, lastCallbackTime: CFAbsoluteTime) {
        lock.withLock {
            (latestMetrics, lastCallbackTime)
        }
    }

    func reset() {
        lock.withLock {
            latestMetrics = .silent
            lastCallbackTime = 0
            wasAudible = false
        }
    }
}

/// Captures system-wide macOS audio output locally in real time using Apple's Core Audio Process Tap API (macOS 14.2+),
/// requiring only lightweight "System Audio Recording Only" permission (no Screen Recording, no virtual audio drivers).
/// Never records, stores, or transmits audio — only computes smoothed 3-band spectral envelopes for ambient light.
@MainActor
@Observable
public final class SystemAudioMonitorService {
    public private(set) var status: AudioCaptureStatus = .idle
    public private(set) var metrics: AudioFrameMetrics = .silent
    /// Monotonically advancing orbital fluid phase driven by audio midrange & bass energy.
    public private(set) var phase: Double = 0
    public private(set) var isPreviewActive: Bool = false

    private var isEnabled: Bool = false
    private let dspQueue = DispatchQueue(label: "com.ohmyclock.audio.dsp", qos: .userInteractive)
    private let sharedState = AudioSharedState()
    private let analyzer = AudioSpectrumAnalyzer()

    // Core Audio hardware handles (managed exclusively on MainActor lifecycle)
    private var tapObjectID: AudioObjectID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID: AudioObjectID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private var outputDeviceListenerBlock: AudioObjectPropertyListenerBlock?
    private var rebuildTask: Task<Void, Never>?

    // 30 fps active-only visual refresh timer (0 fps / zero CPU when silent or disabled)
    private var renderTimer: Timer?
    private var lastRenderTime: CFAbsoluteTime = 0
    private var previewStartTime: CFAbsoluteTime?
    private let previewDuration: Double = 6.0

    public init() {}

    public func configure(enabled: Bool) {
        guard enabled != isEnabled || (enabled && status != .active) else { return }
        isEnabled = enabled
        if enabled {
            startCapture()
        } else {
            stop()
        }
    }

    /// Plays a lush 6-second synthetic musical wave so the user can preview each theme's light choreography immediately.
    public func triggerPreview() {
        previewStartTime = CFAbsoluteTimeGetCurrent()
        isPreviewActive = true
        ensureRenderTimerRunning()
    }

    /// Opens macOS System Settings directly to Privacy & Security → System Audio Recording Only.
    public func openSystemAudioSettings() {
        let candidates = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        ]
        for urlString in candidates {
            if let url = URL(string: urlString), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    public func stop() {
        isEnabled = false
        previewStartTime = nil
        isPreviewActive = false
        rebuildTask?.cancel()
        rebuildTask = nil
        stopRenderTimer()
        removeDefaultOutputDeviceListener()
        teardownCoreAudioPipeline()
        sharedState.reset()
        dspQueue.async { [analyzer] in
            analyzer.reset()
        }
        metrics = .silent
        status = .idle
    }

    // MARK: - Core Audio Process Tap Pipeline (macOS 14.2+)

    private func startCapture() {
        teardownCoreAudioPipeline()
        sharedState.reset()

        guard #available(macOS 14.2, *) else {
            status = .unsupportedOS
            return
        }

        // 1. Create a private, unmuted global mono mixdown tap across all system audio processes
        let tapDescription = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        tapDescription.name = "ohmyclock Ambient Audio"
        tapDescription.isPrivate = true
        tapDescription.muteBehavior = .unmuted

        var createdTapID = AudioObjectID(kAudioObjectUnknown)
        let tapStatus = AudioHardwareCreateProcessTap(tapDescription, &createdTapID)
        guard tapStatus == noErr, createdTapID != AudioObjectID(kAudioObjectUnknown) else {
            status = .permissionDenied
            return
        }
        self.tapObjectID = createdTapID

        let tapUUID = readTapUID(tapID: createdTapID) ?? tapDescription.uuid.uuidString
        let detectedSampleRate = readTapSampleRate(tapID: createdTapID) ?? 48_000.0

        // 2. Build a private Aggregate Device bound to the default output clock + our Process Tap
        var aggregateDesc: [String: Any] = [
            kAudioAggregateDeviceNameKey: "ohmyclock-audio-tap",
            kAudioAggregateDeviceUIDKey: "com.ohmyclock.tap.\(UUID().uuidString)",
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapDriftCompensationKey: true,
                    kAudioSubTapUIDKey: tapUUID
                ]
            ]
        ]

        if let outputUID = readDefaultOutputDeviceUID() {
            aggregateDesc[kAudioAggregateDeviceMainSubDeviceKey] = outputUID
            aggregateDesc[kAudioAggregateDeviceClockDeviceKey] = outputUID
            aggregateDesc[kAudioAggregateDeviceSubDeviceListKey] = [
                [kAudioSubDeviceUIDKey: outputUID]
            ]
        }

        var createdAggregateID = AudioObjectID(kAudioObjectUnknown)
        let aggStatus = AudioHardwareCreateAggregateDevice(aggregateDesc as CFDictionary, &createdAggregateID)
        guard aggStatus == noErr, createdAggregateID != AudioObjectID(kAudioObjectUnknown) else {
            teardownCoreAudioPipeline()
            status = .error("Aggregate device failed (\(aggStatus))")
            return
        }
        self.aggregateDeviceID = createdAggregateID

        // 3. Attach a non-blocking IOProc created in a `nonisolated` factory so Swift 6 NEVER emits
        // a `@MainActor` executor check inside the Core Audio background callback thread.
        let ioBlock = Self.makeIOProcBlock(
            shared: sharedState,
            analyzer: analyzer,
            sampleRate: detectedSampleRate,
            onBecameAudible: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.ensureRenderTimerRunning()
                }
            }
        )

        var createdIOProcID: AudioDeviceIOProcID?
        let ioStatus = AudioDeviceCreateIOProcIDWithBlock(&createdIOProcID, createdAggregateID, dspQueue, ioBlock)

        guard ioStatus == noErr, let createdIOProcID else {
            teardownCoreAudioPipeline()
            status = .error("IOProc failed (\(ioStatus))")
            return
        }
        self.ioProcID = createdIOProcID

        let startStatus = AudioDeviceStart(createdAggregateID, createdIOProcID)
        guard startStatus == noErr else {
            teardownCoreAudioPipeline()
            status = .permissionDenied
            return
        }

        status = .active
        installDefaultOutputDeviceListener()
    }

    /// `nonisolated` factory guarantees the Core Audio C-block has zero `@MainActor` isolation assertions in Swift 6.
    private nonisolated static func makeIOProcBlock(
        shared: AudioSharedState,
        analyzer: AudioSpectrumAnalyzer,
        sampleRate: Double,
        onBecameAudible: @escaping @Sendable () -> Void
    ) -> AudioDeviceIOBlock {
        var lastDSPTimestamp: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()
        var scratchMono: [Float] = []

        return { _, inInputData, _, _, _ in
            let now = CFAbsoluteTimeGetCurrent()
            let dt = max(1.0 / 240.0, min(0.12, now - lastDSPTimestamp))
            lastDSPTimestamp = now

            let bufferList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inInputData))
            var processedMetrics: AudioFrameMetrics?

            for audioBuffer in bufferList {
                guard let rawData = audioBuffer.mData, audioBuffer.mDataByteSize >= MemoryLayout<Float>.size else {
                    continue
                }
                let floatCount = Int(audioBuffer.mDataByteSize) / MemoryLayout<Float>.size
                let channels = max(1, Int(audioBuffer.mNumberChannels))
                let floatPtr = rawData.assumingMemoryBound(to: Float.self)

                if channels == 1 {
                    processedMetrics = analyzer.process(
                        pointer: floatPtr,
                        count: floatCount,
                        sampleRate: sampleRate,
                        dt: dt
                    )
                } else {
                    let frameCount = floatCount / channels
                    if scratchMono.count < frameCount {
                        scratchMono = [Float](repeating: 0, count: frameCount)
                    }
                    let invChannels = 1.0 / Float(channels)
                    for f in 0..<frameCount {
                        var sum: Float = 0
                        let base = f * channels
                        for ch in 0..<channels {
                            sum += floatPtr[base + ch]
                        }
                        scratchMono[f] = sum * invChannels
                    }
                    processedMetrics = scratchMono.withUnsafeBufferPointer { monoPtr in
                        analyzer.process(
                            pointer: monoPtr.baseAddress,
                            count: frameCount,
                            sampleRate: sampleRate,
                            dt: dt
                        )
                    }
                }
                break
            }

            let resolved = processedMetrics ?? analyzer.stepIdleDecay(dt: dt)
            let becameAudible = shared.update(metrics: resolved, now: now)
            if becameAudible {
                onBecameAudible()
            }
        }
    }

    private func teardownCoreAudioPipeline() {
        if aggregateDeviceID != AudioObjectID(kAudioObjectUnknown) {
            if let ioProcID {
                _ = AudioDeviceStop(aggregateDeviceID, ioProcID)
                _ = AudioDeviceDestroyIOProcID(aggregateDeviceID, ioProcID)
                self.ioProcID = nil
            }
            _ = AudioHardwareDestroyAggregateDevice(aggregateDeviceID)
            aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
        }
        if tapObjectID != AudioObjectID(kAudioObjectUnknown) {
            if #available(macOS 14.2, *) {
                _ = AudioHardwareDestroyProcessTap(tapObjectID)
            }
            tapObjectID = AudioObjectID(kAudioObjectUnknown)
        }
    }

    // MARK: - Default Output Device Hot-Swap (AirPods / Speakers / Display)

    private func installDefaultOutputDeviceListener() {
        guard outputDeviceListenerBlock == nil else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block = Self.makeOutputDeviceListenerBlock { [weak self] in
            Task { @MainActor [weak self] in
                self?.schedulePipelineRebuild()
            }
        }
        let err = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            dspQueue,
            block
        )
        if err == noErr {
            outputDeviceListenerBlock = block
        }
    }

    private nonisolated static func makeOutputDeviceListenerBlock(
        onChanged: @escaping @Sendable () -> Void
    ) -> AudioObjectPropertyListenerBlock {
        return { _, _ in
            onChanged()
        }
    }

    private func removeDefaultOutputDeviceListener() {
        guard let block = outputDeviceListenerBlock else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectRemovePropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            dspQueue,
            block
        )
        outputDeviceListenerBlock = nil
    }

    private func schedulePipelineRebuild() {
        guard isEnabled else { return }
        rebuildTask?.cancel()
        rebuildTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled, let self, self.isEnabled else { return }
            self.startCapture()
        }
    }

    // MARK: - Active-Only 30 fps Visual Envelope Pump

    private func ensureRenderTimerRunning() {
        guard renderTimer == nil else { return }
        lastRenderTime = CFAbsoluteTimeGetCurrent()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepVisualFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        renderTimer = timer
    }

    private func stopRenderTimer() {
        renderTimer?.invalidate()
        renderTimer = nil
    }

    private func stepVisualFrame() {
        let now = CFAbsoluteTimeGetCurrent()
        let dt = min(max(now - lastRenderTime, 1.0 / 120.0), 0.10)
        lastRenderTime = now

        let snap = sharedState.snapshot()
        let liveFresh = isEnabled && (now - snap.lastCallbackTime) < 0.25 && snap.metrics.isAudible

        var targetMetrics: AudioFrameMetrics
        if liveFresh {
            targetMetrics = snap.metrics
            // Real music automatically supersedes preview wave
            if previewStartTime != nil {
                previewStartTime = nil
                isPreviewActive = false
            }
        } else if let previewStart = previewStartTime {
            let elapsed = now - previewStart
            if elapsed <= previewDuration {
                targetMetrics = AudioSpectrumAnalyzer.syntheticDemoMetrics(at: elapsed, duration: previewDuration)
                isPreviewActive = true
            } else {
                previewStartTime = nil
                isPreviewActive = false
                targetMetrics = decayMetrics(metrics, dt: dt)
            }
        } else {
            targetMetrics = decayMetrics(metrics, dt: dt)
        }

        // Extra gentle main-thread visual interpolation guarantees silky 30 fps curves
        let blend = 1.0 - exp(-dt / 0.055)
        let nextBass = metrics.bass + (targetMetrics.bass - metrics.bass) * blend
        let nextMid = metrics.mid + (targetMetrics.mid - metrics.mid) * blend
        let nextTreble = metrics.treble + (targetMetrics.treble - metrics.treble) * blend
        let nextBeat = metrics.beatPulse + (targetMetrics.beatPulse - metrics.beatPulse) * blend
        let nextEnergy = min(1.0, nextBass * 0.46 + nextMid * 0.36 + nextTreble * 0.18)
        let stillVisible = nextEnergy > 0.004 || nextBeat > 0.004 || isPreviewActive

        if stillVisible {
            // Advance continuous silk orbital phase smoothly (never snaps backwards)
            let angularVelocity = 0.26 + nextMid * 0.62 + nextBass * 0.38 + nextBeat * 0.22
            phase += dt * angularVelocity
            if phase > 10_000.0 {
                phase.formTruncatingRemainder(dividingBy: .pi * 2.0)
            }
            metrics = AudioFrameMetrics(
                bass: nextBass,
                mid: nextMid,
                treble: nextTreble,
                energy: nextEnergy,
                beatPulse: nextBeat,
                isAudible: true
            )
        } else {
            metrics = .silent
            stopRenderTimer()
        }
    }

    private func decayMetrics(_ current: AudioFrameMetrics, dt: Double) -> AudioFrameMetrics {
        let decay = exp(-dt / 0.36)
        let bass = current.bass * decay
        let mid = current.mid * decay
        let treble = current.treble * decay
        let beat = current.beatPulse * exp(-dt / 0.28)
        let energy = bass * 0.46 + mid * 0.36 + treble * 0.18
        if energy < 0.003 && beat < 0.003 {
            return .silent
        }
        return AudioFrameMetrics(
            bass: bass,
            mid: mid,
            treble: treble,
            energy: energy,
            beatPulse: beat,
            isAudible: true
        )
    }

    // MARK: - Core Audio Property Helpers

    private func readDefaultOutputDeviceUID() -> String? {
        var deviceID = AudioObjectID(kAudioObjectUnknown)
        var dataSize = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let err = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &deviceID
        )
        guard err == noErr, deviceID != AudioObjectID(kAudioObjectUnknown) else { return nil }

        var uidAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfUID: Unmanaged<CFString>?
        var uidSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let uidErr = AudioObjectGetPropertyData(deviceID, &uidAddress, 0, nil, &uidSize, &cfUID)
        guard uidErr == noErr, let unwrapped = cfUID?.takeRetainedValue() else { return nil }
        return unwrapped as String
    }

    private func readTapUID(tapID: AudioObjectID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfUID: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let err = AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &cfUID)
        guard err == noErr, let unwrapped = cfUID?.takeRetainedValue() else { return nil }
        return unwrapped as String
    }

    private func readTapSampleRate(tapID: AudioObjectID) -> Double? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var asbd = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        let err = AudioObjectGetPropertyData(tapID, &address, 0, nil, &size, &asbd)
        guard err == noErr, asbd.mSampleRate > 1000 else { return nil }
        return asbd.mSampleRate
    }
}

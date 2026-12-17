import AppKit
import AudioToolbox
import CoreAudio
import Foundation
import Observation
import os

/// Thread-safe handoff box between the Core Audio DSP queue and the MainActor visual pump.
/// Tracks `isRenderPumpRunning` directly so the visual pump can NEVER miss a wakeup after silence, sleep, or stall.
private final class AudioSharedState: @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock()
    private var latestMetrics: AudioFrameMetrics = .silent
    private var lastCallbackTime: CFAbsoluteTime = 0
    private var isRenderPumpRunning: Bool = false
    private var lastWakeupDispatchTime: CFAbsoluteTime = 0

    func update(metrics: AudioFrameMetrics, now: CFAbsoluteTime) -> Bool {
        lock.withLock {
            latestMetrics = metrics
            lastCallbackTime = now
            guard metrics.isAudible && !isRenderPumpRunning else {
                return false
            }
            if (now - lastWakeupDispatchTime) >= 0.12 {
                lastWakeupDispatchTime = now
                return true
            }
            return false
        }
    }

    func setRenderPumpRunning(_ running: Bool) {
        lock.withLock {
            isRenderPumpRunning = running
            if !running {
                lastWakeupDispatchTime = 0
            }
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
            lastWakeupDispatchTime = 0
        }
    }
}

/// Captures system-wide macOS audio output locally in real time using Apple's Core Audio Process Tap API (macOS 14.2+),
/// requiring only lightweight "System Audio Recording Only" permission (no Screen Recording, no virtual audio drivers).
/// Self-heals automatically across Mac sleep/wake, AirPods/speaker switches, sample-rate changes, and `coreaudiod` resets.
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
    private var activeOutputDeviceUID: String?
    private var pipelineStartTime: CFAbsoluteTime = 0

    // System & device lifecycle listeners for zero-intervention auto-recovery
    private var outputDeviceListenerBlock: AudioObjectPropertyListenerBlock?
    private var serviceRestartListenerBlock: AudioObjectPropertyListenerBlock?
    private var aggregateHealthListenerBlock: AudioObjectPropertyListenerBlock?
    private var wakeObserver: NSObjectProtocol?
    private var watchdogTimer: Timer?
    private var rebuildTask: Task<Void, Never>?

    // Active-only 60 fps visual pump (0 fps / zero CPU when silent or disabled)
    private var renderTimer: Timer?
    private var lastRenderTime: CFAbsoluteTime = 0
    private var previewStartTime: CFAbsoluteTime?
    private let previewDuration: Double = 6.0

    public init() {}

    public func configure(enabled: Bool) {
        guard enabled != isEnabled || (enabled && status != .active) else { return }
        isEnabled = enabled
        if enabled {
            installSystemLifecycleObservers()
            startWatchdogTimer()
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
        stopWatchdogTimer()
        stopRenderTimer()
        removeSystemLifecycleObservers()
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
        pipelineStartTime = CFAbsoluteTimeGetCurrent()

        guard #available(macOS 14.2, *) else {
            status = .unsupportedOS
            return
        }

        // 1. Create a private, unmuted global TRUE STEREO tap across all system audio processes
        // so we can separate Sub-Kick, Bass, Center Vocals, Left/Right Stereo Instruments, and Air Pan.
        let tapDescription = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        tapDescription.name = "ohmyclock Stereo Ambient Audio"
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
        let outputUID = readDefaultOutputDeviceUID()
        self.activeOutputDeviceUID = outputUID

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

        if let outputUID {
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

        // Request a small hardware IO buffer (~256 frames / ~5.3ms at 48kHz) when supported for ultra-low latency
        configureLowLatencyBufferSize(deviceID: createdAggregateID, desiredFrames: 256)

        // 3. Attach a non-blocking IOProc created in a `nonisolated` factory so Swift 6 NEVER emits
        // a `@MainActor` executor check inside the Core Audio background callback thread.
        let ioBlock = Self.makeIOProcBlock(
            shared: sharedState,
            analyzer: analyzer,
            sampleRate: detectedSampleRate,
            onNeedsWakeup: { [weak self] in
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

        installAggregateHealthListeners(deviceID: createdAggregateID)
        status = .active
    }

    /// `nonisolated` factory guarantees the Core Audio C-block has zero `@MainActor` isolation assertions in Swift 6.
    private nonisolated static func makeIOProcBlock(
        shared: AudioSharedState,
        analyzer: AudioSpectrumAnalyzer,
        sampleRate: Double,
        onNeedsWakeup: @escaping @Sendable () -> Void
    ) -> AudioDeviceIOBlock {
        var lastDSPTimestamp: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()
        var scratchLeft: [Float] = []
        var scratchRight: [Float] = []

        return { _, inInputData, _, _, _ in
            let now = CFAbsoluteTimeGetCurrent()
            let dt = max(1.0 / 240.0, min(0.12, now - lastDSPTimestamp))
            lastDSPTimestamp = now

            let bufferList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inInputData))
            var processedMetrics: AudioFrameMetrics?

            // Case 1: Non-interleaved stereo (2 separate mono buffers: [0] = Left, [1] = Right)
            if bufferList.count >= 2,
               let leftRaw = bufferList[0].mData,
               let rightRaw = bufferList[1].mData,
               bufferList[0].mDataByteSize >= MemoryLayout<Float>.size,
               bufferList[1].mDataByteSize >= MemoryLayout<Float>.size,
               bufferList[0].mNumberChannels == 1,
               bufferList[1].mNumberChannels == 1 {
                let leftCount = Int(bufferList[0].mDataByteSize) / MemoryLayout<Float>.size
                let rightCount = Int(bufferList[1].mDataByteSize) / MemoryLayout<Float>.size
                let frameCount = min(leftCount, rightCount)
                processedMetrics = analyzer.processStereo(
                    left: leftRaw.assumingMemoryBound(to: Float.self),
                    right: rightRaw.assumingMemoryBound(to: Float.self),
                    count: frameCount,
                    sampleRate: sampleRate,
                    dt: dt
                )
            } else {
                // Case 2: Interleaved stereo/multi-channel or single mono buffer
                for audioBuffer in bufferList {
                    guard let rawData = audioBuffer.mData, audioBuffer.mDataByteSize >= MemoryLayout<Float>.size else {
                        continue
                    }
                    let floatCount = Int(audioBuffer.mDataByteSize) / MemoryLayout<Float>.size
                    let channels = max(1, Int(audioBuffer.mNumberChannels))
                    let floatPtr = rawData.assumingMemoryBound(to: Float.self)

                    if channels == 1 {
                        processedMetrics = analyzer.processStereo(
                            left: floatPtr,
                            right: floatPtr,
                            count: floatCount,
                            sampleRate: sampleRate,
                            dt: dt
                        )
                    } else {
                        let frameCount = floatCount / channels
                        if scratchLeft.count < frameCount {
                            scratchLeft = [Float](repeating: 0, count: frameCount)
                            scratchRight = [Float](repeating: 0, count: frameCount)
                        }
                        for f in 0..<frameCount {
                            let base = f * channels
                            scratchLeft[f] = floatPtr[base]
                            scratchRight[f] = floatPtr[base + 1]
                        }
                        processedMetrics = scratchLeft.withUnsafeBufferPointer { lPtr in
                            scratchRight.withUnsafeBufferPointer { rPtr in
                                analyzer.processStereo(
                                    left: lPtr.baseAddress,
                                    right: rPtr.baseAddress,
                                    count: frameCount,
                                    sampleRate: sampleRate,
                                    dt: dt
                                )
                            }
                        }
                    }
                    break
                }
            }

            let resolved = processedMetrics ?? analyzer.stepIdleDecay(dt: dt)
            if shared.update(metrics: resolved, now: now) {
                onNeedsWakeup()
            }
        }
    }

    private func teardownCoreAudioPipeline() {
        removeAggregateHealthListeners()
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
        activeOutputDeviceUID = nil
    }

    // MARK: - Self-Healing Lifecycle Observers & Watchdog

    private func installSystemLifecycleObservers() {
        // 1. Default output device hot-swap (AirPods / Speakers / Monitor / USB DAC)
        if outputDeviceListenerBlock == nil {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            let block = Self.makePropertyListenerBlock { [weak self] in
                Task { @MainActor [weak self] in
                    self?.schedulePipelineRebuild(delayMs: 280)
                }
            }
            if AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, dspQueue, block) == noErr {
                outputDeviceListenerBlock = block
            }
        }

        // 2. `coreaudiod` daemon restart recovery
        if serviceRestartListenerBlock == nil {
            var restartAddress = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyServiceRestarted,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            let block = Self.makePropertyListenerBlock { [weak self] in
                Task { @MainActor [weak self] in
                    self?.schedulePipelineRebuild(delayMs: 650)
                }
            }
            if AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &restartAddress, dspQueue, block) == noErr {
                serviceRestartListenerBlock = block
            }
        }

        // 3. Mac sleep / wake recovery (Core Audio private taps frequently stall across overnight sleep)
        if wakeObserver == nil {
            wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.schedulePipelineRebuild(delayMs: 750)
                }
            }
        }
    }

    private func removeSystemLifecycleObservers() {
        if let block = outputDeviceListenerBlock {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            _ = AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, dspQueue, block)
            outputDeviceListenerBlock = nil
        }
        if let block = serviceRestartListenerBlock {
            var restartAddress = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyServiceRestarted,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            _ = AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &restartAddress, dspQueue, block)
            serviceRestartListenerBlock = nil
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }
    }

    private func installAggregateHealthListeners(deviceID: AudioObjectID) {
        removeAggregateHealthListeners()
        let block = Self.makePropertyListenerBlock { [weak self] in
            Task { @MainActor [weak self] in
                self?.schedulePipelineRebuild(delayMs: 320)
            }
        }
        var srAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var aliveAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsAlive,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let err1 = AudioObjectAddPropertyListenerBlock(deviceID, &srAddress, dspQueue, block)
        let err2 = AudioObjectAddPropertyListenerBlock(deviceID, &aliveAddress, dspQueue, block)
        if err1 == noErr || err2 == noErr {
            aggregateHealthListenerBlock = block
        }
    }

    private func removeAggregateHealthListeners() {
        guard let block = aggregateHealthListenerBlock, aggregateDeviceID != AudioObjectID(kAudioObjectUnknown) else {
            aggregateHealthListenerBlock = nil
            return
        }
        var srAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var aliveAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsAlive,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        _ = AudioObjectRemovePropertyListenerBlock(aggregateDeviceID, &srAddress, dspQueue, block)
        _ = AudioObjectRemovePropertyListenerBlock(aggregateDeviceID, &aliveAddress, dspQueue, block)
        aggregateHealthListenerBlock = nil
    }

    private nonisolated static func makePropertyListenerBlock(
        onChanged: @escaping @Sendable () -> Void
    ) -> AudioObjectPropertyListenerBlock {
        return { _, _ in
            onChanged()
        }
    }

    /// Lightweight 3-second health watchdog that automatically detects silent IOProc stalls
    /// (e.g. Bluetooth reconnects, sleep/wake races, HDMI audio resets) and rebuilds the tap seamlessly.
    private func startWatchdogTimer() {
        guard watchdogTimer == nil else { return }
        let timer = Timer(timeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkPipelineHealth()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        watchdogTimer = timer
    }

    private func stopWatchdogTimer() {
        watchdogTimer?.invalidate()
        watchdogTimer = nil
    }

    private func checkPipelineHealth() {
        guard isEnabled, rebuildTask == nil else { return }
        let now = CFAbsoluteTimeGetCurrent()

        // 1. Recover from transient non-permission errors (e.g. output device briefly absent on wake)
        if case .error = status {
            schedulePipelineRebuild(delayMs: 250)
            return
        }
        guard status == .active else { return }

        // 2. Detect default output device drift that slipped past notifications
        let currentOutputUID = readDefaultOutputDeviceUID()
        if currentOutputUID != activeOutputDeviceUID {
            schedulePipelineRebuild(delayMs: 200)
            return
        }

        // 3. Detect Core Audio IOProc stall: a healthy active aggregate device fires IOProc continuously (~45-90 Hz).
        let snap = sharedState.snapshot()
        let timeSinceStart = now - pipelineStartTime
        if timeSinceStart > 3.5 {
            let stalled = (snap.lastCallbackTime == 0) || ((now - snap.lastCallbackTime) > 2.5)
            if stalled {
                schedulePipelineRebuild(delayMs: 180)
                return
            }
        }

        // 4. Safety net: if audio is audible right now and renderTimer is nil, immediately wake it.
        if snap.metrics.isAudible && (now - snap.lastCallbackTime) < 0.4 && renderTimer == nil {
            ensureRenderTimerRunning()
        }
    }

    private func schedulePipelineRebuild(delayMs: UInt64) {
        guard isEnabled else { return }
        rebuildTask?.cancel()
        rebuildTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delayMs * 1_000_000)
            guard !Task.isCancelled, let self, self.isEnabled else { return }
            self.rebuildTask = nil
            self.startCapture()
        }
    }

    // MARK: - Active-Only 60 fps Low-Latency Visual Pump

    private func ensureRenderTimerRunning() {
        guard renderTimer == nil else { return }
        sharedState.setRenderPumpRunning(true)
        lastRenderTime = CFAbsoluteTimeGetCurrent()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepVisualFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        renderTimer = timer
        // Render first frame immediately on the very tick audio arrives (0ms initial wait!)
        stepVisualFrame()
    }

    private func stopRenderTimer() {
        renderTimer?.invalidate()
        renderTimer = nil
        sharedState.setRenderPumpRunning(false)
    }

    private func stepVisualFrame() {
        let now = CFAbsoluteTimeGetCurrent()
        let dt = min(max(now - lastRenderTime, 1.0 / 120.0), 0.08)
        lastRenderTime = now

        let snap = sharedState.snapshot()
        let liveFresh = isEnabled && (now - snap.lastCallbackTime) < 0.35 && snap.metrics.isAudible

        var targetMetrics: AudioFrameMetrics
        if liveFresh {
            targetMetrics = snap.metrics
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

        // Asymmetric visual tracking across all 5 stereo voices:
        // near-instant upward response (~8ms tau, locks onto beats & stereo instruments within 1 frame!)
        // paired with silky downward glide (~40ms tau) so each bloom fades like liquid silk.
        let nextKick = trackVisual(current: metrics.subKick, target: targetMetrics.subKick, dt: dt, attackTau: 0.007, releaseTau: 0.036)
        let nextBass = trackVisual(current: metrics.bass, target: targetMetrics.bass, dt: dt)
        let nextVocal = trackVisual(current: metrics.vocalCenter, target: targetMetrics.vocalCenter, dt: dt)
        let nextInstL = trackVisual(current: metrics.instrumentLeft, target: targetMetrics.instrumentLeft, dt: dt, attackTau: 0.008, releaseTau: 0.038)
        let nextInstR = trackVisual(current: metrics.instrumentRight, target: targetMetrics.instrumentRight, dt: dt, attackTau: 0.008, releaseTau: 0.038)
        let nextAir = trackVisual(current: metrics.airShimmer, target: targetMetrics.airShimmer, dt: dt, attackTau: 0.007, releaseTau: 0.034)
        let panBlend = 1.0 - exp(-dt / 0.065)
        let nextAirPan = metrics.airPan + (targetMetrics.airPan - metrics.airPan) * panBlend
        let nextBeat = trackVisual(current: metrics.beatPulse, target: targetMetrics.beatPulse, dt: dt, attackTau: 0.006, releaseTau: 0.036)

        let nextMid = min(1.0, max(nextVocal, (nextInstL + nextInstR) * 0.65))
        let nextEnergy = min(
            1.0,
            nextKick * 0.24 + nextBass * 0.18 + nextVocal * 0.24 + max(nextInstL, nextInstR) * 0.20 + nextAir * 0.14
        )
        let stillVisible = nextEnergy > 0.004 || nextBeat > 0.004 || nextInstL > 0.01 || nextInstR > 0.01 || isPreviewActive

        if stillVisible {
            let angularVelocity = 0.28 + nextMid * 0.68 + nextBass * 0.44 + nextBeat * 0.32
            phase += dt * angularVelocity
            if phase > 10_000.0 {
                phase.formTruncatingRemainder(dividingBy: .pi * 2.0)
            }
            metrics = AudioFrameMetrics(
                subKick: nextKick,
                bass: nextBass,
                vocalCenter: nextVocal,
                instrumentLeft: nextInstL,
                instrumentRight: nextInstR,
                airShimmer: nextAir,
                airPan: nextAirPan,
                mid: nextMid,
                treble: nextAir,
                energy: nextEnergy,
                beatPulse: nextBeat,
                isAudible: true
            )
        } else {
            metrics = .silent
            stopRenderTimer()
        }
    }

    private func trackVisual(
        current: Double,
        target: Double,
        dt: Double,
        attackTau: Double = 0.008,
        releaseTau: Double = 0.042
    ) -> Double {
        let tau = target > current ? attackTau : releaseTau
        let alpha = 1.0 - exp(-dt / tau)
        return current + (target - current) * alpha
    }

    private func decayMetrics(_ current: AudioFrameMetrics, dt: Double) -> AudioFrameMetrics {
        let decay = exp(-dt / 0.32)
        let kick = current.subKick * exp(-dt / 0.25)
        let bass = current.bass * decay
        let vocal = current.vocalCenter * decay
        let instL = current.instrumentLeft * exp(-dt / 0.28)
        let instR = current.instrumentRight * exp(-dt / 0.28)
        let air = current.airShimmer * exp(-dt / 0.22)
        let airPan = current.airPan * exp(-dt / 0.40)
        let beat = current.beatPulse * exp(-dt / 0.24)
        let mid = max(vocal, (instL + instR) * 0.65)
        let energy = kick * 0.24 + bass * 0.18 + vocal * 0.24 + max(instL, instR) * 0.20 + air * 0.14
        if energy < 0.003 && beat < 0.003 && instL < 0.005 && instR < 0.005 {
            return .silent
        }
        return AudioFrameMetrics(
            subKick: kick,
            bass: bass,
            vocalCenter: vocal,
            instrumentLeft: instL,
            instrumentRight: instR,
            airShimmer: air,
            airPan: airPan,
            mid: mid,
            treble: air,
            energy: energy,
            beatPulse: beat,
            isAudible: true
        )
    }

    // MARK: - Core Audio Property Helpers

    private func configureLowLatencyBufferSize(deviceID: AudioObjectID, desiredFrames: UInt32) {
        var frames = desiredFrames
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyBufferFrameSize,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var isSettable: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(deviceID, &address, &isSettable) == noErr,
              isSettable.boolValue else {
            return
        }
        _ = AudioObjectSetPropertyData(
            deviceID,
            &address,
            0,
            nil,
            UInt32(MemoryLayout<UInt32>.size),
            &frames
        )
    }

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

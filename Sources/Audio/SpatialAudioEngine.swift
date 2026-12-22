import Foundation
#if canImport(AVFoundation)
import AVFoundation
#endif

/// Protocol abstracting the 3D audio backend so PHASE can replace or augment AVAudioEngine.
@MainActor
public protocol SpatialAudioBackend: AnyObject {
    func start()
    func stop()
    func updateCockpitAudio(throttlePercent: Double, speedKnots: Double, isStalling: Bool, maxThreat: ThreatLevel)
    func playSpatialPing(for reading: RelativeRadarReading, volumeMultiplier: Float)
    func playCue(ascending: Bool)
    func setMuted(_ muted: Bool)
}

@MainActor
public final class SpatialAudioEngine: SpatialAudioBackend {
    #if canImport(AVFoundation)
    private let engine = AVAudioEngine()
    private let environment = AVAudioEnvironmentNode()
    private let monoFormat = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private let enginePlayer = AVAudioPlayerNode()
    private let enginePitch = AVAudioUnitVarispeed()
    private let stallPlayer = AVAudioPlayerNode()
    private let rwrPlayer = AVAudioPlayerNode()
    private let cuePlayer = AVAudioPlayerNode()

    private var contactNodes: [UUID: AVAudioPlayerNode] = [:]
    private var lastRWRTime: Date = .distantPast
    #endif

    private var isStarted = false
    private var isMuted = false

    public init() {}

    public func start() {
        guard !isStarted else { return }
        #if canImport(AVFoundation)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playback,
                mode: .default,
                options: [.mixWithOthers, .duckOthers]
            )
            try session.setActive(true)

            engine.attach(environment)
            engine.attach(enginePlayer)
            engine.attach(enginePitch)
            engine.attach(stallPlayer)
            engine.attach(rwrPlayer)
            engine.attach(cuePlayer)

            // Configure listener at origin facing -Z
            environment.listenerPosition = AVAudio3DPoint(x: 0, y: 0, z: 0)
            environment.listenerAngularOrientation = AVAudio3DAngularOrientation(yaw: 0, pitch: 0, roll: 0)
            environment.distanceAttenuationParameters.distanceAttenuationModel = .inverse
            environment.distanceAttenuationParameters.referenceDistance = 3.0
            environment.distanceAttenuationParameters.maximumDistance = 30.0
            environment.renderingAlgorithm = .HRTFHQ

            engine.connect(enginePlayer, to: enginePitch, format: monoFormat)
            engine.connect(enginePitch, to: engine.mainMixerNode, format: monoFormat)
            engine.connect(stallPlayer, to: engine.mainMixerNode, format: monoFormat)
            engine.connect(rwrPlayer, to: engine.mainMixerNode, format: monoFormat)
            engine.connect(cuePlayer, to: engine.mainMixerNode, format: monoFormat)
            engine.connect(environment, to: engine.mainMixerNode, format: nil)

            try engine.start()

            if let loop = ProceduralToneGenerator.makeEngineLoopBuffer(format: monoFormat) {
                enginePlayer.volume = 0.14
                enginePlayer.scheduleBuffer(loop, at: nil, options: .loops)
                enginePlayer.play()
            }
            if let stallBuf = ProceduralToneGenerator.makeStallBuffetBuffer(format: monoFormat) {
                stallPlayer.volume = 0.0
                stallPlayer.scheduleBuffer(stallBuf, at: nil, options: .loops)
                stallPlayer.play()
            }

            isStarted = true
        } catch {
            // Audio engine failed to start (e.g. simulator without hardware audio)
            isStarted = false
        }
        #endif
    }

    public func stop() {
        #if canImport(AVFoundation)
        enginePlayer.stop()
        stallPlayer.stop()
        rwrPlayer.stop()
        cuePlayer.stop()
        contactNodes.values.forEach { $0.stop() }
        engine.stop()
        #endif
        isStarted = false
    }

    public func setMuted(_ muted: Bool) {
        isMuted = muted
        #if canImport(AVFoundation)
        engine.mainMixerNode.outputVolume = muted ? 0.0 : 1.0
        #endif
    }

    public func updateCockpitAudio(
        throttlePercent: Double,
        speedKnots: Double,
        isStalling: Bool,
        maxThreat: ThreatLevel
    ) {
        guard isStarted, !isMuted else { return }
        #if canImport(AVFoundation)
        // Engine turbine pitch & volume scale with throttle and airspeed
        let normalizedThrottle = Float(max(0.0, min(1.0, throttlePercent / 100.0)))
        let speedBoost = Float(max(0.0, min(0.5, (speedKnots - 200.0) / 1400.0)))
        enginePitch.rate = 0.65 + normalizedThrottle * 0.95 + speedBoost
        enginePlayer.volume = 0.08 + normalizedThrottle * 0.16

        // Stall buffet rumble
        stallPlayer.volume = isStalling ? 0.36 : 0.0

        // RWR radar lock / missile warning interval
        let now = Date.now
        if maxThreat >= .lockWarning {
            let interval: TimeInterval = maxThreat == .missileInbound ? 0.22 : 0.55
            if now.timeIntervalSince(lastRWRTime) >= interval,
               let buf = ProceduralToneGenerator.makeRWRLockBuffer(
                   format: monoFormat,
                   missileInbound: maxThreat == .missileInbound
               ) {
                lastRWRTime = now
                rwrPlayer.scheduleBuffer(buf, at: nil, options: .interrupts)
                if !rwrPlayer.isPlaying { rwrPlayer.play() }
            }
        }
        #endif
    }

    public func playSpatialPing(for reading: RelativeRadarReading, volumeMultiplier: Float = 1.0) {
        guard isStarted, !isMuted else { return }
        #if canImport(AVFoundation)
        let node = contactNodes[reading.id] ?? makeAttachedContactNode(for: reading.id)
        let coords = reading.toAudio3DCoordinates()
        node.position = AVAudio3DPoint(x: coords.x, y: coords.y, z: coords.z)
        node.renderingAlgorithm = .HRTFHQ
        node.volume = min(1.0, max(0.12, volumeMultiplier))

        if let ping = ProceduralToneGenerator.makeContactPingBuffer(
            format: monoFormat,
            affiliation: reading.contact.affiliation,
            elevationDeg: reading.elevationAngleDeg
        ) {
            node.scheduleBuffer(ping, at: nil, options: .interrupts)
            if !node.isPlaying { node.play() }
        }
        #endif
    }

    public func playCue(ascending: Bool) {
        guard isStarted, !isMuted else { return }
        #if canImport(AVFoundation)
        if let buf = ProceduralToneGenerator.makeActionConfirmBuffer(format: monoFormat, ascending: ascending) {
            cuePlayer.scheduleBuffer(buf, at: nil, options: .interrupts)
            if !cuePlayer.isPlaying { cuePlayer.play() }
        }
        #endif
    }

    #if canImport(AVFoundation)
    private func makeAttachedContactNode(for id: UUID) -> AVAudioPlayerNode {
        let node = AVAudioPlayerNode()
        engine.attach(node)
        engine.connect(node, to: environment, format: monoFormat)
        contactNodes[id] = node
        return node
    }
    #endif
}

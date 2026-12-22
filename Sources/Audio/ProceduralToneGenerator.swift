import Foundation
#if canImport(AVFoundation)
import AVFoundation

/// Synthesizes clean procedural audio buffers (engine hum, radar pings, RWR lock, stall buffet)
/// so the simulator produces crisp spatial cues without relying on missing binary audio assets.
public enum ProceduralToneGenerator {
    public static func makeBuffer(
        format: AVAudioFormat,
        durationSeconds: Double,
        generator: (Double, Double) -> Float
    ) -> AVAudioPCMBuffer? {
        let sampleRate = format.sampleRate
        let frameCount = AVAudioFrameCount(max(1, sampleRate * durationSeconds))
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount
        guard let channel = buffer.floatChannelData?[0] else { return nil }

        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            channel[frame] = max(-1.0, min(1.0, generator(t, durationSeconds)))
        }
        return buffer
    }

    public static func makeContactPingBuffer(
        format: AVAudioFormat,
        affiliation: Affiliation,
        elevationDeg: Double
    ) -> AVAudioPCMBuffer? {
        // Elevate pitch slightly when contact is above aircraft, lower when below
        let elevationFactor = 1.0 + max(-0.28, min(0.28, elevationDeg / 90.0))
        let baseFreq: Double
        let duration: Double

        switch affiliation {
        case .hostile:
            baseFreq = 760.0 * elevationFactor
            duration = 0.14
        case .friendly:
            baseFreq = 520.0 * elevationFactor
            duration = 0.20
        case .objective:
            baseFreq = 440.0 * elevationFactor
            duration = 0.24
        case .neutral:
            baseFreq = 360.0 * elevationFactor
            duration = 0.12
        }

        return makeBuffer(format: format, durationSeconds: duration) { t, dur in
            let envelope = sin(.pi * (t / dur)) // smooth Hanning-like fade
            switch affiliation {
            case .hostile:
                let wave = sin(2.0 * .pi * baseFreq * t) + 0.35 * sin(2.0 * .pi * (baseFreq * 1.5) * t)
                return Float(wave * envelope * 0.42)
            case .friendly:
                let chord = sin(2.0 * .pi * baseFreq * t) + 0.45 * sin(2.0 * .pi * (baseFreq * 1.25) * t)
                return Float(chord * envelope * 0.32)
            case .objective:
                let pulse = sin(2.0 * .pi * baseFreq * t) * (t < dur * 0.45 || t > dur * 0.55 ? 1.0 : 0.15)
                return Float(pulse * envelope * 0.38)
            case .neutral:
                return Float(sin(2.0 * .pi * baseFreq * t) * envelope * 0.22)
            }
        }
    }

    public static func makeEngineLoopBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        makeBuffer(format: format, durationSeconds: 1.0) { t, _ in
            let turbine = 0.32 * sin(2.0 * .pi * 92.0 * t)
                + 0.18 * sin(2.0 * .pi * 184.0 * t)
                + 0.08 * sin(2.0 * .pi * 276.0 * t)
            let airNoise = 0.05 * Double.random(in: -1.0...1.0)
            return Float((turbine + airNoise) * 0.45)
        }
    }

    public static func makeStallBuffetBuffer(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        makeBuffer(format: format, durationSeconds: 0.45) { t, _ in
            let mod = sin(2.0 * .pi * 14.0 * t) > 0 ? 1.0 : 0.25
            let rattle = 0.55 * sin(2.0 * .pi * 135.0 * t) + 0.25 * Double.random(in: -1.0...1.0)
            return Float(rattle * mod * 0.45)
        }
    }

    public static func makeRWRLockBuffer(format: AVAudioFormat, missileInbound: Bool) -> AVAudioPCMBuffer? {
        let freq = missileInbound ? 1480.0 : 1040.0
        let duration = missileInbound ? 0.11 : 0.18
        return makeBuffer(format: format, durationSeconds: duration) { t, dur in
            let gate = t < dur * 0.65 ? 1.0 : 0.0
            let square = sin(2.0 * .pi * freq * t) >= 0 ? 1.0 : -1.0
            return Float(square * gate * (missileInbound ? 0.35 : 0.24))
        }
    }

    public static func makeActionConfirmBuffer(format: AVAudioFormat, ascending: Bool) -> AVAudioPCMBuffer? {
        let f1 = ascending ? 520.0 : 660.0
        let f2 = ascending ? 780.0 : 440.0
        return makeBuffer(format: format, durationSeconds: 0.18) { t, dur in
            let freq = t < dur * 0.5 ? f1 : f2
            let env = sin(.pi * (t / dur))
            return Float(sin(2.0 * .pi * freq * t) * env * 0.3)
        }
    }
}
#endif

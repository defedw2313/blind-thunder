import Foundation

/// Drives the 360-degree clockwise audio radar sweep and links audio pings
/// directly to VoiceOver radar sector/contact cards.
@MainActor
public final class RadarAudioCoordinator {
    private var sweepAngleDeg: Double = 0
    private var lastPingedAtByContact: [UUID: Date] = [:]
    private let sweepDegreesPerSecond: Double = 120.0 // Full 360° every 3 seconds
    private let minPingCooldown: TimeInterval = 1.6

    public var focusedContactID: UUID?
    public var focusedSector: RadarSector?

    public init() {}

    public func step(
        dt: TimeInterval,
        readings: [RelativeRadarReading],
        audioEngine: SpatialAudioBackend
    ) {
        let prevAngle = sweepAngleDeg
        sweepAngleDeg = normalizeAngle(sweepAngleDeg + sweepDegreesPerSecond * dt)
        let now = Date.now

        for reading in readings where !reading.contact.isDestroyed {
            let bearing = normalizeAngle(reading.relativeBearingDeg)
            let crossed: Bool
            if sweepAngleDeg >= prevAngle {
                crossed = bearing >= prevAngle && bearing < sweepAngleDeg
            } else {
                crossed = bearing >= prevAngle || bearing < sweepAngleDeg
            }

            guard crossed else { continue }
            if let last = lastPingedAtByContact[reading.id],
               now.timeIntervalSince(last) < minPingCooldown {
                continue
            }

            // Emphasize whatever contact or sector card the player currently has VoiceOver focus on
            let isFocused = (reading.id == focusedContactID) || (reading.sector == focusedSector)
            let gain: Float = isFocused ? 1.0 : (reading.contact.affiliation == .hostile ? 0.72 : 0.42)

            lastPingedAtByContact[reading.id] = now
            audioEngine.playSpatialPing(for: reading, volumeMultiplier: gain)
        }
    }

    public func pingImmediate(reading: RelativeRadarReading, audioEngine: SpatialAudioBackend) {
        lastPingedAtByContact[reading.id] = .now
        audioEngine.playSpatialPing(for: reading, volumeMultiplier: 1.0)
    }

    public func reset() {
        sweepAngleDeg = 0
        lastPingedAtByContact.removeAll()
        focusedContactID = nil
        focusedSector = nil
    }
}

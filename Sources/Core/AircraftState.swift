import Foundation

public struct AircraftState: Sendable {
    public var callsign: String
    public var headingDeg: Double        // 0..<360
    public var targetHeadingDeg: Double
    public var altitudeMeters: Double    // 0...15000
    public var targetAltitudeMeters: Double
    public var pitchDeg: Double          // -45...45
    public var rollDeg: Double           // -85...85
    public var speedKnots: Double        // 80...1200
    public var throttlePercent: Double   // 0...100
    public var afterburnerActive: Bool
    public var airBrakeActive: Bool

    public var isStalling: Bool
    public var hullIntegrity: Double     // 0...100
    public var fuelPercent: Double       // 0...100

    public var missilesRemaining: Int
    public var cannonRounds: Int
    public var flaresRemaining: Int
    public var chaffRemaining: Int
    public var selectedWeapon: WeaponType
    public var lockedTargetID: UUID?
    public var flaresActiveTimer: Double

    // Position in local tactical plane (meters, North = +Z, East = +X)
    public var positionX: Double
    public var positionY: Double         // Altitude alias kept synced
    public var positionZ: Double

    public static func defaultFighter() -> AircraftState {
        AircraftState(
            callsign: "صقر-٧",
            headingDeg: 0,
            targetHeadingDeg: 0,
            altitudeMeters: 3200,
            targetAltitudeMeters: 3200,
            pitchDeg: 0,
            rollDeg: 0,
            speedKnots: 420,
            throttlePercent: 68,
            afterburnerActive: false,
            airBrakeActive: false,
            isStalling: false,
            hullIntegrity: 100,
            fuelPercent: 86,
            missilesRemaining: 6,
            cannonRounds: 420,
            flaresRemaining: 24,
            chaffRemaining: 20,
            selectedWeapon: .airToAirMissile,
            lockedTargetID: nil,
            flaresActiveTimer: 0,
            positionX: 0,
            positionY: 3200,
            positionZ: 0
        )
    }
}

public enum ReconBeamMode: String, Sendable, CaseIterable {
    case wide
    case narrow

    public var displayName: String {
        switch self {
        case .wide: return "مسح عريض ٣٦٠°"
        case .narrow: return "تركيز صوتي ضيق"
        }
    }
}

public struct UAVState: Sendable {
    public var callsign: String
    public var headingDeg: Double
    public var altitudeMeters: Double
    public var loiterRadiusMeters: Double
    public var batteryPercent: Double       // 0...100
    public var batteryDrainPerMin: Double   // %/min
    public var ecoMode: Bool
    public var dataLinkSignalPercent: Double // 0...100
    public var dataLinkChannel: Int          // 1...12
    public var isJammed: Bool
    public var relayBoostActive: Bool
    public var beamMode: ReconBeamMode
    public var laserDesignatingTargetID: UUID?
    public var guidedMunitionsRemaining: Int
    public var lastScanSector: RadarSector
    public var positionX: Double
    public var positionY: Double
    public var positionZ: Double

    public static func defaultUAV() -> UAVState {
        UAVState(
            callsign: "عين الشبح-٢",
            headingDeg: 15,
            altitudeMeters: 4800,
            loiterRadiusMeters: 2500,
            batteryPercent: 78,
            batteryDrainPerMin: 2.1,
            ecoMode: false,
            dataLinkSignalPercent: 84,
            dataLinkChannel: 4,
            isJammed: false,
            relayBoostActive: false,
            beamMode: .wide,
            laserDesignatingTargetID: nil,
            guidedMunitionsRemaining: 2,
            lastScanSector: .twelve,
            positionX: -800,
            positionY: 4800,
            positionZ: 4500
        )
    }
}

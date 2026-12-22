import Foundation

public enum ContactKind: String, Sendable {
    case fighterJet
    case samBattery
    case radarRelay
    case supplyConvoy
    case alliedWingman

    public var displayName: String {
        switch self {
        case .fighterJet: return "مقاتلة"
        case .samBattery: return "بطارية دفاع جوي"
        case .radarRelay: return "محطة رادار"
        case .supplyConvoy: return "قافلة إمداد"
        case .alliedWingman: return "طائرة حليفة"
        }
    }
}

public struct RadarContact: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var callsign: String
    public var kind: ContactKind
    public var affiliation: Affiliation
    public var threatLevel: ThreatLevel
    public var isIdentified: Bool
    public var isTrackedByUAV: Bool
    public var isDestroyed: Bool

    // World coordinates relative to mission origin (meters)
    public var positionX: Double
    public var positionY: Double
    public var positionZ: Double
    public var velocityX: Double
    public var velocityZ: Double

    // Lock / missile timers
    public var lockProgress: Double // 0...1
    public var missileTimeToImpact: Double?

    public init(
        id: UUID = UUID(),
        callsign: String,
        kind: ContactKind,
        affiliation: Affiliation,
        threatLevel: ThreatLevel = .low,
        isIdentified: Bool = false,
        isTrackedByUAV: Bool = false,
        isDestroyed: Bool = false,
        positionX: Double,
        positionY: Double,
        positionZ: Double,
        velocityX: Double = 0,
        velocityZ: Double = 0,
        lockProgress: Double = 0,
        missileTimeToImpact: Double? = nil
    ) {
        self.id = id
        self.callsign = callsign
        self.kind = kind
        self.affiliation = affiliation
        self.threatLevel = threatLevel
        self.isIdentified = isIdentified
        self.isTrackedByUAV = isTrackedByUAV
        self.isDestroyed = isDestroyed
        self.positionX = positionX
        self.positionY = positionY
        self.positionZ = positionZ
        self.velocityX = velocityX
        self.velocityZ = velocityZ
        self.lockProgress = lockProgress
        self.missileTimeToImpact = missileTimeToImpact
    }
}

public struct RelativeRadarReading: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let contact: RadarContact
    public let distanceMeters: Double
    public let relativeBearingDeg: Double   // 0 = straight ahead, +90 = right, 180 = behind
    public let elevationAngleDeg: Double    // + = above, - = below
    public let altitudeDeltaMeters: Double
    public let sector: RadarSector

    public var distanceKilometers: Double { distanceMeters / 1000.0 }

    /// Converts relative spherical reading to AVAudio3DPoint coordinates
    /// Apple AVAudioEngine convention: Right = +X, Up = +Y, Forward = -Z
    public func toAudio3DCoordinates(maxAudioRadius: Float = 24.0) -> (x: Float, y: Float, z: Float) {
        let bearingRad = relativeBearingDeg * .pi / 180.0
        let elevationRad = elevationAngleDeg * .pi / 180.0
        let normalizedDist = Float(min(max(distanceMeters / 18000.0, 0.08), 1.0)) * maxAudioRadius

        let horizontal = normalizedDist * cos(Float(elevationRad))
        let x = horizontal * sin(Float(bearingRad))
        let z = -horizontal * cos(Float(bearingRad))
        let y = normalizedDist * sin(Float(elevationRad))
        return (x, y, z)
    }
}

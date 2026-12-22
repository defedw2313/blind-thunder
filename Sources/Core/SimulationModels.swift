import Foundation

public enum VehicleMode: String, Sendable, CaseIterable, Identifiable {
    case fighter
    case uav

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fighter: return "المقاتلة صقر-٧"
        case .uav: return "المُسيّرة عين الشبح-٢"
        }
    }

    public var opposite: VehicleMode {
        self == .fighter ? .uav : .fighter
    }
}

public enum Affiliation: String, Sendable, CaseIterable {
    case hostile
    case friendly
    case neutral
    case objective

    public var displayName: String {
        switch self {
        case .hostile: return "معادٍ"
        case .friendly: return "حليف"
        case .neutral: return "محايد"
        case .objective: return "هدف مهمة"
        }
    }
}

public enum ThreatLevel: Int, Sendable, Comparable {
    case none = 0
    case low = 1
    case elevated = 2
    case lockWarning = 3
    case missileInbound = 4

    public static func < (lhs: ThreatLevel, rhs: ThreatLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var displayName: String {
        switch self {
        case .none: return "آمن"
        case .low: return "منخفض"
        case .elevated: return "مرتفع"
        case .lockWarning: return "قفل راداري"
        case .missileInbound: return "صاروخ مقترب"
        }
    }
}

public enum WeaponType: String, Sendable, CaseIterable, Identifiable {
    case airToAirMissile
    case autocannon
    case laserGuidedBomb

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .airToAirMissile: return "صاروخ جو-جو"
        case .autocannon: return "مدفع رشاش"
        case .laserGuidedBomb: return "ذخيرة موجهة بالليزر"
        }
    }
}

public enum RadarSector: Int, Sendable, CaseIterable, Identifiable {
    case twelve = 0   // 337.5° .. 22.5°
    case oneThirty = 1 // 22.5° .. 67.5°
    case three = 2    // 67.5° .. 112.5°
    case fourThirty = 3 // 112.5° .. 157.5°
    case six = 4      // 157.5° .. 202.5°
    case sevenThirty = 5 // 202.5° .. 247.5°
    case nine = 6     // 247.5° .. 292.5°
    case tenThirty = 7 // 292.5° .. 337.5°

    public var id: Int { rawValue }

    public var displayName: String {
        switch self {
        case .twelve: return "الساعة ١٢ (أمام)"
        case .oneThirty: return "الساعة ١:٣٠ (أمام يمين)"
        case .three: return "الساعة ٣ (يمين)"
        case .fourThirty: return "الساعة ٤:٣٠ (خلف يمين)"
        case .six: return "الساعة ٦ (خلف)"
        case .sevenThirty: return "الساعة ٧:٣٠ (خلف يسار)"
        case .nine: return "الساعة ٩ (يسار)"
        case .tenThirty: return "الساعة ١٠:٣٠ (أمام يسار)"
        }
    }

    public var shortName: String {
        switch self {
        case .twelve: return "١٢ أمام"
        case .oneThirty: return "١:٣٠ أمام يمين"
        case .three: return "٣ يمين"
        case .fourThirty: return "٤:٣٠ خلف يمين"
        case .six: return "٦ خلف"
        case .sevenThirty: return "٧:٣٠ خلف يسار"
        case .nine: return "٩ يسار"
        case .tenThirty: return "١٠:٣٠ أمام يسار"
        }
    }

    public static func from(relativeBearingDegrees bearing: Double) -> RadarSector {
        let normalized = normalizeAngle(bearing)
        let shifted = normalizeAngle(normalized + 22.5)
        let index = Int(shifted / 45.0) % 8
        return RadarSector(rawValue: index) ?? .twelve
    }
}

public func normalizeAngle(_ degrees: Double) -> Double {
    var result = degrees.truncatingRemainder(dividingBy: 360.0)
    if result < 0 { result += 360.0 }
    return result
}

public func shortestAngleDelta(from current: Double, to target: Double) -> Double {
    var delta = normalizeAngle(target - current)
    if delta > 180.0 { delta -= 360.0 }
    return delta
}

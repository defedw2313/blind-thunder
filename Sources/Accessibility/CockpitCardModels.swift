import Foundation

public struct CardActionDescriptor: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let perform: @MainActor () -> Void

    public init(id: String? = nil, name: String, perform: @escaping @MainActor () -> Void) {
        self.id = id ?? name
        self.name = name
        self.perform = perform
    }
}

public enum CockpitCardTone: Sendable {
    case normal
    case active
    case warning
    case critical
}

public struct CockpitCardID: Hashable, Sendable {
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public static let fighterHeading = CockpitCardID("fighter.heading")
    public static let fighterAltitude = CockpitCardID("fighter.altitude")
    public static let fighterSpeed = CockpitCardID("fighter.speed")
    public static let fighterWeapons = CockpitCardID("fighter.weapons")
    public static let fighterFlares = CockpitCardID("fighter.flares")

    public static let uavRecon = CockpitCardID("uav.recon")
    public static let uavTracking = CockpitCardID("uav.tracking")
    public static let uavStrike = CockpitCardID("uav.strike")
    public static let uavDataLink = CockpitCardID("uav.datalink")
    public static let uavBattery = CockpitCardID("uav.battery")

    public static let modeSwitch = CockpitCardID("system.modeSwitch")
    public static let missionStatus = CockpitCardID("system.mission")
}

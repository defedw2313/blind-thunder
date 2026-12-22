import XCTest
@testable import BlindThunder

final class FlightPhysicsTests: XCTestCase {
    func testRelativeBearingAndSectorMapping() {
        let physics = FlightPhysicsEngine()
        let fighter = AircraftState.defaultFighter() // heading 0° (North, +Z)

        // Contact straight ahead
        let ahead = RadarContact(
            callsign: "Ahead",
            kind: .radarRelay,
            affiliation: .objective,
            positionX: 0,
            positionY: 3200,
            positionZ: 5000
        )
        let rAhead = physics.computeRelativeReading(
            observerX: fighter.positionX,
            observerY: fighter.positionY,
            observerZ: fighter.positionZ,
            observerHeadingDeg: fighter.headingDeg,
            contact: ahead
        )
        XCTAssertEqual(rAhead.sector, .twelve)
        XCTAssertEqual(rAhead.distanceMeters, 5000, accuracy: 1.0)

        // Contact due East (+X) when heading North => 90° (3 o'clock)
        let east = RadarContact(
            callsign: "East",
            kind: .fighterJet,
            affiliation: .hostile,
            positionX: 4000,
            positionY: 3200,
            positionZ: 0
        )
        let rEast = physics.computeRelativeReading(
            observerX: fighter.positionX,
            observerY: fighter.positionY,
            observerZ: fighter.positionZ,
            observerHeadingDeg: fighter.headingDeg,
            contact: east
        )
        XCTAssertEqual(rEast.sector, .three)
        let coords = rEast.toAudio3DCoordinates()
        XCTAssertGreaterThan(coords.x, 0) // AVAudio3DPoint Right is +X
    }

    func testStallTriggersBelowThresholdAtAltitude() {
        let physics = FlightPhysicsEngine()
        var fighter = AircraftState.defaultFighter()
        fighter.throttlePercent = 10
        fighter.speedKnots = 130
        fighter.altitudeMeters = 4000

        physics.stepFighter(&fighter, dt: 0.1)
        XCTAssertTrue(fighter.isStalling)
    }
}

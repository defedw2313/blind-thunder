import Foundation

public struct FlightPhysicsEngine: Sendable {
    public init() {}

    public func stepFighter(_ state: inout AircraftState, dt: TimeInterval) {
        // Heading pursuit with realistic turn rate (deg/s)
        let headingDelta = shortestAngleDelta(from: state.headingDeg, to: state.targetHeadingDeg)
        let maxTurnRate = state.afterburnerActive ? 28.0 : (state.isStalling ? 10.0 : 22.0)
        let turnStep = max(-maxTurnRate * dt, min(maxTurnRate * dt, headingDelta))
        state.headingDeg = normalizeAngle(state.headingDeg + turnStep)
        state.rollDeg = max(-75.0, min(75.0, headingDelta * 1.4))

        // Target speed driven by throttle, afterburner, air brake, and altitude
        var targetSpeed = 140.0 + (state.throttlePercent / 100.0) * 520.0
        if state.afterburnerActive { targetSpeed += 260.0 }
        if state.airBrakeActive { targetSpeed *= 0.62 }
        if state.pitchDeg > 12 { targetSpeed -= state.pitchDeg * 2.5 }
        if state.pitchDeg < -12 { targetSpeed += abs(state.pitchDeg) * 2.2 }
        targetSpeed = max(100.0, min(1100.0, targetSpeed))

        let accelRate = state.afterburnerActive ? 65.0 : 38.0
        let speedDiff = targetSpeed - state.speedKnots
        state.speedKnots += max(-accelRate * dt, min(accelRate * dt, speedDiff))

        // Stall evaluation
        let stallThreshold = 175.0 + (state.altitudeMeters / 12000.0) * 55.0
        state.isStalling = state.speedKnots < stallThreshold && state.altitudeMeters > 150

        // Altitude pursuit
        let altDelta = state.targetAltitudeMeters - state.altitudeMeters
        let maxClimbRate = state.isStalling ? 18.0 : 95.0
        let verticalVel: Double
        if state.isStalling {
            verticalVel = -55.0 // Nose drops during stall
            state.pitchDeg = -18.0
        } else {
            verticalVel = max(-maxClimbRate, min(maxClimbRate, altDelta * 0.45))
            state.pitchDeg = max(-35.0, min(35.0, verticalVel / 2.6))
        }
        state.altitudeMeters = max(100.0, min(14500.0, state.altitudeMeters + verticalVel * dt))
        state.positionY = state.altitudeMeters

        // Move forward on tactical plane (1 knot ≈ 0.51444 m/s)
        let groundSpeedMS = state.speedKnots * 0.51444
        let headingRad = state.headingDeg * .pi / 180.0
        state.positionX += sin(headingRad) * groundSpeedMS * dt
        state.positionZ += cos(headingRad) * groundSpeedMS * dt

        // Fuel consumption
        let burnRatePerSec = state.afterburnerActive ? 0.35 : (0.04 + state.throttlePercent / 1800.0)
        state.fuelPercent = max(0, state.fuelPercent - burnRatePerSec * dt)

        // Flare timer decay
        if state.flaresActiveTimer > 0 {
            state.flaresActiveTimer = max(0, state.flaresActiveTimer - dt)
        }
    }

    public func stepUAV(_ uav: inout UAVState, dt: TimeInterval) {
        // UAV orbits gently around mission area while reconnoitering
        uav.headingDeg = normalizeAngle(uav.headingDeg + (uav.ecoMode ? 4.5 : 7.0) * dt)
        let orbitSpeed = uav.ecoMode ? 32.0 : 48.0
        let rad = uav.headingDeg * .pi / 180.0
        uav.positionX += sin(rad) * orbitSpeed * dt
        uav.positionZ += cos(rad) * orbitSpeed * dt

        // Battery drain
        var drainPerMin = uav.ecoMode ? 1.15 : 2.15
        if uav.beamMode == .narrow { drainPerMin += 0.45 }
        if uav.relayBoostActive { drainPerMin += 0.9 }
        if uav.laserDesignatingTargetID != nil { drainPerMin += 0.55 }
        uav.batteryDrainPerMin = drainPerMin
        uav.batteryPercent = max(0, uav.batteryPercent - (drainPerMin / 60.0) * dt)

        // Data link fluctuates under jamming unless boosted / channel-hopped
        let targetSignal: Double
        if uav.isJammed {
            targetSignal = uav.relayBoostActive ? 54.0 : 28.0
        } else {
            targetSignal = uav.relayBoostActive ? 98.0 : 88.0
        }
        uav.dataLinkSignalPercent += (targetSignal - uav.dataLinkSignalPercent) * min(1.0, dt * 1.4)
    }

    public func computeRelativeReading(
        observerX: Double,
        observerY: Double,
        observerZ: Double,
        observerHeadingDeg: Double,
        contact: RadarContact
    ) -> RelativeRadarReading {
        let dx = contact.positionX - observerX
        let dy = contact.positionY - observerY
        let dz = contact.positionZ - observerZ

        let horizDist = hypot(dx, dz)
        let totalDist = hypot(horizDist, dy)

        // World bearing: 0° = North (+Z), 90° = East (+X)
        let worldBearingRad = atan2(dx, dz)
        let worldBearingDeg = normalizeAngle(worldBearingRad * 180.0 / .pi)
        let relBearing = normalizeAngle(worldBearingDeg - observerHeadingDeg)
        let elevDeg = atan2(dy, max(1.0, horizDist)) * 180.0 / .pi

        return RelativeRadarReading(
            id: contact.id,
            contact: contact,
            distanceMeters: totalDist,
            relativeBearingDeg: relBearing,
            elevationAngleDeg: elevDeg,
            altitudeDeltaMeters: dy,
            sector: RadarSector.from(relativeBearingDegrees: relBearing)
        )
    }
}

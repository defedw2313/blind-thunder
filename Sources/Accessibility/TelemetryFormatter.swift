import Foundation

/// Quantizes continuous flight telemetry so VoiceOver `accessibilityValue`
/// updates smoothly without spamming focus announcements every frame.
public enum TelemetryFormatter {
    public static func quantizedHeading(_ deg: Double) -> Int {
        Int((normalizeAngle(deg) / 5.0).rounded()) * 5 % 360
    }

    public static func quantizedAltitude(_ meters: Double) -> Int {
        Int((max(0, meters) / 50.0).rounded()) * 50
    }

    public static func quantizedSpeed(_ knots: Double) -> Int {
        Int((max(0, knots) / 10.0).rounded()) * 10
    }

    public static func quantizedPercent(_ value: Double) -> Int {
        Int(min(max(value, 0), 100).rounded())
    }

    public static func formattedDistanceKm(_ meters: Double) -> String {
        let km = max(0, meters) / 1000.0
        return String(format: "%.1f كم", km)
    }

    public static func altitudeDeltaDescription(_ deltaMeters: Double) -> String {
        let rounded = Int((deltaMeters / 100.0).rounded()) * 100
        if abs(rounded) < 150 {
            return "بنفس الارتفاع"
        } else if rounded > 0 {
            return "أعلى بـ \(rounded) متر"
        } else {
            return "أدنى بـ \(abs(rounded)) متر"
        }
    }

    public static func headingSummary(_ state: AircraftState) -> String {
        let current = quantizedHeading(state.headingDeg)
        let target = quantizedHeading(state.targetHeadingDeg)
        if abs(shortestAngleDelta(from: Double(current), to: Double(target))) < 5 {
            return "الاتجاه \(current) درجة، ثابت"
        }
        return "الاتجاه \(current) درجة، يتجه إلى \(target)"
    }

    public static func altitudeSummary(_ state: AircraftState) -> String {
        let current = quantizedAltitude(state.altitudeMeters)
        let pitch = Int(state.pitchDeg.rounded())
        let status = state.isStalling ? "تحذير انهيار رفع!" : (pitch > 2 ? "صعود" : (pitch < -2 ? "هبوط" : "مستوى ثابت"))
        return "الارتفاع \(current) متر، \(status)"
    }

    public static func speedSummary(_ state: AircraftState) -> String {
        let speed = quantizedSpeed(state.speedKnots)
        let throttle = quantizedPercent(state.throttlePercent)
        var extras: [String] = []
        if state.afterburnerActive { extras.append("حارق لاحق مفعّل") }
        if state.airBrakeActive { extras.append("كابح هوائي مفعّل") }
        let suffix = extras.isEmpty ? "" : "، " + extras.joined(separator: "، ")
        return "\(speed) عقدة، دفع \(throttle)%\(suffix)"
    }

    public static func radarReadingSummary(_ reading: RelativeRadarReading) -> String {
        let idLabel = reading.contact.isIdentified ? reading.contact.kind.displayName : "هدف غير محدد"
        let affiliation = reading.contact.affiliation.displayName
        let trackTag = reading.contact.isTrackedByUAV ? "، متتبَّع بالمُسيّرة" : ""
        return "\(idLabel)، \(affiliation)، \(reading.sector.displayName)، مسافة \(formattedDistanceKm(reading.distanceMeters))، \(altitudeDeltaDescription(reading.altitudeDeltaMeters))، خطورة \(reading.contact.threatLevel.displayName)\(trackTag)"
    }
}

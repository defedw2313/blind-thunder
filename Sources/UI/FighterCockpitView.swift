import SwiftUI

public struct FighterCockpitView: View {
    public let engine: GameEngine

    public init(engine: GameEngine) {
        self.engine = engine
    }

    public var body: some View {
        VStack(spacing: 12) {
            CockpitCardView(
                title: "التوجيه والانعطاف",
                value: TelemetryFormatter.headingSummary(engine.fighter),
                hint: "اسحب لأعلى أو أسفل لضبط الاتجاه بمقدار ١٥ درجة، أو افتح الإجراءات لمناورات القتال.",
                systemImage: "safari",
                tone: .normal,
                onActivate: { engine.adjustHeading(by: 0) },
                onIncrement: { engine.adjustHeading(by: 15) },
                onDecrement: { engine.adjustHeading(by: -15) },
                customActions: [
                    CardActionDescriptor(name: "انعطاف حاد يمين ٤٥ درجة") { engine.adjustHeading(by: 45) },
                    CardActionDescriptor(name: "انعطاف حاد يسار ٤٥ درجة") { engine.adjustHeading(by: -45) },
                    CardActionDescriptor(name: "مناورة التفاف ١٨٠ درجة") { engine.performImmelmannTurn() },
                    CardActionDescriptor(name: "تبديل إلى المُسيّرة") { engine.switchMode(to: .uav) }
                ]
            )

            CockpitCardView(
                title: "الارتفاع وزاوية الميل",
                value: TelemetryFormatter.altitudeSummary(engine.fighter),
                hint: "اسحب لأعلى أو أسفل لتعديل الارتفاع بمقدار ٢٥٠ متراً. الإجراءات تتضمن استعادة انهيار الرفع.",
                systemImage: "arrow.up.and.down",
                tone: engine.fighter.isStalling ? .critical : .normal,
                onActivate: {
                    if engine.fighter.isStalling { engine.recoverFromStall() }
                },
                onIncrement: { engine.adjustAltitude(by: 250) },
                onDecrement: { engine.adjustAltitude(by: -250) },
                customActions: [
                    CardActionDescriptor(name: "صعود طارئ ١٠٠٠ متر") { engine.adjustAltitude(by: 1000) },
                    CardActionDescriptor(name: "هبوط تكتيكي ٥٠٠ متر") { engine.adjustAltitude(by: -500) },
                    CardActionDescriptor(name: "استعادة من انهيار الرفع") { engine.recoverFromStall() }
                ]
            )

            CockpitCardView(
                title: "السرعة والدفع",
                value: TelemetryFormatter.speedSummary(engine.fighter),
                hint: "اسحب لأعلى أو أسفل لتعديل الدفع ١٠%. انقر مرتين لتبديل الحارق اللاحق.",
                systemImage: "speedometer",
                tone: engine.fighter.afterburnerActive ? .warning : .normal,
                onActivate: { engine.toggleAfterburner() },
                onIncrement: { engine.adjustThrottle(by: 10) },
                onDecrement: { engine.adjustThrottle(by: -10) },
                customActions: [
                    CardActionDescriptor(name: engine.fighter.afterburnerActive ? "إيقاف الحارق اللاحق" : "تفعيل الحارق اللاحق") { engine.toggleAfterburner() },
                    CardActionDescriptor(name: engine.fighter.airBrakeActive ? "إغلاق الكابح الهوائي" : "تفعيل الكابح الهوائي") { engine.toggleAirBrake() },
                    CardActionDescriptor(name: "سرعة قتالية مثلى ٧٥%") { engine.adjustThrottle(by: 75 - engine.fighter.throttlePercent) }
                ]
            )

            let lockText: String = {
                if let id = engine.fighter.lockedTargetID,
                   let reading = engine.radarReadings.first(where: { $0.id == id }) {
                    return "مقفل على \(reading.contact.callsign) (\(reading.sector.shortName)، \(TelemetryFormatter.formattedDistanceKm(reading.distanceMeters)))"
                }
                return "لا يوجد قفل"
            }()

            CockpitCardView(
                title: "التسليح والإطلاق",
                value: "\(engine.fighter.selectedWeapon.displayName)، صواريخ \(engine.fighter.missilesRemaining)، مدفع \(engine.fighter.cannonRounds)، \(lockText)",
                hint: "انقر مرتين لإطلاق السلاح النشط. افتح الإجراءات لقفل أقرب هدف أو تغيير السلاح.",
                systemImage: "scope",
                tone: engine.fighter.lockedTargetID != nil ? .critical : .normal,
                onActivate: { engine.fireSelectedWeapon() },
                customActions: [
                    CardActionDescriptor(name: "قفل أقرب هدف معادٍ") { engine.lockNearestHostileOrObjective() },
                    CardActionDescriptor(name: "إطلاق السلاح النشط") { engine.fireSelectedWeapon() },
                    CardActionDescriptor(name: "تبديل نوع السلاح") { engine.cycleWeapon() },
                    CardActionDescriptor(name: "نشر شعلات حرارية") { engine.deployFlares(count: 2) }
                ]
            )

            CockpitCardView(
                title: "الشعلات الحرارية والإجراءات المضادة",
                value: "شعلات \(engine.fighter.flaresRemaining)، رقائق تشويش \(engine.fighter.chaffRemaining)" + (engine.fighter.flaresActiveTimer > 0 ? "، حماية حرارية نشطة" : ""),
                hint: "انقر مرتين لنشر شعلتين حراريتين لتضليل الصواريخ.",
                systemImage: "flame.fill",
                tone: engine.fighter.flaresActiveTimer > 0 ? .active : (engine.fighter.flaresRemaining < 6 ? .warning : .normal),
                onActivate: { engine.deployFlares(count: 2) },
                customActions: [
                    CardActionDescriptor(name: "نشر دفعة كثيفة (٤ شعلات)") { engine.deployFlares(count: 4) },
                    CardActionDescriptor(name: "إطلاق رقائق تشويش راداري") { engine.deployChaff() }
                ]
            )
        }
    }
}

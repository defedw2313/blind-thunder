import SwiftUI

public struct RadarSectorListView: View {
    public let engine: GameEngine

    public init(engine: GameEngine) {
        self.engine = engine
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("بطاقات الرادار الصوتي ٣٦٠°")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)

            if engine.radarReadings.isEmpty {
                CockpitCardView(
                    title: "الرادار خالٍ",
                    value: "لا توجد أهداف نشطة ضمن المدى.",
                    hint: "استمر في التحليق أو أعد المهمة.",
                    systemImage: "dot.radiowaves.left.and.right",
                    tone: .active
                )
            } else {
                ForEach(engine.radarReadings) { reading in
                    let isLocked = (engine.fighter.lockedTargetID == reading.id)
                    let tone: CockpitCardTone = {
                        if reading.contact.threatLevel >= .lockWarning { return .critical }
                        if isLocked || reading.contact.isTrackedByUAV { return .warning }
                        if reading.contact.affiliation == .hostile { return .warning }
                        if reading.contact.affiliation == .friendly { return .active }
                        return .normal
                    }()

                    CockpitCardView(
                        title: reading.contact.isIdentified ? reading.contact.callsign : "هدف غير محدد — \(reading.sector.shortName)",
                        value: TelemetryFormatter.radarReadingSummary(reading),
                        hint: "انقر مرتين لسماع نبضة صوتية ثلاثية الأبعاد لهذا الهدف وتثبيته للمقاتلة.",
                        systemImage: iconName(for: reading.contact.affiliation),
                        tone: tone,
                        onActivate: {
                            engine.focusRadarContact(reading.id)
                        },
                        customActions: [
                            CardActionDescriptor(name: "إطلاق نبضة رادار صوتية") {
                                engine.focusRadarContact(reading.id)
                            },
                            CardActionDescriptor(name: "قفل أقرب هدف معادٍ") {
                                engine.lockNearestHostileOrObjective()
                            },
                            CardActionDescriptor(name: "تبديل إلى نمط المُسيّرة") {
                                engine.switchMode(to: .uav)
                            },
                            CardActionDescriptor(name: "نشر شعلات حرارية") {
                                engine.deployFlares(count: 2)
                            }
                        ]
                    )
                }
            }
        }
    }

    private func iconName(for affiliation: Affiliation) -> String {
        switch affiliation {
        case .hostile: return "exclamationmark.triangle.fill"
        case .friendly: return "checkmark.shield.fill"
        case .objective: return "flag.fill"
        case .neutral: return "circle.dashed"
        }
    }
}

import SwiftUI

public struct UAVCockpitView: View {
    public let engine: GameEngine

    public init(engine: GameEngine) {
        self.engine = engine
    }

    public var body: some View {
        VStack(spacing: 12) {
            CockpitCardView(
                title: "الاستطلاع الصوتي بالمُسيّرة",
                value: "النمط: \(engine.uav.beamMode.displayName)، الارتفاع \(TelemetryFormatter.quantizedAltitude(engine.uav.altitudeMeters)) متر",
                hint: "انقر مرتين لإجراء مسح صوتي ضيق لتصنيف الأهداف المخفية.",
                systemImage: "waveform.circle",
                tone: .active,
                onActivate: { engine.performAcousticScan(narrowBeam: true) },
                customActions: [
                    CardActionDescriptor(name: "مسح صوتي ضيق (تصنيف دقيق)") { engine.performAcousticScan(narrowBeam: true) },
                    CardActionDescriptor(name: "مسح عريض ٣٦٠ درجة") { engine.performAcousticScan(narrowBeam: false) },
                    CardActionDescriptor(name: "تبديل إلى المقاتلة صقر-٧") { engine.switchMode(to: .fighter) }
                ]
            )

            let trackedLabel: String = {
                if let id = engine.uav.laserDesignatingTargetID,
                   let reading = engine.radarReadings.first(where: { $0.id == id }) {
                    return "يتتبع \(reading.contact.callsign) في \(reading.sector.shortName)"
                }
                return "لا يوجد هدف متتبَّع"
            }()

            CockpitCardView(
                title: "تتبع الأهداف وتحديد الليزر",
                value: trackedLabel,
                hint: "انقر مرتين للتبديل إلى الهدف التالي وإرسال إحداثياته تلقائياً للمقاتلة.",
                systemImage: "viewfinder",
                tone: engine.uav.laserDesignatingTargetID != nil ? .warning : .normal,
                onActivate: { engine.trackNextTargetWithUAV() },
                customActions: [
                    CardActionDescriptor(name: "تتبع الهدف التالي") { engine.trackNextTargetWithUAV() },
                    CardActionDescriptor(name: "توجيه ضربة بالليزر") { engine.launchUAVGuidedStrike() },
                    CardActionDescriptor(name: "تبديل إلى المقاتلة لإتمام القصف") { engine.switchMode(to: .fighter) }
                ]
            )

            CockpitCardView(
                title: "توجيه الضربات",
                value: "ذخائر موجهة متبقية: \(engine.uav.guidedMunitionsRemaining)، \(engine.uav.laserDesignatingTargetID != nil ? "الهدف جاهز للضربة" : "بانتظار تحديد هدف")",
                hint: "انقر مرتين لإطلاق ذخيرة موجهة بالليزر على الهدف المتتبَّع.",
                systemImage: "bolt.circle",
                tone: engine.uav.laserDesignatingTargetID != nil ? .critical : .normal,
                onActivate: { engine.launchUAVGuidedStrike() },
                customActions: [
                    CardActionDescriptor(name: "إطلاق الضربة الموجهة") { engine.launchUAVGuidedStrike() },
                    CardActionDescriptor(name: "تتبع هدف جديد") { engine.trackNextTargetWithUAV() }
                ]
            )

            CockpitCardView(
                title: "رابط البيانات ومقاومة التشويش",
                value: "إشارة \(TelemetryFormatter.quantizedPercent(engine.uav.dataLinkSignalPercent))%، القناة \(engine.uav.dataLinkChannel)" + (engine.uav.isJammed ? "، تحذير تشويش!" : "، مستقر"),
                hint: "انقر مرتين للقفز إلى قناة تردد جديدة وتجاوز التشويش.",
                systemImage: "antenna.radiowaves.left.and.right",
                tone: engine.uav.isJammed ? .critical : (engine.uav.relayBoostActive ? .warning : .active),
                onActivate: { engine.hopDataLinkChannel() },
                customActions: [
                    CardActionDescriptor(name: "القفز لتردد جديد") { engine.hopDataLinkChannel() },
                    CardActionDescriptor(name: engine.uav.relayBoostActive ? "إيقاف مقوّي الإشارة" : "تفعيل مقوّي الإشارة") { engine.toggleRelayBoost() }
                ]
            )

            CockpitCardView(
                title: "البطارية والمدى",
                value: "\(TelemetryFormatter.quantizedPercent(engine.uav.batteryPercent))%، استهلاك \(String(format: "%.1f", engine.uav.batteryDrainPerMin))% بالدقيقة، \(engine.uav.ecoMode ? "وضع توفير" : "أداء قياسي")",
                hint: "انقر مرتين لتبديل وضع التوفير لإطالة زمن التحليق.",
                systemImage: "battery.75percent",
                tone: engine.uav.batteryPercent < 20 ? .critical : (engine.uav.ecoMode ? .active : .normal),
                onActivate: { engine.toggleUAVEcoMode() },
                customActions: [
                    CardActionDescriptor(name: engine.uav.ecoMode ? "العودة للأداء القياسي" : "تفعيل وضع التوفير") { engine.toggleUAVEcoMode() }
                ]
            )
        }
    }
}

import Foundation

public enum MissionPhase: Int, Sendable, CaseIterable {
    case briefing
    case uavRecon
    case radarNeutralization
    case interceptHostile
    case completed
    case failed

    public var title: String {
        switch self {
        case .briefing: return "الإحاطة الافتتاحية"
        case .uavRecon: return "المرحلة ١: الاستطلاع الصوتي بالمُسيّرة"
        case .radarNeutralization: return "المرحلة ٢: تحييد محطة الرادار"
        case .interceptHostile: return "المرحلة ٣: اعتراض المقاتلة المعادية"
        case .completed: return "اكتملت المهمة بنجاح"
        case .failed: return "فشلت المهمة"
        }
    }

    public var objectiveDescription: String {
        switch self {
        case .briefing:
            return "اضغط ابدأ المهمة للدخول إلى عملية صدى الفجر."
        case .uavRecon:
            return "انتقل إلى بطاقة الاستطلاع الصوتي بالمُسيّرة، فعّل المسح الضيق لتحديد محطة الرادار، ثم تتبّع الهدف."
        case .radarNeutralization:
            return "وجّه ضربة موجهة بالليزر من المُسيّرة أو انقُل التحكم إلى المقاتلة لضرب محطة الرادار في الساعة ١:٣٠."
        case .interceptHostile:
            return "تولَّ قيادة المقاتلة صقر-٧، انشر الشعلات عند التحذير من القفل، وأطلق صاروخاً على المقاتلة المعادية في الساعة ١٠:٣٠."
        case .completed:
            return "تم تطهير الممر الجوي بنجاح. يمكنك إعادة المهمة."
        case .failed:
            return "تحطمت الطائرة أو نفدت الطاقة. أعد المحاولة."
        }
    }
}

public enum MissionFactory {
    /// Opening Mission: "عملية صدى الفجر" (Operation Dawn Echo)
    public static func makeOpeningContacts() -> [RadarContact] {
        [
            RadarContact(
                callsign: "برج الرصد-ألف",
                kind: .radarRelay,
                affiliation: .objective,
                threatLevel: .elevated,
                isIdentified: false,
                positionX: 4800,
                positionY: 180,
                positionZ: 9200
            ),
            RadarContact(
                callsign: "عقرب-١",
                kind: .fighterJet,
                affiliation: .hostile,
                threatLevel: .low,
                isIdentified: true,
                positionX: -5600,
                positionY: 3600,
                positionZ: 10800,
                velocityX: 45,
                velocityZ: -85
            ),
            RadarContact(
                callsign: "رمح-٤",
                kind: .alliedWingman,
                affiliation: .friendly,
                threatLevel: .none,
                isIdentified: true,
                positionX: 2900,
                positionY: 3300,
                positionZ: 1800,
                velocityX: 0,
                velocityZ: 70
            )
        ]
    }
}

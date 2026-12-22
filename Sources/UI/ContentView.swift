import SwiftUI

public struct ContentView: View {
    @State private var engine = GameEngine()
    @State private var controllerManager: GameControllerManager?

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    missionHeaderCard

                    if engine.missionPhase == .briefing {
                        briefingActions
                    } else {
                        modeSwitchCard

                        if engine.mode == .fighter {
                            Text("قمرة المقاتلة — صقر-٧")
                                .font(.title3.bold())
                                .accessibilityAddTraits(.isHeader)
                            FighterCockpitView(engine: engine)
                        } else {
                            Text("محطة المُسيّرة — عين الشبح-٢")
                                .font(.title3.bold())
                                .accessibilityAddTraits(.isHeader)
                            UAVCockpitView(engine: engine)
                        }

                        RadarSectorListView(engine: engine)
                    }
                }
                .padding()
            }
            .navigationTitle("Blind Thunder")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { engine.toggleMute() }) {
                        Label(
                            engine.isAudioMuted ? "تشغيل الصوت" : "كتم الصوت",
                            systemImage: engine.isAudioMuted ? "speaker.slash.fill" : "speaker.wave.3.fill"
                        )
                    }
                    .accessibilityHint("يشغّل أو يكتم الصوت المكاني ثلاثي الأبعاد للرادار والمحرك.")
                }
            }
            // Custom VoiceOver Rotor: jump directly between Hostile Targets without losing focus context
            .accessibilityRotor("الأهداف المعادية") {
                ForEach(engine.radarReadings.filter { $0.contact.affiliation == .hostile || $0.contact.affiliation == .objective }) { reading in
                    AccessibilityRotorEntry(
                        "\(reading.contact.isIdentified ? reading.contact.callsign : "هدف") — \(reading.sector.shortName) — \(TelemetryFormatter.formattedDistanceKm(reading.distanceMeters))",
                        id: reading.id,
                        prepare: {
                            engine.focusRadarContact(reading.id)
                        }
                    )
                }
            }
            // Custom VoiceOver Rotor: Quick Combat Commands while staying on current card
            .accessibilityRotor("أوامر القتال السريعة") {
                AccessibilityRotorEntry("قفل أقرب هدف معادٍ", id: "rotor.lock", prepare: {
                    engine.lockNearestHostileOrObjective()
                })
                AccessibilityRotorEntry("إطلاق السلاح النشط", id: "rotor.fire", prepare: {
                    engine.fireSelectedWeapon()
                })
                AccessibilityRotorEntry("نشر شعلات حرارية", id: "rotor.flares", prepare: {
                    engine.deployFlares(count: 2)
                })
                AccessibilityRotorEntry("استعادة من انهيار الرفع", id: "rotor.stall", prepare: {
                    engine.recoverFromStall()
                })
                AccessibilityRotorEntry("التبديل بين المقاتلة والمُسيّرة", id: "rotor.switch", prepare: {
                    engine.switchMode()
                })
            }
            // Custom VoiceOver Rotor: UAV Commands
            .accessibilityRotor("أوامر المُسيّرة") {
                AccessibilityRotorEntry("مسح صوتي ضيق", id: "uav.scan", prepare: {
                    engine.performAcousticScan(narrowBeam: true)
                })
                AccessibilityRotorEntry("تتبع الهدف التالي", id: "uav.track", prepare: {
                    engine.trackNextTargetWithUAV()
                })
                AccessibilityRotorEntry("إطلاق ضربة موجهة بالليزر", id: "uav.strike", prepare: {
                    engine.launchUAVGuidedStrike()
                })
                AccessibilityRotorEntry("القفز لقناة رابط بيانات جديدة", id: "uav.hop", prepare: {
                    engine.hopDataLinkChannel()
                })
            }
            .onAppear {
                if controllerManager == nil {
                    controllerManager = GameControllerManager(engine: engine)
                }
            }
        }
        // Force Arabic RTL layout cleanly while preserving English identifiers in code
        .environment(\.layoutDirection, .rightToLeft)
    }

    private var missionHeaderCard: some View {
        CockpitCardView(
            title: engine.missionPhase.title,
            value: engine.latestAlertBanner,
            hint: engine.missionPhase.objectiveDescription,
            systemImage: "waveform.path.ecg",
            tone: engine.fighter.isStalling ? .critical : .active,
            onActivate: {
                if engine.missionPhase == .briefing || engine.missionPhase == .completed || engine.missionPhase == .failed {
                    engine.startMission()
                } else {
                    engine.pauseOrResume()
                }
            },
            customActions: [
                CardActionDescriptor(name: engine.isRunning ? "إيقاف مؤقت" : "استئناف المهمة") { engine.pauseOrResume() },
                CardActionDescriptor(name: "إعادة المهمة من البداية") { engine.startMission() }
            ]
        )
    }

    private var briefingActions: some View {
        VStack(spacing: 12) {
            CockpitCardView(
                title: "عملية صدى الفجر — ابدأ المهمة",
                value: "مهمة تدريبية متكاملة تجمع بين الاستطلاع بالمُسيّرة والاعتراض بالمقاتلة.",
                hint: "انقر مرتين لبدء المهمة وتفعيل الرادار الصوتي ثلاثي الأبعاد.",
                systemImage: "play.circle.fill",
                tone: .active,
                onActivate: { engine.startMission() }
            )

            CockpitCardView(
                title: "دليل التنقل الصوتي",
                value: "استخدم السحب يميناً ويساراً للتنقل بين البطاقات، والسحب لأعلى أو أسفل مع الإجراءات المخصصة والدوار (Rotor) لتنفيذ المناورات.",
                hint: "لا تعتمد اللعبة على اللمس المباشر الحر؛ جميع عناصر القمرة بطاقات VoiceOver تقليدية.",
                systemImage: "ear.badge.waveform",
                tone: .normal
            )
        }
    }

    private var modeSwitchCard: some View {
        CockpitCardView(
            title: "المركبة النشطة: \(engine.mode.displayName)",
            value: "انقر مرتين للتبديل إلى \(engine.mode.opposite.displayName) مع استمرار الطيران الآلي للأخرى.",
            hint: "يحافظ التبديل على سياق المهمة ويربط إحداثيات المُسيّرة بالمقاتلة.",
            systemImage: engine.mode == .fighter ? "airplane" : "paperplane.circle.fill",
            tone: .warning,
            onActivate: { engine.switchMode() }
        )
    }
}

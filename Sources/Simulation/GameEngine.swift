import Foundation
import Observation

@MainActor
@Observable
public final class GameEngine {
    // Public reactive state for SwiftUI & VoiceOver cards
    public private(set) var mode: VehicleMode = .fighter
    public private(set) var fighter: AircraftState = .defaultFighter()
    public private(set) var uav: UAVState = .defaultUAV()
    public private(set) var contacts: [RadarContact] = MissionFactory.makeOpeningContacts()
    public private(set) var radarReadings: [RelativeRadarReading] = []
    public private(set) var missionPhase: MissionPhase = .briefing
    public private(set) var isRunning: Bool = false
    public private(set) var isAudioMuted: Bool = false
    public private(set) var latestAlertBanner: String = "جاهز للإقلاع — اسحب للتنقل بين بطاقات القمرة."
    public private(set) var activeCardFocus: CockpitCardID = .fighterHeading
    public private(set) var missionElapsedSeconds: Double = 0

    // Subsystems
    public let physics = FlightPhysicsEngine()
    public let audioEngine: SpatialAudioBackend
    public let radarAudio = RadarAudioCoordinator()
    public let haptics = HapticsManager()
    public let announcements: VoiceOverAnnouncementQueue

    // Quantized UI snapshot timer (prevents flooding VoiceOver accessibilityValue at 60 Hz)
    private var loopTask: Task<Void, Never>?
    private var lastSnapshotUpdate: Date = .distantPast
    private var cachedReadings: [RelativeRadarReading] = []

    // Internal simulation copy synced cleanly
    private var simFighter: AircraftState = .defaultFighter()
    private var simUAV: UAVState = .defaultUAV()
    private var simContacts: [RadarContact] = MissionFactory.makeOpeningContacts()

    public init(
        audioEngine: SpatialAudioBackend? = nil,
        announcements: VoiceOverAnnouncementQueue? = nil
    ) {
        self.audioEngine = audioEngine ?? SpatialAudioEngine()
        self.announcements = announcements ?? VoiceOverAnnouncementQueue()
        recomputeReadings()
        self.radarReadings = cachedReadings
    }

    // MARK: - Lifecycle

    public func startMission() {
        resetState()
        missionPhase = .uavRecon
        isRunning = true
        audioEngine.start()
        audioEngine.setMuted(isAudioMuted)
        haptics.play(.maneuverConfirm)
        announce(
            key: "mission.start",
            text: "بدأت عملية صدى الفجر. المرحلة الأولى: استخدم بطاقة الاستطلاع الصوتي في المُسيّرة لتحديد برج الرصد.",
            priority: .tactical,
            cooldown: 0.5
        )
        startLoop()
    }

    public func pauseOrResume() {
        isRunning.toggle()
        if isRunning {
            audioEngine.start()
            startLoop()
            announce(key: "sim.state", text: "تم استئناف المحاكاة.", priority: .tactical, cooldown: 0.5)
        } else {
            loopTask?.cancel()
            loopTask = nil
            announce(key: "sim.state", text: "تم إيقاف المحاكاة مؤقتاً.", priority: .tactical, cooldown: 0.5)
        }
    }

    public func resetState() {
        loopTask?.cancel()
        loopTask = nil
        simFighter = .defaultFighter()
        simUAV = .defaultUAV()
        simContacts = MissionFactory.makeOpeningContacts()
        fighter = simFighter
        uav = simUAV
        contacts = simContacts
        mode = .fighter
        missionElapsedSeconds = 0
        missionPhase = .briefing
        radarAudio.reset()
        announcements.reset()
        recomputeReadings()
        radarReadings = cachedReadings
    }

    public func toggleMute() {
        isAudioMuted.toggle()
        audioEngine.setMuted(isAudioMuted)
        announce(
            key: "audio.mute",
            text: isAudioMuted ? "تم كتم الصوت ثلاثي الأبعاد." : "تم تفعيل الصوت ثلاثي الأبعاد.",
            priority: .tactical,
            cooldown: 0.5
        )
    }

    public func switchMode(to newMode: VehicleMode? = nil) {
        let target = newMode ?? mode.opposite
        guard target != mode else { return }
        mode = target
        activeCardFocus = target == .fighter ? .fighterHeading : .uavRecon
        haptics.play(.maneuverConfirm)
        audioEngine.playCue(ascending: target == .fighter)
        announce(
            key: "mode.switch",
            text: "تم التبديل إلى \(target.displayName). المركبة الأخرى تحافظ على مسارها الآلي.",
            priority: .tactical,
            cooldown: 0.5
        )
        recomputeReadings()
        radarReadings = cachedReadings
    }

    public func setFocusedCard(_ id: CockpitCardID) {
        activeCardFocus = id
        haptics.play(.cardFocus)
    }

    public func focusRadarContact(_ contactID: UUID) {
        radarAudio.focusedContactID = contactID
        if let reading = cachedReadings.first(where: { $0.id == contactID }) {
            radarAudio.focusedSector = reading.sector
            radarAudio.pingImmediate(reading: reading, audioEngine: audioEngine)
        }
    }

    // MARK: - Fighter Controls (Bound to Card Actions, Adjustable Actions, Rotors & Controller)

    public func adjustHeading(by deltaDeg: Double) {
        simFighter.targetHeadingDeg = normalizeAngle(simFighter.targetHeadingDeg + deltaDeg)
        syncFighterNow()
        haptics.play(.maneuverConfirm)
        let direction = deltaDeg >= 0 ? "يمين" : "يسار"
        announce(
            key: "fighter.heading",
            text: "انعطاف \(direction) إلى \(TelemetryFormatter.quantizedHeading(simFighter.targetHeadingDeg)) درجة.",
            priority: .telemetry,
            cooldown: 0.8
        )
    }

    public func performImmelmannTurn() {
        simFighter.targetHeadingDeg = normalizeAngle(simFighter.headingDeg + 180.0)
        simFighter.targetAltitudeMeters = min(14000, simFighter.altitudeMeters + 600)
        syncFighterNow()
        haptics.play(.maneuverConfirm)
        announce(key: "fighter.maneuver", text: "مناورة التفاف ١٨٠ درجة مع صعود تكتيكي.", priority: .tactical, cooldown: 1.0)
    }

    public func adjustAltitude(by deltaMeters: Double) {
        simFighter.targetAltitudeMeters = max(200, min(14000, simFighter.targetAltitudeMeters + deltaMeters))
        syncFighterNow()
        haptics.play(.maneuverConfirm)
        announce(
            key: "fighter.altitude",
            text: "الارتفاع المستهدف \(TelemetryFormatter.quantizedAltitude(simFighter.targetAltitudeMeters)) متر.",
            priority: .telemetry,
            cooldown: 0.8
        )
    }

    public func recoverFromStall() {
        simFighter.afterburnerActive = true
        simFighter.airBrakeActive = false
        simFighter.throttlePercent = 100
        simFighter.targetAltitudeMeters = max(300, simFighter.altitudeMeters - 300)
        simFighter.speedKnots = max(simFighter.speedKnots, 240)
        simFighter.isStalling = false
        syncFighterNow()
        haptics.play(.maneuverConfirm)
        announce(key: "fighter.stall", text: "استعادة من انهيار الرفع: دفع كامل وخفض الأنف.", priority: .tactical, cooldown: 0.8)
    }

    public func adjustThrottle(by deltaPercent: Double) {
        simFighter.throttlePercent = max(10, min(100, simFighter.throttlePercent + deltaPercent))
        if deltaPercent > 0 { simFighter.airBrakeActive = false }
        syncFighterNow()
        haptics.play(.maneuverConfirm)
    }

    public func toggleAfterburner() {
        simFighter.afterburnerActive.toggle()
        if simFighter.afterburnerActive {
            simFighter.airBrakeActive = false
            simFighter.throttlePercent = 100
        }
        syncFighterNow()
        haptics.play(.maneuverConfirm)
        announce(
            key: "fighter.ab",
            text: simFighter.afterburnerActive ? "تم تفعيل الحارق اللاحق." : "تم إيقاف الحارق اللاحق.",
            priority: .tactical,
            cooldown: 0.7
        )
    }

    public func toggleAirBrake() {
        simFighter.airBrakeActive.toggle()
        if simFighter.airBrakeActive { simFighter.afterburnerActive = false }
        syncFighterNow()
        haptics.play(.maneuverConfirm)
        announce(
            key: "fighter.brake",
            text: simFighter.airBrakeActive ? "الكابح الهوائي مفعّل." : "الكابح الهوائي مغلق.",
            priority: .tactical,
            cooldown: 0.7
        )
    }

    public func cycleWeapon() {
        let options: [WeaponType] = [.airToAirMissile, .autocannon]
        if let idx = options.firstIndex(of: simFighter.selectedWeapon) {
            simFighter.selectedWeapon = options[(idx + 1) % options.count]
        } else {
            simFighter.selectedWeapon = .airToAirMissile
        }
        syncFighterNow()
        audioEngine.playCue(ascending: true)
        announce(key: "fighter.weapon", text: "السلاح النشط: \(simFighter.selectedWeapon.displayName).", priority: .tactical, cooldown: 0.6)
    }

    public func lockNearestHostileOrObjective() {
        let candidates = cachedReadings.filter {
            !$0.contact.isDestroyed && ($0.contact.affiliation == .hostile || $0.contact.affiliation == .objective)
        }.sorted { $0.distanceMeters < $1.distanceMeters }

        guard let nearest = candidates.first else {
            announce(key: "fighter.lock", text: "لا توجد أهداف معادية ضمن مدى الرادار.", priority: .tactical, cooldown: 1.0)
            return
        }

        simFighter.lockedTargetID = nearest.id
        radarAudio.focusedContactID = nearest.id
        radarAudio.pingImmediate(reading: nearest, audioEngine: audioEngine)
        syncFighterNow()
        haptics.play(.radarLockWarning)
        announce(
            key: "fighter.lock",
            text: "تم قفل الهدف: \(nearest.contact.callsign) في \(nearest.sector.shortName)، مسافة \(TelemetryFormatter.formattedDistanceKm(nearest.distanceMeters)).",
            priority: .tactical,
            cooldown: 0.6
        )
    }

    public func fireSelectedWeapon() {
        guard let targetID = simFighter.lockedTargetID,
              let idx = simContacts.firstIndex(where: { $0.id == targetID && !$0.isDestroyed }) else {
            announce(key: "fighter.fire", text: "لا يوجد هدف مقفل. استخدم قفل أقرب هدف أولاً.", priority: .tactical, cooldown: 1.0)
            return
        }

        switch simFighter.selectedWeapon {
        case .airToAirMissile, .laserGuidedBomb:
            guard simFighter.missilesRemaining > 0 else {
                announce(key: "fighter.fire", text: "نفدت الصواريخ.", priority: .critical, cooldown: 1.0)
                return
            }
            simFighter.missilesRemaining -= 1
            simContacts[idx].isDestroyed = true
            simContacts[idx].threatLevel = .none
            simContacts[idx].missileTimeToImpact = nil
            let destroyedName = simContacts[idx].callsign
            simFighter.lockedTargetID = nil
            haptics.play(.missileLaunch)
            announce(key: "fighter.fire", text: "إطلاق صاروخ! إصابة مؤكدة وتدمير \(destroyedName).", priority: .tactical, cooldown: 0.5)
        case .autocannon:
            guard simFighter.cannonRounds >= 30 else {
                announce(key: "fighter.fire", text: "نفدت ذخيرة المدفع.", priority: .tactical, cooldown: 1.0)
                return
            }
            simFighter.cannonRounds -= 30
            simContacts[idx].isDestroyed = true
            simContacts[idx].threatLevel = .none
            let destroyedName = simContacts[idx].callsign
            simFighter.lockedTargetID = nil
            haptics.play(.missileLaunch)
            announce(key: "fighter.fire", text: "رشقة مدفعية ناجحة على \(destroyedName).", priority: .tactical, cooldown: 0.5)
        }

        evaluateMissionProgress()
        recomputeReadings()
        radarReadings = cachedReadings
        syncFighterNow()
        contacts = simContacts
    }

    public func deployFlares(count: Int = 2) {
        guard simFighter.flaresRemaining > 0 else {
            announce(key: "fighter.flares", text: "تحذير: نفدت الشعلات الحرارية!", priority: .critical, cooldown: 1.2)
            return
        }
        let used = min(count, simFighter.flaresRemaining)
        simFighter.flaresRemaining -= used
        simFighter.flaresActiveTimer = 4.0

        // Evade any active missile lock
        for i in simContacts.indices where simContacts[i].threatLevel >= .lockWarning {
            simContacts[i].threatLevel = .elevated
            simContacts[i].lockProgress = 0
            simContacts[i].missileTimeToImpact = nil
        }

        syncFighterNow()
        contacts = simContacts
        haptics.play(.flareBurst)
        announce(
            key: "fighter.flares",
            text: "تم نشر \(used) شعلة حرارية. تم تضليل القفل المعادي. المتبقي \(simFighter.flaresRemaining).",
            priority: .tactical,
            cooldown: 0.8
        )
    }

    public func deployChaff() {
        guard simFighter.chaffRemaining > 0 else {
            announce(key: "fighter.chaff", text: "نفدت رقائق التشويش الراداري.", priority: .tactical, cooldown: 1.0)
            return
        }
        simFighter.chaffRemaining -= 1
        syncFighterNow()
        haptics.play(.flareBurst)
        announce(key: "fighter.chaff", text: "تم إطلاق رقائق التشويش. المتبقي \(simFighter.chaffRemaining).", priority: .tactical, cooldown: 0.8)
    }

    // MARK: - UAV Controls

    public func performAcousticScan(narrowBeam: Bool) {
        simUAV.beamMode = narrowBeam ? .narrow : .wide
        var identifiedCount = 0

        for i in simContacts.indices where !simContacts[i].isDestroyed && !simContacts[i].isIdentified {
            simContacts[i].isIdentified = true
            identifiedCount += 1
        }

        haptics.play(.reconPing)
        audioEngine.playCue(ascending: true)

        if identifiedCount > 0 {
            announce(
                key: "uav.scan",
                text: "اكتمل المسح الصوتي (\(simUAV.beamMode.displayName)). تم تحديد \(identifiedCount) هدف جديد وإضافته لبطاقات الرادار.",
                priority: .tactical,
                cooldown: 0.6
            )
        } else {
            announce(
                key: "uav.scan",
                text: "المسح الصوتي (\(simUAV.beamMode.displayName)): جميع الأهداف ضمن القطاع معرّفة حالياً.",
                priority: .telemetry,
                cooldown: 1.0
            )
        }

        evaluateMissionProgress()
        recomputeReadings()
        radarReadings = cachedReadings
        syncUAVNow()
        contacts = simContacts
    }

    public func trackNextTargetWithUAV() {
        let targets = simContacts.filter { !$0.isDestroyed && $0.affiliation != .friendly }
        guard !targets.isEmpty else {
            announce(key: "uav.track", text: "لا توجد أهداف قابلة للتتبع.", priority: .tactical, cooldown: 0.8)
            return
        }

        let currentIdx = targets.firstIndex(where: { $0.id == simUAV.laserDesignatingTargetID }) ?? -1
        let nextTarget = targets[(currentIdx + 1) % targets.count]

        for i in simContacts.indices {
            simContacts[i].isTrackedByUAV = (simContacts[i].id == nextTarget.id)
        }
        simUAV.laserDesignatingTargetID = nextTarget.id
        simFighter.lockedTargetID = nextTarget.id // Data Link handoff to Fighter!

        haptics.play(.reconPing)
        announce(
            key: "uav.track",
            text: "تم تتبع \(nextTarget.callsign) وإرسال إحداثياته تلقائياً للمقاتلة عبر رابط البيانات.",
            priority: .tactical,
            cooldown: 0.6
        )

        evaluateMissionProgress()
        recomputeReadings()
        radarReadings = cachedReadings
        syncUAVNow()
        contacts = simContacts
    }

    public func launchUAVGuidedStrike() {
        guard simUAV.guidedMunitionsRemaining > 0 else {
            announce(key: "uav.strike", text: "نفدت الذخائر الموجهة على المُسيّرة.", priority: .tactical, cooldown: 0.8)
            return
        }
        guard let targetID = simUAV.laserDesignatingTargetID,
              let idx = simContacts.firstIndex(where: { $0.id == targetID && !$0.isDestroyed }) else {
            announce(key: "uav.strike", text: "حدد هدفاً عبر بطاقة التتبع قبل توجيه الضربة.", priority: .tactical, cooldown: 0.8)
            return
        }

        simUAV.guidedMunitionsRemaining -= 1
        simContacts[idx].isDestroyed = true
        simContacts[idx].threatLevel = .none
        let name = simContacts[idx].callsign
        simUAV.laserDesignatingTargetID = nil
        haptics.play(.missileLaunch)
        announce(key: "uav.strike", text: "إطلاق ذخيرة موجهة بالليزر! تم تدمير \(name).", priority: .tactical, cooldown: 0.5)

        evaluateMissionProgress()
        recomputeReadings()
        radarReadings = cachedReadings
        syncUAVNow()
        contacts = simContacts
    }

    public func hopDataLinkChannel() {
        simUAV.dataLinkChannel = (simUAV.dataLinkChannel % 12) + 1
        simUAV.isJammed = false
        simUAV.dataLinkSignalPercent = min(100, max(simUAV.dataLinkSignalPercent, 88))
        syncUAVNow()
        haptics.play(.maneuverConfirm)
        announce(key: "uav.link", text: "تم القفز إلى القناة \(simUAV.dataLinkChannel). رابط البيانات مستقر.", priority: .tactical, cooldown: 0.8)
    }

    public func toggleRelayBoost() {
        simUAV.relayBoostActive.toggle()
        syncUAVNow()
        haptics.play(.maneuverConfirm)
        announce(
            key: "uav.relay",
            text: simUAV.relayBoostActive ? "تفعيل مقوّي الإشارة مع استهلاك بطارية أعلى." : "إيقاف مقوّي الإشارة.",
            priority: .tactical,
            cooldown: 0.8
        )
    }

    public func toggleUAVEcoMode() {
        simUAV.ecoMode.toggle()
        syncUAVNow()
        haptics.play(.maneuverConfirm)
        announce(
            key: "uav.eco",
            text: simUAV.ecoMode ? "تفعيل وضع التوفير لإطالة عمر البطارية." : "تفعيل وضع الاستطلاع عالي الأداء.",
            priority: .tactical,
            cooldown: 0.8
        )
    }

    // MARK: - Simulation Loop (60 Hz Physics, ~1.5 Hz Quantized VoiceOver Snapshot)

    private func startLoop() {
        loopTask?.cancel()
        loopTask = Task { [weak self] in
            var lastTick = Date.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33)) // ~30 Hz stable tick
                guard let self, self.isRunning else { break }
                let now = Date.now
                let dt = min(0.1, now.timeIntervalSince(lastTick))
                lastTick = now
                self.stepSimulation(dt: dt, now: now)
            }
        }
    }

    private func stepSimulation(dt: TimeInterval, now: Date) {
        missionElapsedSeconds += dt

        physics.stepFighter(&simFighter, dt: dt)
        physics.stepUAV(&simUAV, dt: dt)

        // Update moving contacts & escalating threat during intercept phase
        for i in simContacts.indices where !simContacts[i].isDestroyed {
            simContacts[i].positionX += simContacts[i].velocityX * dt
            simContacts[i].positionZ += simContacts[i].velocityZ * dt

            if missionPhase == .interceptHostile && simContacts[i].affiliation == .hostile {
                if simFighter.flaresActiveTimer <= 0 {
                    simContacts[i].lockProgress = min(1.0, simContacts[i].lockProgress + dt * 0.14)
                    if simContacts[i].lockProgress > 0.65 && simContacts[i].threatLevel < .lockWarning {
                        simContacts[i].threatLevel = .lockWarning
                        haptics.play(.radarLockWarning)
                        announce(
                            key: "threat.lock",
                            text: "تحذير حرج! قفل راداري من \(simContacts[i].callsign). انشر الشعلات الحرارية!",
                            priority: .critical,
                            cooldown: 3.0
                        )
                    }
                }
            }
        }

        // Stall alert
        if simFighter.isStalling {
            haptics.play(.stallBuffet)
            announce(
                key: "fighter.stall.alert",
                text: "تحذير انهيار رفع! استخدم إجراء استعادة السرعة أو زد الدفع.",
                priority: .critical,
                cooldown: 3.5
            )
        }

        // Low UAV battery alert
        if simUAV.batteryPercent < 15 && simUAV.batteryPercent > 0 {
            announce(
                key: "uav.battery.low",
                text: "بطارية المُسيّرة منخفضة. فعّل وضع التوفير.",
                priority: .critical,
                cooldown: 8.0
            )
        }

        // Recompute spatial radar and play 360° audio sweep
        recomputeReadings()
        radarAudio.step(dt: dt, readings: cachedReadings, audioEngine: audioEngine)

        let maxThreat = cachedReadings
            .filter { !$0.contact.isDestroyed }
            .map(\.contact.threatLevel)
            .max() ?? .none

        audioEngine.updateCockpitAudio(
            throttlePercent: simFighter.throttlePercent,
            speedKnots: simFighter.speedKnots,
            isStalling: simFighter.isStalling,
            maxThreat: maxThreat
        )

        // Throttle SwiftUI / VoiceOver value updates to ~0.75 s so cards never chatter
        if now.timeIntervalSince(lastSnapshotUpdate) >= 0.75 {
            lastSnapshotUpdate = now
            fighter = simFighter
            uav = simUAV
            contacts = simContacts
            radarReadings = cachedReadings
        }
    }

    private func evaluateMissionProgress() {
        let radarAlive = simContacts.contains { $0.kind == .radarRelay && !$0.isDestroyed }
        let hostileAlive = simContacts.contains { $0.affiliation == .hostile && !$0.isDestroyed }
        let radarIdentified = simContacts.contains { $0.kind == .radarRelay && $0.isIdentified }

        if missionPhase == .uavRecon && radarIdentified {
            missionPhase = .radarNeutralization
            announce(
                key: "mission.phase2",
                text: "تم تحديد برج الرصد. المرحلة الثانية: تتبعه ثم وجّه ضربة بالليزر أو اقصفه بالمقاتلة.",
                priority: .tactical,
                cooldown: 0.5
            )
        }

        if missionPhase == .radarNeutralization && !radarAlive {
            missionPhase = .interceptHostile
            // Trigger slight jamming & hostile activation to keep mission exciting
            simUAV.isJammed = true
            announce(
                key: "mission.phase3",
                text: "دُمّر برج الرصد! المرحلة الثالثة: مقاتلة معادية عقرب-١ تقترب في الساعة ١٠:٣٠. انتقل إلى صقر-٧ واعترضها.",
                priority: .tactical,
                cooldown: 0.5
            )
        }

        if !radarAlive && !hostileAlive {
            missionPhase = .completed
            isRunning = false
            loopTask?.cancel()
            audioEngine.playCue(ascending: true)
            announce(
                key: "mission.complete",
                text: "اكتملت عملية صدى الفجر بنجاح! تم تأمين الممر الجوي.",
                priority: .critical,
                cooldown: 0.5
            )
        }
    }

    private func recomputeReadings() {
        let ox = mode == .fighter ? simFighter.positionX : simUAV.positionX
        let oy = mode == .fighter ? simFighter.positionY : simUAV.positionY
        let oz = mode == .fighter ? simFighter.positionZ : simUAV.positionZ
        let oh = mode == .fighter ? simFighter.headingDeg : simUAV.headingDeg

        cachedReadings = simContacts.filter { !$0.isDestroyed }.map { contact in
            physics.computeRelativeReading(
                observerX: ox,
                observerY: oy,
                observerZ: oz,
                observerHeadingDeg: oh,
                contact: contact
            )
        }.sorted { $0.distanceMeters < $1.distanceMeters }
    }

    private func syncFighterNow() {
        fighter = simFighter
    }

    private func syncUAVNow() {
        uav = simUAV
    }

    private func announce(key: String, text: String, priority: AnnouncementPriority, cooldown: TimeInterval) {
        latestAlertBanner = text
        announcements.enqueue(
            QueuedAnnouncement(
                categoryKey: key,
                message: text,
                priority: priority,
                cooldownSeconds: cooldown
            )
        )
    }
}

import XCTest
@testable import BlindThunder

@MainActor
final class AnnouncementQueueTests: XCTestCase {
    func testCriticalWarningPreemptsLowPriorityTelemetry() {
        var spoken: [(String, Bool)] = []
        let queue = VoiceOverAnnouncementQueue { msg, interrupts in
            spoken.append((msg, interrupts))
        }

        let base = Date(timeIntervalSince1970: 1_000)
        queue.enqueue(QueuedAnnouncement(categoryKey: "heading", message: "Heading 10", priority: .telemetry, timestamp: base))
        queue.enqueue(QueuedAnnouncement(categoryKey: "speed", message: "Speed 400", priority: .telemetry, timestamp: base.addingTimeInterval(0.05)))
        queue.enqueue(QueuedAnnouncement(categoryKey: "lock", message: "Missile Lock!", priority: .critical, timestamp: base.addingTimeInterval(0.1)))

        XCTAssertEqual(spoken.last?.0, "Missile Lock!")
        XCTAssertEqual(spoken.last?.1, true)
        XCTAssertEqual(queue.pendingCount, 0) // Telemetry purged
    }

    func testCooldownSuppressesDuplicateCategory() {
        var spoken: [String] = []
        let queue = VoiceOverAnnouncementQueue { msg, _ in
            spoken.append(msg)
        }

        let base = Date(timeIntervalSince1970: 2_000)
        queue.enqueue(QueuedAnnouncement(categoryKey: "alt", message: "Alt 3200", priority: .telemetry, cooldownSeconds: 3.0, timestamp: base))
        queue.enqueue(QueuedAnnouncement(categoryKey: "alt", message: "Alt 3250", priority: .telemetry, cooldownSeconds: 3.0, timestamp: base.addingTimeInterval(1.0)))

        XCTAssertEqual(spoken.count, 1)
    }
}

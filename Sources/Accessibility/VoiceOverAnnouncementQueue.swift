import Foundation
#if canImport(UIKit)
import UIKit
#endif

public enum AnnouncementPriority: Int, Sendable, Comparable {
    case flavor = 0      // Radio chatter, minor confirmation
    case telemetry = 1   // Heading/altitude settled updates
    case tactical = 2    // Target detected, flare deployed, link degraded
    case critical = 3    // Missile inbound, stall, hull hit, battery < 10%

    public static func < (lhs: AnnouncementPriority, rhs: AnnouncementPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

public struct QueuedAnnouncement: Sendable, Equatable {
    public let categoryKey: String
    public let message: String
    public let priority: AnnouncementPriority
    public let timestamp: Date
    public let cooldownSeconds: TimeInterval

    public init(
        categoryKey: String,
        message: String,
        priority: AnnouncementPriority,
        cooldownSeconds: TimeInterval = 2.0,
        timestamp: Date = .now
    ) {
        self.categoryKey = categoryKey
        self.message = message
        self.priority = priority
        self.cooldownSeconds = cooldownSeconds
        self.timestamp = timestamp
    }
}

/// Speech coalescing & priority queue preventing VoiceOver flooding during combat.
/// Guarantees critical warnings preempt stale telemetry while preserving swipe navigation.
@MainActor
public final class VoiceOverAnnouncementQueue {
    private var pending: [QueuedAnnouncement] = []
    private var lastSpokenByKey: [String: Date] = [:]
    private var lastDispatchTime: Date = .distantPast
    private var isProcessing = false
    private let minimumGlobalGap: TimeInterval = 0.65
    private let maxQueueSize: Int = 6
    private let speakHandler: @MainActor (String, Bool) -> Void

    public init(speakHandler: (@MainActor (String, Bool) -> Void)? = nil) {
        if let speakHandler {
            self.speakHandler = speakHandler
        } else {
            self.speakHandler = { message, interrupts in
                #if canImport(UIKit)
                let attr = NSMutableAttributedString(string: message)
                if !interrupts {
                    attr.addAttribute(
                        .accessibilitySpeechQueueAnnouncement,
                        value: true,
                        range: NSRange(location: 0, length: attr.length)
                    )
                }
                UIAccessibility.post(notification: .announcement, argument: attr)
                #endif
            }
        }
    }

    public func enqueue(_ item: QueuedAnnouncement) {
        let now = item.timestamp

        // Enforce per-category cooldown unless critical preempts
        if item.priority < .critical,
           let last = lastSpokenByKey[item.categoryKey],
           now.timeIntervalSince(last) < item.cooldownSeconds {
            return
        }

        // Coalesce: replace older pending item with same categoryKey
        if let existingIndex = pending.firstIndex(where: { $0.categoryKey == item.categoryKey }) {
            if item.priority >= pending[existingIndex].priority {
                pending[existingIndex] = item
            }
        } else {
            pending.append(item)
        }

        // Critical warnings drop low-priority stale chatter
        if item.priority == .critical {
            pending.removeAll { $0.priority <= .telemetry }
        }

        // Cap queue size by keeping highest priority, newest items
        if pending.count > maxQueueSize {
            pending.sort {
                if $0.priority != $1.priority { return $0.priority > $1.priority }
                return $0.timestamp > $1.timestamp
            }
            pending = Array(pending.prefix(maxQueueSize))
        }

        flushIfReady(now: now)
    }

    public func flushIfReady(now: Date = .now) {
        guard !pending.isEmpty else { return }

        pending.sort {
            if $0.priority != $1.priority { return $0.priority > $1.priority }
            return $0.timestamp < $1.timestamp
        }

        guard let next = pending.first else { return }
        let elapsed = now.timeIntervalSince(lastDispatchTime)

        if next.priority == .critical || elapsed >= minimumGlobalGap {
            pending.removeFirst()
            lastDispatchTime = now
            lastSpokenByKey[next.categoryKey] = now
            speakHandler(next.message, next.priority == .critical)
        } else if !isProcessing {
            isProcessing = true
            let delay = minimumGlobalGap - elapsed
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(Int(delay * 1000)))
                self?.isProcessing = false
                self?.flushIfReady()
            }
        }
    }

    public func reset() {
        pending.removeAll()
        lastSpokenByKey.removeAll()
        lastDispatchTime = .distantPast
    }

    /// Exposed for unit testing queue coalescing behavior
    public var pendingCount: Int { pending.count }
}

import Foundation
#if canImport(UIKit)
import SwiftUI
import UIKit

/// UIKit bridge exposing dynamic `UIAccessibilityCustomRotor` entries for instant
/// command execution (lock, fire, flares, switch mode) without losing card focus.
public struct CombatRotorBridge: UIViewRepresentable {
    public let engine: GameEngine

    public init(engine: GameEngine) {
        self.engine = engine
    }

    public func makeUIView(context: Context) -> UIView {
        let view = RotorHostView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        view.accessibilityCustomRotors = makeRotors(engine: engine)
        return view
    }

    public func updateUIView(_ uiView: UIView, context: Context) {
        uiView.accessibilityCustomRotors = makeRotors(engine: engine)
    }

    @MainActor
    private func makeRotors(engine: GameEngine) -> [UIAccessibilityCustomRotor] {
        let combatCommands: [(String, @MainActor () -> Void)] = [
            ("قفل أقرب هدف معادٍ", { engine.lockNearestHostileOrObjective() }),
            ("إطلاق السلاح النشط", { engine.fireSelectedWeapon() }),
            ("نشر شعلات حرارية", { engine.deployFlares(count: 2) }),
            ("استعادة من انهيار الرفع", { engine.recoverFromStall() }),
            ("تبديل المقاتلة والمُسيّرة", { engine.switchMode() })
        ]

        let commandRotor = UIAccessibilityCustomRotor(name: "أوامر القتال السريعة (UIKit)") { predicate in
            let currentLabel = predicate.currentItem.targetElement?.accessibilityLabel ?? ""
            let currentIdx = combatCommands.firstIndex { $0.0 == currentLabel } ?? -1
            let nextIdx: Int
            if predicate.searchDirection == .next {
                nextIdx = (currentIdx + 1) % combatCommands.count
            } else {
                nextIdx = (currentIdx - 1 + combatCommands.count) % combatCommands.count
            }

            let command = combatCommands[nextIdx]
            Task { @MainActor in
                command.1()
            }

            let proxy = UIAccessibilityElement(accessibilityContainer: UIApplication.shared)
            proxy.accessibilityLabel = command.0
            return UIAccessibilityCustomRotorItemResult(targetElement: proxy, targetRange: nil)
        }

        return [commandRotor]
    }
}

private final class RotorHostView: UIView {}
#endif

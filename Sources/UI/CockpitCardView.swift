import SwiftUI

/// Standard focusable cockpit card designed strictly for VoiceOver Swipe + Double Tap + Custom Actions.
/// NEVER uses `allowsDirectInteraction`.
public struct CockpitCardView: View {
    public let title: String
    public let value: String
    public let hint: String
    public let systemImage: String
    public let tone: CockpitCardTone
    public let onActivate: (() -> Void)?
    public let onIncrement: (() -> Void)?
    public let onDecrement: (() -> Void)?
    public let customActions: [CardActionDescriptor]
    public let onFocus: (() -> Void)?

    public init(
        title: String,
        value: String,
        hint: String,
        systemImage: String,
        tone: CockpitCardTone = .normal,
        onActivate: (() -> Void)? = nil,
        onIncrement: (() -> Void)? = nil,
        onDecrement: (() -> Void)? = nil,
        customActions: [CardActionDescriptor] = [],
        onFocus: (() -> Void)? = nil
    ) {
        self.title = title
        self.value = value
        self.hint = hint
        self.systemImage = systemImage
        self.tone = tone
        self.onActivate = onActivate
        self.onIncrement = onIncrement
        self.onDecrement = onDecrement
        self.customActions = customActions
        self.onFocus = onFocus
    }

    public var body: some View {
        Button(action: { onActivate?() }) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: systemImage)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .frame(width: 40, height: 40)
                    .background(accentColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(value)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                if !customActions.isEmpty {
                    Image(systemName: "slider.horizontal.3")
                        .font(.footnote)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(backgroundColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(accentColor.opacity(0.45), lineWidth: tone == .critical ? 2.5 : 1)
                    )
            )
        }
        .buttonStyle(.plain)
        // Strict traditional VoiceOver card semantics (NO allowsDirectInteraction)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityHint(hint)
        .accessibilityAddTraits(onActivate != nil ? .isButton : .isStaticText)
        .modifier(ConditionalAdjustableModifier(onIncrement: onIncrement, onDecrement: onDecrement))
        .accessibilityActions {
            ForEach(customActions) { action in
                Button(action.name) {
                    action.perform()
                }
            }
        }
        .onAppear {
            _ = onFocus
        }
    }

    private var accentColor: Color {
        switch tone {
        case .normal: return .cyan
        case .active: return .green
        case .warning: return .orange
        case .critical: return .red
        }
    }

    private var backgroundColor: Color {
        switch tone {
        case .critical: return Color.red.opacity(0.14)
        case .warning: return Color.orange.opacity(0.11)
        case .active: return Color.green.opacity(0.10)
        case .normal: return Color(.secondarySystemBackground)
        }
    }
}

private struct ConditionalAdjustableModifier: ViewModifier {
    let onIncrement: (() -> Void)?
    let onDecrement: (() -> Void)?

    func body(content: Content) -> some View {
        if onIncrement != nil || onDecrement != nil {
            content.accessibilityAdjustableAction { direction in
                switch direction {
                case .increment:
                    onIncrement?()
                case .decrement:
                    onDecrement?()
                @unknown default:
                    break
                }
            }
        } else {
            content
        }
    }
}

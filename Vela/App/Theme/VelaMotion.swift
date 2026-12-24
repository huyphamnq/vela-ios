import SwiftUI
import UIKit

/// Canonical 120Hz SwiftUI spring and numeric animation curves for Vela.
enum VelaMotion {
    static let snappy: Animation = .spring(response: 0.28, dampingFraction: 0.86)
    static let smooth: Animation = .spring(response: 0.36, dampingFraction: 0.88)
    static let bouncy: Animation = .spring(response: 0.32, dampingFraction: 0.86)
    static let numeric: Animation = .snappy(duration: 0.26)
}

/// Tactile press-scale physics for buttons and interactive cards, honoring Reduce Motion.
struct VelaPressScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect((!reduceMotion && configuration.isPressed) ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.18, dampingFraction: 0.84), value: configuration.isPressed)
    }
}

/// Native Apple iOS-style segmented control with sliding opaque thumb.
struct VelaSegmentedPill<Item: Hashable & Identifiable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    var height: CGFloat = 32
    var padding: CGFloat = 3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                let isSelected = selection == item
                Button {
                    guard selection != item else { return }
                    UISelectionFeedbackGenerator().selectionChanged()
                    if reduceMotion {
                        selection = item
                    } else {
                        withAnimation(VelaMotion.snappy) {
                            selection = item
                        }
                    }
                } label: {
                    Text(title(item))
                        .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? VelaColor.textPrimary : VelaColor.textSecondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(VelaColor.card)
                                    .shadow(
                                        color: Color.black.opacity(colorScheme == .dark ? 0.0 : 0.06),
                                        radius: 2,
                                        y: 1
                                    )
                                    .matchedGeometryEffect(id: "velaSegmentedPill", in: pillNamespace)
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(padding)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(VelaColor.secondarySurface)
        )
    }
}

private struct VelaHorizontalCardMotionModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.scrollTransition(.interactive, axis: .horizontal) { view, phase in
                view
                    .scaleEffect(phase.isIdentity ? 1.0 : 0.96)
                    .opacity(phase.isIdentity ? 1.0 : 0.90)
            }
        }
    }
}

extension View {
    func velaHorizontalCardMotion() -> some View {
        modifier(VelaHorizontalCardMotionModifier())
    }
}

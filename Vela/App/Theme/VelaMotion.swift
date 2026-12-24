import SwiftUI
import UIKit

/// Canonical 120Hz SwiftUI spring and numeric animation curves for Vela.
enum VelaMotion {
    static let snappy: Animation = .spring(response: 0.28, dampingFraction: 0.82)
    static let smooth: Animation = .spring(response: 0.38, dampingFraction: 0.84)
    static let bouncy: Animation = .spring(response: 0.32, dampingFraction: 0.72)
    static let numeric: Animation = .snappy(duration: 0.28)
}

/// Tactile press-scale physics for buttons and interactive cards, honoring Reduce Motion.
struct VelaPressScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect((!reduceMotion && configuration.isPressed) ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.20, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

/// Reusable Liquid Glass segmented control with elastic `matchedGeometryEffect` pill glide.
struct VelaSegmentedPill<Item: Hashable & Identifiable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    var height: CGFloat = 36
    var padding: CGFloat = 4

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                                Capsule()
                                    .fill(VelaColor.tabActivePill)
                                    .matchedGeometryEffect(id: "velaSegmentedPill", in: pillNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(padding)
        .velaLiquidGlass(in: Capsule())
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

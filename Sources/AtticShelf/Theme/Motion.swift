import SwiftUI

/// Animation presets. Everything is short and soft; Reduce Motion turns movement off.
enum Motion {
    static let spring = Animation.spring(response: 0.35, dampingFraction: 0.85)
    static let quick = Animation.spring(response: 0.25, dampingFraction: 0.9)
}

/// Fades and slightly scales content in when it first appears.
struct AppearEffect: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false
    var delay: Double = 0

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .scaleEffect(visible || reduceMotion ? 1 : 0.96)
            .offset(y: visible || reduceMotion ? 0 : 6)
            .onAppear {
                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : Motion.spring.delay(delay)) { visible = true }
            }
    }
}

extension View {
    func appearEffect(delay: Double = 0) -> some View { modifier(AppearEffect(delay: delay)) }
}

extension AnyTransition {
    /// A subpage slides in from the right and fades.
    static var pageForward: AnyTransition {
        .move(edge: .trailing).combined(with: .opacity)
    }
}

/// Animates numbers digit by digit when they change.
struct NumericValue: ViewModifier {
    let value: Double

    func body(content: Content) -> some View {
        content
            .contentTransition(.numericText(value: value))
            .animation(Motion.spring, value: value)
    }
}

extension View {
    func numericValue(_ value: Double) -> some View { modifier(NumericValue(value: value)) }
}

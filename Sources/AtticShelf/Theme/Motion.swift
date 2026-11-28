import AppKit
import SwiftUI

/// Animation presets. Everything is short and soft.
/// With Reduce Motion on, movement becomes a short cross-fade.
enum Motion {
    static var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    static var spring: Animation {
        reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.35, dampingFraction: 0.85)
    }

    static var quick: Animation {
        reduceMotion ? .easeOut(duration: 0.08) : .spring(response: 0.25, dampingFraction: 0.9)
    }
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
        Motion.reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity)
    }

    static var pageBack: AnyTransition {
        Motion.reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity)
    }

    /// Cards appearing or hiding.
    static var card: AnyTransition {
        Motion.reduceMotion ? .opacity : .scale(scale: 0.96).combined(with: .opacity)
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

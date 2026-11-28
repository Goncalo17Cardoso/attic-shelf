import SwiftUI

/// Shared spacing and shapes. The palette is strictly monochrome:
/// only `.primary`, `.secondary` and opacities of them.
enum Theme {
    static let panelWidth: CGFloat = 340
    static let spacing: CGFloat = 12
    static let cornerRadius: CGFloat = 16
    static let track = Color.primary.opacity(0.12)
    static let selection = Color.primary.opacity(0.15)
}

extension Theme {
    /// True only while rendering README images: `ImageRenderer` cannot draw
    /// Liquid Glass, so a flat translucent stand-in is used instead.
    @MainActor static var isRenderingPreview = false
}

extension View {
    /// Glass surface used by cards and floating windows.
    @ViewBuilder
    func glassSurface(cornerRadius: CGFloat = Theme.cornerRadius) -> some View {
        if Theme.isRenderingPreview {
            background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(LinearGradient(colors: [.white.opacity(0.14), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.white.opacity(0.16), lineWidth: 1))
            }
        } else {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        }
    }

    /// A glass button, or its preview stand-in.
    @ViewBuilder
    func glassButtonStyle() -> some View {
        if Theme.isRenderingPreview {
            buttonStyle(.plain)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .glassSurface(cornerRadius: 10)
        } else {
            buttonStyle(.glass)
        }
    }
}

/// A thin capsule meter, filled with the primary colour.
struct Meter: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(Color.primary)
                    .frame(width: proxy.size.width * min(1, max(0, fraction)))
            }
        }
        .frame(height: 4)
        .animation(Motion.spring, value: fraction)
    }
}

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

extension View {
    /// Glass surface used by cards and floating windows.
    func glassSurface(cornerRadius: CGFloat = Theme.cornerRadius) -> some View {
        glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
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

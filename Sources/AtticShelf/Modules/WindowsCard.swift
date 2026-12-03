import AtticShelfCore
import SwiftUI

struct WindowsCard: View {
    @State private var trusted = Accessibility.isTrusted
    /// Forces the trusted layout (used when rendering README images).
    var previewTrusted = false

    private let grid: [(WindowPosition, String, String)] = [
        (.leftHalf, "rectangle.lefthalf.filled", "Left half"),
        (.rightHalf, "rectangle.righthalf.filled", "Right half"),
        (.topHalf, "rectangle.tophalf.filled", "Top half"),
        (.bottomHalf, "rectangle.bottomhalf.filled", "Bottom half"),
        (.maximize, "rectangle.fill", "Maximize"),
        (.topLeft, "rectangle.inset.topleft.filled", "Top left quarter"),
        (.topRight, "rectangle.inset.topright.filled", "Top right quarter"),
        (.bottomLeft, "rectangle.inset.bottomleft.filled", "Bottom left quarter"),
        (.bottomRight, "rectangle.inset.bottomright.filled", "Bottom right quarter"),
        (.center, "rectangle.center.inset.filled", "Center"),
    ]

    var body: some View {
        ModuleCard(title: "Windows", systemImage: "macwindow") {
            if trusted || previewTrusted {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
                    ForEach(grid, id: \.1) { position, symbol, help in
                        Button { WindowMover.apply(position) } label: {
                            Image(systemName: symbol)
                                .font(.system(size: 15))
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .glassSurface(cornerRadius: 8)
                        .help(help)
                    }
                }
            } else {
                PermissionRow(text: "Window management needs Accessibility access.")
            }
        }
        .onAppear { trusted = Accessibility.isTrusted }
    }
}

struct PermissionRow: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text).font(.callout).foregroundStyle(.secondary)
            Text("Already on the list? Remove Attic Shelf with – and add it again.")
                .font(.caption).foregroundStyle(.tertiary)
            Button("Grant Accessibility access") {
                Accessibility.request()
                Accessibility.openSettings()
            }
            .buttonStyle(.borderless)
            .font(.callout.weight(.semibold))
        }
    }
}

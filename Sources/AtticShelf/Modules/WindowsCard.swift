import AtticShelfCore
import SwiftUI

struct WindowsCard: View {
    @State private var trusted = Accessibility.isTrusted
    /// Forces the trusted layout (used when rendering README images).
    var previewTrusted = false

    private let grid: [(WindowPosition, String, String)] = [
        (.leftHalf, "rectangle.lefthalf.filled", "Metade esquerda"),
        (.rightHalf, "rectangle.righthalf.filled", "Metade direita"),
        (.topHalf, "rectangle.tophalf.filled", "Metade de cima"),
        (.bottomHalf, "rectangle.bottomhalf.filled", "Metade de baixo"),
        (.maximize, "rectangle.fill", "Maximizar"),
        (.topLeft, "rectangle.inset.topleft.filled", "Quarto superior esquerdo"),
        (.topRight, "rectangle.inset.topright.filled", "Quarto superior direito"),
        (.bottomLeft, "rectangle.inset.bottomleft.filled", "Quarto inferior esquerdo"),
        (.bottomRight, "rectangle.inset.bottomright.filled", "Quarto inferior direito"),
        (.center, "rectangle.center.inset.filled", "Centrar"),
    ]

    var body: some View {
        ModuleCard(title: "Janelas", systemImage: "macwindow") {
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
                PermissionRow(text: "A gestão de janelas precisa de acesso de Acessibilidade.")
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
            Button("Dar acesso de Acessibilidade") {
                Accessibility.request()
                Accessibility.openSettings()
            }
            .buttonStyle(.borderless)
            .font(.callout.weight(.semibold))
        }
    }
}

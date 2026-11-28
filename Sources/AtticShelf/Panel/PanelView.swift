import SwiftUI

struct PanelView: View {
    @Environment(PanelNavigation.self) private var navigation

    var body: some View {
        GlassEffectContainer(spacing: Theme.spacing) {
            VStack(spacing: Theme.spacing) {
                switch navigation.route {
                case .home:
                    home
                case .clipboard:
                    SubpageView(title: "Clipboard") { Text("Em breve").foregroundStyle(.secondary) }
                case .settings:
                    SubpageView(title: "Definições") { Text("Em breve").foregroundStyle(.secondary) }
                }
            }
            .padding(Theme.spacing)
        }
        .frame(width: Theme.panelWidth)
        .tint(.primary)
    }

    private var home: some View {
        VStack(spacing: Theme.spacing) {
            ModuleCard(title: "Attic Shelf", systemImage: "books.vertical") {
                Text("Pronto").foregroundStyle(.secondary)
            }
            footer
        }
    }

    private var footer: some View {
        HStack {
            Button { navigation.route = .settings } label: { Image(systemName: "gearshape") }
            Spacer()
            Button("Sair") { NSApp.terminate(nil) }
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
    }
}

/// A subview inside the panel with a back button.
struct SubpageView<Content: View>: View {
    @Environment(PanelNavigation.self) private var navigation
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing) {
            Button { navigation.route = .home } label: {
                Label(title, systemImage: "chevron.left").font(.headline)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.primary)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

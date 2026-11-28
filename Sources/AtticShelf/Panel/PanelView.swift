import SwiftUI

struct PanelView: View {
    @Environment(PanelNavigation.self) private var navigation
    @Environment(AppServices.self) private var services

    var body: some View {
        GlassEffectContainer(spacing: Theme.spacing) {
            VStack(spacing: Theme.spacing) {
                switch navigation.route {
                case .home:
                    home
                case .clipboard:
                    ClipboardListView(store: services.clipboard)
                case .settings:
                    SubpageView(title: "Definições") { Text("Em breve").foregroundStyle(.secondary) }
                }
            }
            .padding(Theme.spacing)
        }
        .frame(width: Theme.panelWidth)
        .onAppear {
            services.system.setActive(true)
            Task { await services.claude.refresh(force: false) }
        }
        .onDisappear {
            services.system.setActive(false)
        }
        .tint(.primary)
    }

    private var home: some View {
        VStack(spacing: Theme.spacing) {
            ClaudeCard(store: services.claude)
            SystemCard(store: services.system)
            if let battery = services.battery.state {
                BatteryCard(state: battery)
            }
            ClipboardCard(store: services.clipboard)
            WindowsCard()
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

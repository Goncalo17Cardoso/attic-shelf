import SwiftUI

struct PanelView: View {
    @Environment(PanelNavigation.self) private var navigation
    @Environment(AppServices.self) private var services

    var body: some View {
        GlassEffectContainer(spacing: Theme.spacing) {
            VStack(spacing: Theme.spacing) {
                switch navigation.route {
                case .home:
                    home.transition(.move(edge: .leading).combined(with: .opacity))
                case .clipboard:
                    ClipboardListView(store: services.clipboard).transition(.pageForward)
                case .settings:
                    SubpageView(title: "Definições") { Text("Em breve").foregroundStyle(.secondary) }
                        .transition(.pageForward)
                }
            }
            .padding(Theme.spacing)
        }
        .frame(width: Theme.panelWidth)
        .onAppear {
            services.system.setActive(true)
            services.switcher.install()
            Task { await services.claude.refresh(force: false) }
        }
        .onDisappear {
            services.system.setActive(false)
        }
        .tint(.primary)
    }

    private var home: some View {
        VStack(spacing: Theme.spacing) {
            ClaudeCard(store: services.claude).appearEffect(delay: 0)
            SystemCard(store: services.system).appearEffect(delay: 0.03)
            if let battery = services.battery.state {
                BatteryCard(state: battery).appearEffect(delay: 0.06)
            }
            ClipboardCard(store: services.clipboard).appearEffect(delay: 0.09)
            WindowsCard().appearEffect(delay: 0.12)
            CleaningCard(controller: services.cleaning).appearEffect(delay: 0.15)
            footer
        }
    }

    private var footer: some View {
        HStack {
            Button { navigation.go(.settings) } label: { Image(systemName: "gearshape") }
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
            Button { navigation.go(.home) } label: {
                Label(title, systemImage: "chevron.left").font(.headline)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.primary)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

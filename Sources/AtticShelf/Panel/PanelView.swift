import AtticShelfCore
import SwiftUI

struct PanelView: View {
    @Environment(PanelNavigation.self) private var navigation
    @Environment(AppServices.self) private var services

    var body: some View {
        GlassEffectContainer(spacing: Theme.spacing) {
            VStack(spacing: Theme.spacing) {
                switch navigation.route {
                case .home:
                    home.transition(.pageBack)
                case .clipboard:
                    ClipboardListView(store: services.clipboard).transition(.pageForward)
                case .settings:
                    SettingsView().transition(.pageForward)
                case .cleanup:
                    CleanupListView(store: services.cleanup).transition(.pageForward)
                }
            }
            .padding(Theme.spacing)
        }
        .frame(width: Theme.panelWidth)
        .background(WindowReader { services.panelWindow = $0 })
        .onAppear {
            services.system.setActive(true)
            AccessibilityStatus.shared.refresh()
            services.outsideClick.start(
                panelFrames: { [weak services] in
                    guard let window = services?.panelWindow, window.isVisible else { return [] }
                    return [window.frame]
                },
                onOutside: { [weak services] in PanelWindow.close(services?.panelWindow) }
            )
            services.switcher.install()
            Task { await services.claude.refresh(force: false) }
        }
        .onDisappear {
            services.system.setActive(false)
            navigation.go(.home)
        }
        .tint(.primary)
    }

    private var visibleModules: [Module] {
        let settings = services.settings.settings
        return settings.modules.filter { !settings.hiddenModules.contains($0) }
    }

    private var home: some View {
        VStack(spacing: Theme.spacing) {
            ForEach(Array(visibleModules.enumerated()), id: \.element) { index, module in
                card(for: module)
                    .appearEffect(delay: Double(index) * 0.03)
                    .transition(.card)
            }
            footer
        }
    }

    @ViewBuilder
    private func card(for module: Module) -> some View {
        switch module {
        case .claude: ClaudeCard(store: services.claude)
        case .system: SystemCard(store: services.system)
        case .battery:
            if let battery = services.battery.state { BatteryCard(state: battery) }
        case .clipboard: ClipboardCard(store: services.clipboard)
        case .windows: WindowsCard()
        case .cleaning: CleaningCard(controller: services.cleaning)
        case .diskCleanup: CleanupCard(store: services.cleanup)
        }
    }

    private var footer: some View {
        HStack {
            Button { navigation.go(.settings) } label: { Image(systemName: "gearshape") }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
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

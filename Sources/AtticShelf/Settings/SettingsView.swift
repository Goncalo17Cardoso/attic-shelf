import AtticShelfCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @Environment(AppServices.self) private var services
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var accessibility = Accessibility.isTrusted

    private var settings: SettingsStore { services.settings }

    var body: some View {
        SubpageView(title: "Settings") {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.spacing) {
                    section("Modules") { modules }
                    section("Menu bar") { menuBar }
                    section("Shortcuts") { hotkeys }
                    section("Permissions") { permissions }
                }
            }
            .frame(height: 440)
        }
        .onAppear { accessibility = Accessibility.isTrusted }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            content()
        }
        .padding(Theme.spacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassSurface()
    }

    private var modules: some View {
        VStack(spacing: 4) {
            ForEach(Array(settings.settings.modules.enumerated()), id: \.element) { index, module in
                HStack(spacing: 6) {
                    Toggle(module.title, isOn: Binding(
                        get: { !settings.settings.hiddenModules.contains(module) },
                        set: { visible in
                            withAnimation(Motion.spring) {
                                if visible { settings.settings.hiddenModules.remove(module) }
                                else { settings.settings.hiddenModules.insert(module) }
                            }
                        }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    Spacer()
                    Button { move(index, by: -1) } label: { Image(systemName: "chevron.up") }
                        .disabled(index == 0)
                    Button { move(index, by: 1) } label: { Image(systemName: "chevron.down") }
                        .disabled(index == settings.settings.modules.count - 1)
                }
                .buttonStyle(.borderless)
                .font(.callout)
            }
        }
    }

    private func move(_ index: Int, by offset: Int) {
        let target = index + offset
        guard settings.settings.modules.indices.contains(target) else { return }
        withAnimation(Motion.spring) { settings.settings.modules.swapAt(index, target) }
    }

    private var menuBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Text next to the icon", selection: Binding(
                get: { settings.settings.menuBarText },
                set: { settings.settings.menuBarText = $0; services.apply(settings.settings) }
            )) {
                ForEach(MenuBarText.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .font(.callout)
            Picker("Notch island", selection: Binding(
                get: { settings.settings.notchIsland },
                set: { settings.settings.notchIsland = $0; services.apply(settings.settings) }
            )) {
                Text("Automatic").tag(Bool?.none)
                Text("On").tag(Bool?.some(true))
                Text("Off").tag(Bool?.some(false))
            }
            .font(.callout)
            Toggle("Launch at login", isOn: Binding(
                get: { launchAtLogin },
                set: { enabled in
                    do {
                        if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    } catch {
                        NSLog("Attic Shelf: launch at login failed: \(error)")
                    }
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }
            ))
            .toggleStyle(.switch)
            .controlSize(.mini)
            .font(.callout)
        }
    }

    private var hotkeys: some View {
        VStack(spacing: 6) {
            ForEach(HotkeyAction.allCases, id: \.self) { action in
                HStack {
                    Text(action.title).font(.callout)
                    Spacer()
                    HotkeyRecorder(hotkey: settings.settings.hotkeys[action]) { hotkey in
                        settings.settings.hotkeys[action] = hotkey
                        services.apply(settings.settings)
                    }
                }
            }
            HStack {
                Text("Switch windows").font(.callout)
                Spacer()
                Text("⌥⇥").font(.callout.monospaced()).foregroundStyle(.secondary)
            }
            Button("Reset shortcuts") {
                settings.settings.hotkeys = HotkeyAction.defaults
                services.apply(settings.settings)
            }
            .buttonStyle(.borderless)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Accessibility").font(.callout)
                Spacer()
                if accessibility {
                    Text("Granted").font(.callout).foregroundStyle(.secondary)
                } else {
                    Button("Grant access") {
                        Accessibility.request()
                        Accessibility.openSettings()
                    }
                    .buttonStyle(.borderless)
                    .font(.callout.weight(.semibold))
                }
            }
            HStack {
                Text("Claude Code").font(.callout)
                Spacer()
                Text(claudeStatus).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var claudeStatus: String {
        switch services.claude.state {
        case .loaded: "Connected"
        case .loading: "Checking…"
        case .noCredentials: "Not signed in"
        case .sessionExpired: "Session expired"
        case .accessDenied: "Access denied"
        case .unavailable: "Offline"
        }
    }
}

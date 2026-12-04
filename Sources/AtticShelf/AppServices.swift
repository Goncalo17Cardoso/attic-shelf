import AtticShelfCore
import SwiftUI

/// Owns every long-lived store so the panel can come and go.
@MainActor @Observable
final class AppServices {
    static let shared = AppServices()

    let navigation = PanelNavigation()
    let claude = ClaudeUsageStore()
    let system = SystemStatsStore()
    let battery = BatteryMonitor()
    let clipboard = ClipboardStore()
    private var picker: FloatingPanel?
    let switcher = SwitcherController()
    let cleaning = CleaningController()
    let settings = SettingsStore()
    let cleanup = CleanupStore()
    let nowPlaying = NowPlayingStore()
    @ObservationIgnored private(set) lazy var notch = NotchController(services: self)
    let outsideClick = OutsideClickGuard()
    weak var panelWindow: NSWindow?

    private init() {}

    /// Applies settings that affect background work. Called after every change.
    func apply(_ settings: AppSettings) {
        registerHotkeys(settings.hotkeys)
        system.setActive(settings.menuBarText == .cpu, reason: .menuBar)
        notch.update(setting: settings.notchIsland)
    }

    /// Called once the app has finished launching.
    func start() {
        claude.start()
        battery.start()
        clipboard.start()
        nowPlaying.start()
        WindowMover.trackActiveApp()
        switcher.install()
        // The ⌥Tab tap can only be installed once access exists.
        AccessibilityStatus.shared.onGranted = { [weak self] in self?.switcher.install() }
        apply(settings.settings)
    }

    func registerHotkeys(_ bindings: [HotkeyAction: Hotkey]) {
        HotkeyCenter.shared.register(bindings) { [weak self] action in
            self?.handle(action)
        }
    }

    private func handle(_ action: HotkeyAction) {
        switch action {
        case .clipboard:
            showClipboardPicker()
        default:
            if let position = WindowPosition(action) { WindowMover.apply(position) }
        }
    }

    func showClipboardPicker() {
        picker?.close()
        let panel = FloatingPanel { [clipboard] in
            ClipboardPicker(store: clipboard) { [weak self] in self?.picker?.close() }
        }
        panel.onClose = { [weak self] in self?.picker = nil }
        picker = panel
        panel.show(near: NSEvent.mouseLocation)
    }
}

import Foundation
import Observation

public enum Module: String, CaseIterable, Codable, Sendable {
    case claude, system, battery, clipboard, windows, cleaning, diskCleanup

    public var title: String {
        switch self {
        case .claude: "Claude"
        case .system: "System"
        case .battery: "Battery"
        case .clipboard: "Clipboard"
        case .windows: "Windows"
        case .cleaning: "Keyboard cleaning"
        case .diskCleanup: "Disk cleanup"
        }
    }
}

public enum MenuBarText: String, CaseIterable, Codable, Sendable {
    case none, claudeSession, claudeWeek, claudeBoth, cpu, battery

    public var title: String {
        switch self {
        case .none: "Nothing"
        case .claudeSession: "Claude session"
        case .claudeWeek: "Claude week"
        case .claudeBoth: "Claude session + week"
        case .cpu: "CPU"
        case .battery: "Battery"
        }
    }
}

extension MenuBarText {
    /// The Claude text for the menu bar, or nil for non-Claude options or missing data.
    public func claudeText(for usage: ClaudeUsage) -> String? {
        let session = usage.fiveHour.map { Formatters.percent($0.utilization) }
        let week = usage.sevenDay.map { Formatters.percent($0.utilization) }
        switch self {
        case .claudeSession: return session
        case .claudeWeek: return week
        case .claudeBoth: return [session, week].compactMap { $0 }.joined(separator: " · ").nilIfEmpty
        default: return nil
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

extension HotkeyAction: CodingKeyRepresentable {}

public struct AppSettings: Codable, Equatable, Sendable {
    public var modules: [Module]
    public var hiddenModules: Set<Module>
    public var menuBarText: MenuBarText
    public var hotkeys: [HotkeyAction: Hotkey]
    /// The notch island: nil = automatic (on for notched Macs without Apple's island).
    public var notchIsland: Bool?

    public static let `default` = AppSettings(
        modules: Module.allCases,
        hiddenModules: [],
        menuBarText: .none,
        hotkeys: HotkeyAction.defaults
    )

    public init(modules: [Module], hiddenModules: Set<Module>, menuBarText: MenuBarText, hotkeys: [HotkeyAction: Hotkey]) {
        self.modules = modules
        self.hiddenModules = hiddenModules
        self.menuBarText = menuBarText
        self.hotkeys = hotkeys
    }

    /// Decodes saved settings, filling in anything added in later versions.
    /// Unreadable data gives the defaults.
    public static func decode(_ data: Data) -> AppSettings {
        guard var settings = try? JSONDecoder().decode(AppSettings.self, from: data) else { return .default }
        var seen = Set<Module>()
        settings.modules = settings.modules.filter { seen.insert($0).inserted }
        settings.modules += Module.allCases.filter { !seen.contains($0) }
        for (action, hotkey) in HotkeyAction.defaults where settings.hotkeys[action] == nil {
            settings.hotkeys[action] = hotkey
        }
        return settings
    }
}

/// Persists `AppSettings` as JSON in UserDefaults.
@MainActor @Observable
public final class SettingsStore {
    public static let key = "settings.v1"

    public var settings: AppSettings {
        didSet { save() }
    }

    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.settings = defaults.data(forKey: Self.key).map(AppSettings.decode) ?? .default
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: Self.key)
        }
    }
}

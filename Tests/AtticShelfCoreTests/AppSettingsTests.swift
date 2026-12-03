import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct AppSettingsTests {
    @Test func defaults() {
        let settings = AppSettings.default
        #expect(settings.modules == [.claude, .system, .battery, .clipboard, .windows, .cleaning, .diskCleanup])
        #expect(settings.hiddenModules.isEmpty)
        #expect(settings.menuBarText == .none)
        #expect(settings.hotkeys == HotkeyAction.defaults)
    }

    @Test func roundTrip() throws {
        var settings = AppSettings.default
        settings.modules = [.battery, .claude, .system, .clipboard, .windows, .cleaning, .diskCleanup]
        settings.hiddenModules = [.windows]
        settings.menuBarText = .claudeSession
        settings.hotkeys[.clipboard] = Hotkey(keyCode: 9, modifiers: [.command, .shift])
        let data = try JSONEncoder().encode(settings)
        #expect(AppSettings.decode(data) == settings)
    }

    @Test func missingModuleIsAppended() throws {
        let json = #"{"modules":["system","claude","battery","clipboard","windows"],"hiddenModules":[],"menuBarText":"cpu","hotkeys":{}}"#
        let settings = AppSettings.decode(Data(json.utf8))
        #expect(settings.modules == [.system, .claude, .battery, .clipboard, .windows, .cleaning, .diskCleanup])
        #expect(settings.menuBarText == .cpu)
        #expect(settings.hotkeys == HotkeyAction.defaults)
    }

    @Test func notchSettingDefaultsToAutomaticAndRoundTrips() throws {
        #expect(AppSettings.default.notchIsland == nil)
        let old = #"{"modules":["claude"],"hiddenModules":[],"menuBarText":"none","hotkeys":{}}"#
        #expect(AppSettings.decode(Data(old.utf8)).notchIsland == nil)
        var settings = AppSettings.default
        settings.notchIsland = false
        #expect(AppSettings.decode(try JSONEncoder().encode(settings)).notchIsland == false)
    }

    @Test func unknownJSONGivesDefault() {
        #expect(AppSettings.decode(Data("garbage".utf8)) == .default)
        #expect(AppSettings.decode(Data(#"{"modules":["nope"]}"#.utf8)) == .default)
    }
}

import Testing
@testable import AtticShelfCore

@Suite struct HotkeyTests {
    @Test func display() {
        #expect(Hotkey(keyCode: 123, modifiers: [.control, .option]).display == "⌃⌥←")
        #expect(Hotkey(keyCode: 9, modifiers: [.command, .shift]).display == "⇧⌘V")
        #expect(Hotkey(keyCode: 49, modifiers: [.option]).display == "⌥Space")
        #expect(HotkeyAction.clipboard.title == "Clipboard history")
    }

    @Test func defaults() {
        #expect(HotkeyAction.defaults[.clipboard] == Hotkey(keyCode: 9, modifiers: [.control, .option]))
        #expect(HotkeyAction.defaults[.maximize] == Hotkey(keyCode: 36, modifiers: [.control, .option]))
        #expect(HotkeyAction.defaults.count == HotkeyAction.allCases.count)
    }
}

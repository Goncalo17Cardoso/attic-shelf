import CoreGraphics
import Testing
@testable import AtticShelfCore

@MainActor @Suite struct SwitcherTapTests {
    @Test func showRunsAfterTheCallbackReturns() async {
        let tap = SwitcherTap()
        var shown = false
        tap.onShow = { _ in shown = true }
        let swallowed = tap.shouldSwallow(type: .keyDown, key: SwitcherTap.tabKey, flags: .maskAlternate)
        #expect(swallowed)
        #expect(!shown)
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(20))
        #expect(shown)
    }

    @Test func releasingOptionWhileTapDisabledEndsSwitcher() {
        var flags: CGEventFlags = .maskAlternate
        let tap = SwitcherTap(currentFlags: { flags })
        var committed = false
        tap.onCommit = { committed = true }
        _ = tap.shouldSwallow(type: .keyDown, key: SwitcherTap.tabKey, flags: .maskAlternate)
        #expect(tap.isShowing)
        flags = []
        _ = tap.shouldSwallow(type: .tapDisabledByTimeout, key: 0, flags: [])
        #expect(!tap.isShowing)
        #expect(committed)
    }
}

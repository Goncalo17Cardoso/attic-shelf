import Testing
@testable import AtticShelfCore

@Suite struct SwitcherModelTests {
    func entries(_ count: Int) -> [SwitcherEntry] {
        (0..<count).map { SwitcherEntry(id: "\($0)", pid: 1, appName: "App", title: "Janela \($0)") }
    }

    @Test func startsOnSecondEntryAndWraps() {
        var model = SwitcherModel(entries: entries(3))
        #expect(model.selected == 1)
        model.next()
        model.next()
        #expect(model.selected == 0)
        model.previous()
        #expect(model.selected == 2)
    }

    @Test func singleEntry() {
        var model = SwitcherModel(entries: entries(1))
        #expect(model.selected == 0)
        model.next()
        #expect(model.selected == 0)
    }

    @Test func empty() {
        var model = SwitcherModel(entries: [])
        model.next()
        model.previous()
        #expect(model.selected == 0)
        #expect(model.selectedEntry == nil)
    }
}

import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct ClipboardHistoryTests {
    func text(_ value: String, pinned: Bool = false) -> ClipboardItem {
        ClipboardItem.text(value, pinned: pinned)
    }

    @Test func dropsOldestBeyondLimit() {
        var history = ClipboardHistory(limit: 50)
        for index in 0..<51 { history.add(text("item \(index)")) }
        #expect(history.items.count == 50)
        #expect(history.items.first?.text == "item 50")
        #expect(!history.items.contains { $0.text == "item 0" })
    }

    @Test func pinnedSurviveEviction() {
        var history = ClipboardHistory(limit: 50)
        for index in 0..<3 { history.add(text("pinned \(index)", pinned: true)) }
        for index in 0..<48 { history.add(text("item \(index)")) }
        #expect(history.items.count == 50)
        for index in 0..<3 { #expect(history.items.contains { $0.text == "pinned \(index)" }) }
        #expect(!history.items.contains { $0.text == "item 0" })
    }

    @Test func duplicateMovesToTop() {
        var history = ClipboardHistory(limit: 50)
        history.add(text("a"))
        history.add(text("b"))
        let original = history.items[1]
        history.togglePin(original.id)
        history.add(text("a"))
        #expect(history.items.count == 2)
        #expect(history.items[0].id == original.id)
        #expect(history.items[0].pinned)
    }

    @Test func clearUnpinnedKeepsPinned() {
        var history = ClipboardHistory(limit: 50)
        history.add(text("keep", pinned: true))
        history.add(text("drop"))
        history.clearUnpinned()
        #expect(history.items.map(\.text) == ["keep"])
    }

    @Test func removeById() {
        var history = ClipboardHistory(limit: 50)
        history.add(text("x"))
        history.remove(history.items[0].id)
        #expect(history.items.isEmpty)
    }

    @Test func searchIgnoresCaseAndDiacritics() {
        var history = ClipboardHistory(limit: 50)
        history.add(text("Ação rápida"))
        history.add(text("outra coisa"))
        #expect(history.search("acao").map(\.text) == ["Ação rápida"])
        #expect(history.search("").count == 2)
    }

    @Test func ignoresSensitiveTypes() {
        #expect(ClipboardHistory.shouldIgnore(types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
        #expect(ClipboardHistory.shouldIgnore(types: ["org.nspasteboard.TransientType"]))
        #expect(!ClipboardHistory.shouldIgnore(types: ["public.utf8-plain-text"]))
    }
}

@Suite struct ClipboardLimitsTests {
    @Test func hugeTextIsNotStored() {
        #expect(ClipboardHistory.accepts(text: "ok"))
        #expect(!ClipboardHistory.accepts(text: String(repeating: "a", count: ClipboardHistory.maxTextBytes + 1)))
        #expect(!ClipboardHistory.accepts(text: "   \n"))
    }
}

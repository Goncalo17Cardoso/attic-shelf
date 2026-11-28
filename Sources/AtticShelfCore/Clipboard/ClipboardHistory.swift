import Foundation

/// Pure history rules: newest first, no duplicates, pinned items never evicted.
public struct ClipboardHistory: Sendable {
    public static let sensitiveTypes: Set<String> = [
        "org.nspasteboard.ConcealedType",
        "org.nspasteboard.TransientType",
    ]

    /// Bigger text (e.g. a pasted log file) is not kept.
    public static let maxTextBytes = 1024 * 1024

    public private(set) var items: [ClipboardItem]
    public let limit: Int

    public init(items: [ClipboardItem] = [], limit: Int = 50) {
        self.items = items
        self.limit = limit
    }

    public mutating func add(_ item: ClipboardItem) {
        if let index = items.firstIndex(where: { $0.contentHash == item.contentHash }) {
            var existing = items.remove(at: index)
            existing.copiedAt = item.copiedAt
            items.insert(existing, at: 0)
            return
        }
        items.insert(item, at: 0)
        while items.count > limit, let index = items.lastIndex(where: { !$0.pinned }) {
            items.remove(at: index)
        }
    }

    public mutating func togglePin(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].pinned.toggle()
    }

    public mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    public mutating func clearUnpinned() {
        items.removeAll { !$0.pinned }
    }

    public func search(_ query: String) -> [ClipboardItem] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return items }
        return items.filter {
            $0.text?.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }

    public static func accepts(text: String) -> Bool {
        text.utf8.count <= maxTextBytes && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public static func shouldIgnore(types: [String]) -> Bool {
        types.contains { sensitiveTypes.contains($0) }
    }
}

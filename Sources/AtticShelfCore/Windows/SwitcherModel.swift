import Darwin

public struct SwitcherEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let pid: pid_t
    public let appName: String
    public let title: String

    public init(id: String, pid: pid_t, appName: String, title: String) {
        self.id = id
        self.pid = pid
        self.appName = appName
        self.title = title
    }
}

/// Selection state of the ⌥Tab switcher. Starts on the second entry, like ⌘Tab.
public struct SwitcherModel: Sendable {
    public var entries: [SwitcherEntry]
    public private(set) var selected: Int

    public init(entries: [SwitcherEntry]) {
        self.entries = entries
        self.selected = entries.count >= 2 ? 1 : 0
    }

    public var selectedEntry: SwitcherEntry? {
        entries.indices.contains(selected) ? entries[selected] : nil
    }

    public mutating func next() {
        guard !entries.isEmpty else { return }
        selected = (selected + 1) % entries.count
    }

    public mutating func previous() {
        guard !entries.isEmpty else { return }
        selected = (selected - 1 + entries.count) % entries.count
    }
}

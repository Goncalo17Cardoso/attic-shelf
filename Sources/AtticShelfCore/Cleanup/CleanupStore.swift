import AppKit
import Observation

public struct CleanupResult: Equatable, Sendable {
    public let movedCount: Int
    public let movedSize: UInt64
    public let failedCount: Int
}

/// Scans for removable files, keeps the user's selection and moves it to the Trash.
@MainActor @Observable
public final class CleanupStore {
    public private(set) var items: [CleanupItem] = []
    public private(set) var selection: Set<URL> = []
    public private(set) var hasScanned = false
    public private(set) var isScanning = false
    public private(set) var isCleaning = false
    public private(set) var lastResult: CleanupResult?

    @ObservationIgnored private let scanner: @Sendable () -> [CleanupItem]
    @ObservationIgnored private let trash: @Sendable (URL) throws -> Void

    public init(
        scan: @escaping @Sendable () -> [CleanupItem] = { CleanupScanner().scan() },
        trash: @escaping @Sendable (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    ) {
        self.scanner = scan
        self.trash = trash
    }

    public var totalSize: UInt64 { items.reduce(0) { $0 + $1.size } }
    public var selectedSize: UInt64 { items.filter { selection.contains($0.url) }.reduce(0) { $0 + $1.size } }

    public func isSelected(_ item: CleanupItem) -> Bool { selection.contains(item.url) }

    public func toggle(_ item: CleanupItem) {
        if selection.contains(item.url) { selection.remove(item.url) } else { selection.insert(item.url) }
    }

    public func setCategory(_ category: CleanupCategory, selected: Bool) {
        for item in items where item.category == category {
            if selected { selection.insert(item.url) } else { selection.remove(item.url) }
        }
    }

    /// Scans off the main thread; everything found starts selected.
    public func scan() async {
        guard !isScanning else { return }
        isScanning = true
        lastResult = nil
        let scanner = self.scanner
        let found = await Task.detached(priority: .utility) { scanner() }.value
        items = found
        selection = Set(found.map(\.url))
        hasScanned = true
        isScanning = false
    }

    /// Moves the selected items to the Trash. Items that fail stay in the list.
    public func moveSelectedToTrash() async {
        guard !isCleaning else { return }
        isCleaning = true
        let chosen = items.filter { selection.contains($0.url) }
        let trash = self.trash
        let failed: Set<URL> = await Task.detached(priority: .utility) {
            var failed = Set<URL>()
            for item in chosen {
                do { try trash(item.url) } catch { failed.insert(item.url) }
            }
            return failed
        }.value
        let moved = chosen.filter { !failed.contains($0.url) }
        let movedURLs = Set(moved.map(\.url))
        items.removeAll { movedURLs.contains($0.url) }
        selection.subtract(movedURLs)
        lastResult = CleanupResult(movedCount: moved.count, movedSize: moved.reduce(0) { $0 + $1.size }, failedCount: failed.count)
        isCleaning = false
    }

    /// Empties the Trash through Finder (asks once for permission to control Finder).
    /// Returns false if Finder refused or the user denied permission.
    @discardableResult
    public func emptyTrash() -> Bool {
        var error: NSDictionary?
        NSAppleScript(source: "tell application \"Finder\" to empty trash")?.executeAndReturnError(&error)
        return error == nil
    }
}

import Foundation

/// Files parked in the notch: references to files, newest last, no duplicates.
/// The files themselves are never copied or moved by the shelf.
public struct FileShelf: Sendable {
    public private(set) var items: [URL] = []

    public init() {}

    public mutating func add(_ urls: [URL]) {
        for url in urls.map(\.standardizedFileURL) where !items.contains(url) {
            items.append(url)
        }
    }

    public mutating func remove(_ url: URL) {
        items.removeAll { $0 == url.standardizedFileURL }
    }

    public mutating func clear() {
        items.removeAll()
    }

    /// Drops files that were moved away or deleted since they were added.
    public mutating func pruneMissing() {
        items.removeAll { !FileManager.default.fileExists(atPath: $0.path) }
    }
}

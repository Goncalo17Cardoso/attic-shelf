import Foundation

public enum CleanupCategory: String, CaseIterable, Sendable {
    case caches, logs, temporary, developer

    public var title: String {
        switch self {
        case .caches: "App caches"
        case .logs: "Logs"
        case .temporary: "Temporary files"
        case .developer: "Developer caches"
        }
    }
}

public struct CleanupItem: Identifiable, Equatable, Hashable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let name: String
    public let category: CleanupCategory
    public let size: UInt64

    public init(url: URL, name: String, category: CleanupCategory, size: UInt64) {
        self.url = url
        self.name = name
        self.category = category
        self.size = size
    }
}

/// Finds caches, logs and temporary files in the user's own folders.
/// Never looks at system folders or anything that needs an administrator password.
public struct CleanupScanner: Sendable {
    /// Temporary files younger than this may still be in use.
    public static let temporaryMinimumAge: TimeInterval = 3 * 86_400

    let home: URL
    let temporaryDirectory: URL
    let now: @Sendable () -> Date

    public init(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        temporaryDirectory: URL = URL(fileURLWithPath: NSTemporaryDirectory()),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.home = home
        self.temporaryDirectory = temporaryDirectory
        self.now = now
    }

    public func scan() -> [CleanupItem] {
        var items: [CleanupItem] = []
        items += children(of: home.appending(path: "Library/Caches"), category: .caches)
        items += children(of: home.appending(path: "Library/Logs"), category: .logs)
        let cutoff = now().addingTimeInterval(-Self.temporaryMinimumAge)
        items += children(of: temporaryDirectory, category: .temporary) { url in
            let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            return (modified ?? .distantFuture) < cutoff
        }
        let developer: [(String, String)] = [
            ("Xcode DerivedData", "Library/Developer/Xcode/DerivedData"),
            ("Simulator caches", "Library/Developer/CoreSimulator/Caches"),
            ("npm cache", ".npm/_cacache"),
            ("~/.cache", ".cache"),
        ]
        for (name, path) in developer {
            let url = home.appending(path: path)
            guard isRealFolderOrFile(url) else { continue }
            let size = Self.size(of: url)
            if size > 0 { items.append(CleanupItem(url: url, name: name, category: .developer, size: size)) }
        }
        let order = Dictionary(uniqueKeysWithValues: CleanupCategory.allCases.enumerated().map { ($1, $0) })
        return items.sorted {
            order[$0.category]! != order[$1.category]! ? order[$0.category]! < order[$1.category]! : $0.size > $1.size
        }
    }

    private func children(of folder: URL, category: CleanupCategory, include: (URL) -> Bool = { _ in true }) -> [CleanupItem] {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return [] }
        return names.compactMap { name in
            let url = folder.appending(path: name)
            guard isRealFolderOrFile(url), include(url) else { return nil }
            let size = Self.size(of: url)
            return size > 0 ? CleanupItem(url: url, name: name, category: category, size: size) : nil
        }
    }

    /// Skips symbolic links, so a link inside a cache folder can't lead outside it.
    private func isRealFolderOrFile(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey]) else { return false }
        return values.isSymbolicLink != true && FileManager.default.fileExists(atPath: url.path)
    }

    /// Bytes on disk, counting every file inside a folder. Unreadable parts are skipped.
    static func size(of url: URL) -> UInt64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey]
        func fileSize(_ url: URL) -> UInt64 {
            guard let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true else { return 0 }
            return UInt64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return 0 }
        guard isDirectory.boolValue else { return fileSize(url) }
        guard let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: Array(keys), options: [], errorHandler: { _, _ in true }
        ) else { return 0 }
        var total: UInt64 = 0
        for case let file as URL in enumerator { total &+= fileSize(file) }
        return total
    }
}

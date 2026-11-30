import Foundation
import Testing
@testable import AtticShelfCore

@Suite struct CleanupScannerTests {
    let root: URL
    let home: URL
    let temp: URL
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "cleanup-tests-\(UUID().uuidString)")
        home = root.appending(path: "home")
        temp = root.appending(path: "tmp")
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
    }

    func file(_ path: String, in base: URL? = nil, bytes: Int, modified: Date? = nil) throws {
        let url = (base ?? home).appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: bytes).write(to: url)
        if let modified {
            try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
        }
    }

    func scan() -> [CleanupItem] {
        CleanupScanner(home: home, temporaryDirectory: temp, now: { now }).scan()
    }

    @Test func eachAppCacheIsOneItem() throws {
        try file("Library/Caches/com.spotify.client/a.bin", bytes: 40_000)
        try file("Library/Caches/com.spotify.client/sub/b.bin", bytes: 40_000)
        try file("Library/Caches/Homebrew/c.bin", bytes: 10_000)
        let caches = scan().filter { $0.category == .caches }
        #expect(caches.map(\.name).sorted() == ["Homebrew", "com.spotify.client"])
        let spotify = try #require(caches.first { $0.name == "com.spotify.client" })
        #expect(spotify.size >= 80_000)
    }

    @Test func logsAreFound() throws {
        try file("Library/Logs/DiagnosticReports/x.ips", bytes: 5_000)
        #expect(scan().contains { $0.category == .logs && $0.name == "DiagnosticReports" })
    }

    @Test func onlyOldTemporaryFiles() throws {
        try file("old.tmp", in: temp, bytes: 5_000, modified: now.addingTimeInterval(-4 * 86_400))
        try file("new.tmp", in: temp, bytes: 5_000, modified: now.addingTimeInterval(-3_600))
        let names = scan().filter { $0.category == .temporary }.map(\.name)
        #expect(names == ["old.tmp"])
    }

    @Test func developerCachesWhenPresent() throws {
        try file("Library/Developer/Xcode/DerivedData/App-abc/x.o", bytes: 20_000)
        try file(".npm/_cacache/index", bytes: 20_000)
        let names = Set(scan().filter { $0.category == .developer }.map(\.name))
        #expect(names == ["Xcode DerivedData", "npm cache"])
    }

    @Test func emptyFoldersAndSymlinksAreSkipped() throws {
        try FileManager.default.createDirectory(at: home.appending(path: "Library/Caches/Empty"), withIntermediateDirectories: true)
        try file("Documents/important.txt", bytes: 50_000)
        try FileManager.default.createSymbolicLink(at: home.appending(path: "Library/Caches/Link"), withDestinationURL: home.appending(path: "Documents"))
        let names = scan().map(\.name)
        #expect(!names.contains("Empty"))
        #expect(!names.contains("Link"))
    }

    @Test func sortedBySizeWithinCategory() throws {
        try file("Library/Caches/Small/a", bytes: 5_000)
        try file("Library/Caches/Big/a", bytes: 90_000)
        #expect(scan().filter { $0.category == .caches }.map(\.name) == ["Big", "Small"])
    }
}

@MainActor @Suite struct CleanupStoreTests {
    final class TrashLog: @unchecked Sendable { var urls: [URL] = []; var fail: Set<String> = [] }

    func item(_ name: String, size: UInt64) -> CleanupItem {
        CleanupItem(url: URL(fileURLWithPath: "/tmp/\(name)"), name: name, category: .caches, size: size)
    }

    @Test func everythingSelectedAfterScan() async {
        let items = [item("a", size: 10), item("b", size: 20)]
        let store = CleanupStore(scan: { items }, trash: { _ in })
        await store.scan()
        #expect(store.selectedSize == 30)
        store.toggle(items[0])
        #expect(store.selectedSize == 20)
    }

    @Test func trashMovesOnlySelectedAndRemovesThem() async {
        let log = TrashLog()
        let items = [item("a", size: 10), item("b", size: 20)]
        let store = CleanupStore(scan: { items }, trash: { log.urls.append($0) })
        await store.scan()
        store.toggle(items[1])
        await store.moveSelectedToTrash()
        #expect(log.urls == [items[0].url])
        #expect(store.items.map(\.name) == ["b"])
        #expect(store.lastResult == CleanupResult(movedCount: 1, movedSize: 10, failedCount: 0))
    }

    @Test func failuresAreCountedAndKept() async {
        let log = TrashLog()
        log.fail = ["/tmp/a"]
        let items = [item("a", size: 10), item("b", size: 20)]
        let store = CleanupStore(scan: { items }, trash: { url in
            if log.fail.contains(url.path) { throw CocoaError(.fileWriteNoPermission) }
            log.urls.append(url)
        })
        await store.scan()
        await store.moveSelectedToTrash()
        #expect(store.lastResult == CleanupResult(movedCount: 1, movedSize: 20, failedCount: 1))
        #expect(store.items.map(\.name) == ["a"])
    }
}

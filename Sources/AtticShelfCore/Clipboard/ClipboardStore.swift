import AppKit
import Observation

/// Watches the general pasteboard, keeps the history on disk and copies items back.
@MainActor @Observable
public final class ClipboardStore {
    public nonisolated static let maxImageBytesOnDisk = 5 * 1024 * 1024
    static let pollInterval: TimeInterval = 0.5

    public private(set) var history: ClipboardHistory

    @ObservationIgnored private let folder: URL
    @ObservationIgnored private let pasteboard: NSPasteboard
    @ObservationIgnored private var lastChangeCount: Int
    @ObservationIgnored private var timer: Timer?
    /// Images larger than `maxImageBytesOnDisk`, kept only for this session.
    @ObservationIgnored private var memoryImages: [UUID: Data] = [:]
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    public init(folder: URL = ClipboardStore.defaultFolder, pasteboard: NSPasteboard = .general) {
        self.folder = folder
        self.pasteboard = pasteboard
        self.lastChangeCount = pasteboard.changeCount
        let items = Self.load(from: folder)
        self.history = ClipboardHistory(items: items)
        Self.removeOrphanImages(in: folder, keeping: items)
    }

    public static var defaultFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appending(path: "Attic Shelf", directoryHint: .isDirectory)
    }

    private var historyFile: URL { folder.appending(path: "clipboard.json") }
    private var imagesFolder: URL { folder.appending(path: "images", directoryHint: .isDirectory) }

    public func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    // MARK: Actions

    public func copy(_ item: ClipboardItem) {
        pasteboard.clearContents()
        switch item.kind {
        case .text:
            pasteboard.setString(item.text ?? "", forType: .string)
        case .image:
            if let data = imageData(for: item) { pasteboard.setData(data, forType: .png) }
        }
    }

    /// Copies the item and sends ⌘V to the frontmost app. Without Accessibility it only copies.
    public func copyAndPaste(_ item: ClipboardItem) {
        copy(item)
        guard Accessibility.isTrusted else {
            Accessibility.requestOnce()
            return
        }
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            let source = CGEventSource(stateID: .combinedSessionState)
            for keyDown in [true, false] {
                let event = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: keyDown)
                event?.flags = .maskCommand
                event?.post(tap: .cghidEventTap)
            }
        }
    }

    public func togglePin(_ id: UUID) { history.togglePin(id); save() }

    public func remove(_ id: UUID) {
        if let item = history.items.first(where: { $0.id == id }) { deleteImage(of: item) }
        history.remove(id)
        save()
    }

    public func clearUnpinned() {
        history.items.filter { !$0.pinned }.forEach(deleteImage)
        history.clearUnpinned()
        save()
    }

    public func image(for item: ClipboardItem) -> NSImage? {
        imageData(for: item).flatMap(NSImage.init(data:))
    }

    // MARK: Watching

    private func poll() {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count

        let types = pasteboard.types?.map(\.rawValue) ?? []
        guard !ClipboardHistory.shouldIgnore(types: types) else { return }

        if let text = pasteboard.string(forType: .string) {
            if ClipboardHistory.accepts(text: text) { add(.text(text)) }
        } else if let raw = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff) {
            // Conversion, hashing and the file write happen off the main thread.
            let imagesFolder = self.imagesFolder
            Task.detached(priority: .utility) {
                guard let png = Self.pngData(from: raw) else { return }
                let id = UUID()
                var file: String?
                if png.count <= Self.maxImageBytesOnDisk {
                    let name = "\(id.uuidString).png"
                    try? FileManager.default.createDirectory(at: imagesFolder, withIntermediateDirectories: true)
                    let url = imagesFolder.appending(path: name)
                    if (try? png.write(to: url)) != nil {
                        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
                        file = name
                    }
                }
                let item = ClipboardItem(id: id, kind: .image, text: nil, imageFile: file, contentHash: ClipboardItem.hash(png))
                await MainActor.run { [weak self] in
                    if file == nil { self?.memoryImages[id] = png }
                    self?.add(item)
                }
            }
        }
    }

    func add(_ item: ClipboardItem) {
        let previous = history.items
        history.add(item)
        let kept = Set(history.items.map(\.id))
        // Remove images of evicted items, and the copy we just wrote for a duplicate.
        for old in previous where !kept.contains(old.id) { deleteImage(of: old) }
        if !kept.contains(item.id) { deleteImage(of: item) }
        save()
    }

    private func imageData(for item: ClipboardItem) -> Data? {
        if let data = memoryImages[item.id] { return data }
        guard let file = item.imageFile else { return nil }
        return try? Data(contentsOf: imagesFolder.appending(path: file))
    }

    private func deleteImage(of item: ClipboardItem) {
        memoryImages[item.id] = nil
        if let file = item.imageFile {
            try? FileManager.default.removeItem(at: imagesFolder.appending(path: file))
        }
    }

    nonisolated static func pngData(from data: Data) -> Data? {
        let pngSignature = Data([0x89, 0x50, 0x4E, 0x47])
        if data.starts(with: pngSignature) { return data }
        guard let rep = NSBitmapImageRep(data: data) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    // MARK: Persistence

    /// Saves shortly after the last change, encoding and writing off the main thread.
    private func save() {
        saveTask?.cancel()
        // Items whose image lives only in memory are not written to disk.
        let persistable = history.items.filter { $0.kind == .text || $0.imageFile != nil }
        let folder = self.folder
        let file = historyFile
        saveTask = Task.detached(priority: .utility) {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try JSONEncoder().encode(persistable).write(to: file, options: .atomic)
                try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
            } catch {
                NSLog("Attic Shelf: could not save clipboard history: \(error)")
            }
        }
    }

    /// Loads the history. An unreadable file is kept aside instead of being overwritten.
    private static func load(from folder: URL) -> [ClipboardItem] {
        let file = folder.appending(path: "clipboard.json")
        guard let data = try? Data(contentsOf: file) else { return [] }
        if let items = try? JSONDecoder().decode([ClipboardItem].self, from: data) { return items }
        let stamp = Int(Date().timeIntervalSince1970)
        try? FileManager.default.moveItem(at: file, to: folder.appending(path: "clipboard.corrupt-\(stamp).json"))
        NSLog("Attic Shelf: clipboard history was unreadable; kept a copy as clipboard.corrupt-\(stamp).json")
        return []
    }

    /// Deletes image files that no history item points to (left by a crash).
    private static func removeOrphanImages(in folder: URL, keeping items: [ClipboardItem]) {
        let images = folder.appending(path: "images", directoryHint: .isDirectory)
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: images.path) else { return }
        let referenced = Set(items.compactMap(\.imageFile))
        for name in files where !referenced.contains(name) {
            try? FileManager.default.removeItem(at: images.appending(path: name))
        }
    }
}

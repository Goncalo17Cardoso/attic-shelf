import AppKit
import Observation

/// Watches the general pasteboard, keeps the history on disk and copies items back.
@MainActor @Observable
public final class ClipboardStore {
    public static let maxImageBytesOnDisk = 5 * 1024 * 1024
    static let pollInterval: TimeInterval = 0.5

    public private(set) var history: ClipboardHistory

    @ObservationIgnored private let folder: URL
    @ObservationIgnored private let pasteboard: NSPasteboard
    @ObservationIgnored private var lastChangeCount: Int
    @ObservationIgnored private var timer: Timer?
    /// Images larger than `maxImageBytesOnDisk`, kept only for this session.
    @ObservationIgnored private var memoryImages: [UUID: Data] = [:]

    public init(folder: URL = ClipboardStore.defaultFolder, pasteboard: NSPasteboard = .general) {
        self.folder = folder
        self.pasteboard = pasteboard
        self.lastChangeCount = pasteboard.changeCount
        self.history = ClipboardHistory(items: Self.load(from: folder))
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
            Accessibility.request()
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

        if let text = pasteboard.string(forType: .string), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            add(.text(text))
        } else if let png = Self.pngData(from: pasteboard) {
            let id = UUID()
            var file: String?
            if png.count <= Self.maxImageBytesOnDisk {
                file = "\(id.uuidString).png"
                try? FileManager.default.createDirectory(at: imagesFolder, withIntermediateDirectories: true)
                try? png.write(to: imagesFolder.appending(path: file!))
            } else {
                memoryImages[id] = png
            }
            add(ClipboardItem(id: id, kind: .image, text: nil, imageFile: file, contentHash: ClipboardItem.hash(png)))
        }
    }

    private func add(_ item: ClipboardItem) {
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

    static func pngData(from pasteboard: NSPasteboard) -> Data? {
        if let png = pasteboard.data(forType: .png) { return png }
        guard let tiff = pasteboard.data(forType: .tiff), let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    // MARK: Persistence

    private func save() {
        // Items whose image lives only in memory are not written to disk.
        let persistable = history.items.filter { $0.kind == .text || $0.imageFile != nil }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(persistable).write(to: historyFile, options: .atomic)
        } catch {
            NSLog("Attic Shelf: could not save clipboard history: \(error)")
        }
    }

    private static func load(from folder: URL) -> [ClipboardItem] {
        let file = folder.appending(path: "clipboard.json")
        guard let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([ClipboardItem].self, from: data)) ?? []
    }
}

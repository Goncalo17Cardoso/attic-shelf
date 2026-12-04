import AppKit
import AtticShelfCore
import SwiftUI

/// Renders the real views with sample data into PNGs for the README:
/// `AtticShelf --render-previews <folder>`. Not used in normal runs.
@MainActor
enum PreviewRenderer {
    static var outputFolder: URL? {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--render-previews"), args.indices.contains(index + 1) else { return nil }
        return URL(fileURLWithPath: args[index + 1], isDirectory: true)
    }

    private struct SampleFetcher: UsageFetching {
        func fetch(token: String) async throws -> ClaudeUsage {
            ClaudeUsage(
                fiveHour: UsageWindow(utilization: 42, resetsAt: Date().addingTimeInterval(2 * 3600 + 14 * 60 + 30)),
                sevenDay: UsageWindow(utilization: 17, resetsAt: Date().addingTimeInterval(5 * 86400 + 3 * 3600))
            )
        }
    }

    static func run(into folder: URL) async {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSApp.appearance = NSAppearance(named: .darkAqua)
        Theme.isRenderingPreview = true

        let claude = ClaudeUsageStore(
            credentials: { ClaudeCredentials(accessToken: "preview", expiresAt: nil) },
            fetcher: SampleFetcher()
        )
        await claude.refresh(force: true)

        let system = SystemStatsStore()
        system.setActive(true)
        let battery = BatteryMonitor()
        battery.start()

        let board = NSPasteboard(name: NSPasteboard.Name("pt.atticshelf.preview"))
        let clipboardFolder = FileManager.default.temporaryDirectory.appending(path: "attic-shelf-preview-\(UUID().uuidString)")
        let clipboard = ClipboardStore(folder: clipboardFolder, pasteboard: board)
        clipboard.start()
        for text in ["git commit -m \"feat: menu bar\"", "https://github.com/Goncalo17Cardoso/attic-shelf", "Meeting at 3 pm — room 2", "swift test --parallel", "Hi! Everything is ready."] {
            board.clearContents()
            board.setString(text, forType: .string)
            try? await Task.sleep(for: .milliseconds(700))
        }
        try? await Task.sleep(for: .seconds(2.5))

        let cleanupSamples: [CleanupItem] = [
            .init(url: URL(fileURLWithPath: "/p/1"), name: "JetBrains", category: .caches, size: 9_400_000_000),
            .init(url: URL(fileURLWithPath: "/p/2"), name: "com.spotify.client", category: .caches, size: 2_000_000_000),
            .init(url: URL(fileURLWithPath: "/p/3"), name: "Google", category: .caches, size: 1_400_000_000),
            .init(url: URL(fileURLWithPath: "/p/4"), name: "DiagnosticReports", category: .logs, size: 48_000_000),
            .init(url: URL(fileURLWithPath: "/p/5"), name: "npm cache", category: .developer, size: 9_000_000_000),
            .init(url: URL(fileURLWithPath: "/p/6"), name: "Xcode DerivedData", category: .developer, size: 242_000_000),
        ]
        let cleanup = CleanupStore(scan: { cleanupSamples }, trash: { _ in })
        await cleanup.scan()
        let navigation = PanelNavigation()
        let cleaning = CleaningController()

        let home = VStack(spacing: Theme.spacing) {
            ClaudeCard(store: claude)
            SystemCard(store: system)
            if let state = battery.state { BatteryCard(state: state) }
            ClipboardCard(store: clipboard)
            WindowsCard(previewTrusted: true)
            CleaningCard(controller: cleaning)
            CleanupCard(store: cleanup)
        }
        .padding(Theme.spacing)
        .frame(width: Theme.panelWidth)
        .environment(navigation)

        render(home.padding(14), background: true, to: folder.appending(path: "panel.png"))
        render(VStack { ClaudeCard(store: claude) }.padding(Theme.spacing).frame(width: Theme.panelWidth), background: true, to: folder.appending(path: "claude.png"))
        render(ClipboardPicker(store: clipboard, close: {}).padding(24), background: true, to: folder.appending(path: "clipboard.png"))

        let samples: [(app: String, title: String)] = [
            ("/System/Applications/Utilities/Terminal.app", "attic-shelf — zsh"),
            ("/System/Applications/Notes.app", "Weekend ideas"),
            ("/Applications/Safari.app", "Attic Shelf · GitHub"),
            ("/System/Applications/Music.app", "Music"),
            ("/System/Library/CoreServices/Finder.app", "Downloads"),
        ]
        var icons: [String: NSImage] = [:]
        let entries = samples.enumerated().map { index, sample in
            icons["\(index)"] = NSWorkspace.shared.icon(forFile: sample.app)
            let name = FileManager.default.displayName(atPath: sample.app).replacingOccurrences(of: ".app", with: "")
            return SwitcherEntry(id: "\(index)", pid: 0, appName: name, title: sample.title)
        }
        let switcher = SwitcherController()
        switcher.preview(entries, icons: icons, selected: 1)
        render(SwitcherView(controller: switcher).padding(24), background: true, to: folder.appending(path: "switcher.png"))

        cleanup.toggle(cleanupSamples[1])
        render(CleanupListView(store: cleanup).padding(Theme.spacing).frame(width: Theme.panelWidth).padding(14).environment(navigation), background: true, to: folder.appending(path: "cleanup.png"))

        let notchModel = NotchModel()
        notchModel.isHovering = true
        notchModel.shelf.add([
            URL(fileURLWithPath: "/System/Applications/Notes.app"),
            URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"),
            URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"),
        ])
        notchModel.hasMediaRow = true
        let media = NowPlayingStore()
        var song = NowPlaying(title: "Midnight Drive", artist: "Neon Coast", album: "", isPlaying: true,
                              duration: 214, elapsed: 83, artworkURL: nil, app: .spotify)
        song.readAt = Date()
        media.showPreview(song)
        let notchSize = notchModel.expandedSize
        render(
            NotchView(model: notchModel, claude: claude, media: media, onExpandedChange: { _ in })
                .frame(width: notchSize.width, height: notchSize.height)
                .padding(.horizontal, 60).padding(.bottom, 40)
                .environment(\.colorScheme, .dark),
            background: true,
            to: folder.appending(path: "notch.png")
        )

        let noticeModel = NotchModel()
        noticeModel.activity = NotchActivity(symbol: "bolt.fill", title: "Charging", detail: "80%")
        render(
            NotchView(model: noticeModel, claude: claude, media: NowPlayingStore(), onExpandedChange: { _ in })
                .frame(width: noticeModel.collapsedSize.width, height: noticeModel.collapsedSize.height)
                .padding(30)
                .environment(\.colorScheme, .dark),
            background: true,
            to: folder.appending(path: "notch-notice.png")
        )

        try? FileManager.default.removeItem(at: clipboardFolder)
    }

    /// Draws the view through an off-screen window so AppKit-backed controls
    /// (text fields, scroll views) render too.
    private static func render<V: View>(_ view: V, background: Bool, to url: URL) {
        let content = view
            .background { if background { Backdrop() } }
            .environment(\.colorScheme, .dark)
            .tint(.primary)
        let hosting = NSHostingView(rootView: content)
        hosting.appearance = NSAppearance(named: .darkAqua)
        let size = hosting.fittingSize
        hosting.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: NSRect(x: -10_000, y: -10_000, width: size.width, height: size.height), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        hosting.display()

        let scale: CGFloat = 2
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return }
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        window.contentView = nil
    }
}

/// A soft monochrome backdrop so the glass has something to sit on.
private struct Backdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.16), Color(white: 0.04)], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(white: 0.42).opacity(0.55), .clear], center: .topLeading, startRadius: 0, endRadius: 420)
            RadialGradient(colors: [Color(white: 0.32).opacity(0.5), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 380)
        }
    }
}

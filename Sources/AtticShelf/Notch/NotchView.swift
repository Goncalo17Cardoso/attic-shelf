import AppKit
import AtticShelfCore
import SwiftUI
import UniformTypeIdentifiers

/// Black like the notch itself, so the closed island is invisible.
struct NotchView: View {
    @Bindable var model: NotchModel
    let claude: ClaudeUsageStore
    let media: NowPlayingStore
    let onExpandedChange: (Bool) -> Void
    var onLayoutChange: () -> Void = {}

    private var size: CGSize { model.isExpanded ? model.expandedSize : model.collapsedSize }
    private var playing: NowPlaying? { media.current.flatMap { $0.isPlaying ? $0 : nil } }
    private var radius: CGFloat { model.isExpanded ? 24 : 10 }

    var body: some View {
        ZStack(alignment: .top) {
            UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .continuous)
                .fill(.black)
                .frame(width: size.width, height: size.height)
                .shadow(color: .black.opacity(model.isExpanded ? 0.35 : 0), radius: 12, y: 6)

            if !model.isExpanded, let activity = model.activity {
                CollapsedActivity(activity: activity, notchWidth: model.notchSize.width)
                    .frame(width: size.width, height: size.height)
                    .transition(.opacity)
                    .id(activity.title)
            } else if !model.isExpanded, let playing {
                CollapsedMedia(item: playing, notchWidth: model.notchSize.width)
                    .frame(width: size.width, height: size.height)
                    .transition(.opacity)
            }

            if model.isExpanded {
                NotchExpandedContent(model: model, claude: claude, media: media)
                    .padding(.top, model.notchSize.height + 8)
                    .padding(.horizontal, 22)
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(Motion.spring) { model.isHovering = hovering }
        }
        .onDrop(of: [.fileURL], isTargeted: Binding(
            get: { model.isDropTargeted },
            set: { targeted in withAnimation(Motion.spring) { model.isDropTargeted = targeted } }
        )) { providers in
            Self.loadURLs(from: providers) { urls in
                withAnimation(Motion.spring) { model.shelf.add(urls) }
            }
            return true
        }
        .onChange(of: model.isExpanded, initial: true) { _, expanded in onExpandedChange(expanded) }
        .onChange(of: media.current != nil, initial: true) { _, hasMedia in
            withAnimation(Motion.spring) { model.hasMediaRow = hasMedia }
        }
        .onChange(of: playing != nil, initial: true) { _, isPlaying in
            withAnimation(Motion.spring) { model.showsMedia = isPlaying }
        }
        .onChange(of: model.showsMedia) { onLayoutChange() }
        .onChange(of: model.hasMediaRow) { onLayoutChange() }
        .onChange(of: model.activity) { onLayoutChange() }
        .animation(Motion.spring, value: model.activity)
        .foregroundStyle(.white)
        .tint(.white)
    }

    static func loadURLs(from providers: [NSItemProvider], completion: @escaping @MainActor ([URL]) -> Void) {
        let group = DispatchGroup()
        let collected = URLCollector()
        for provider in providers {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url, url.isFileURL { collected.append(url) }
                group.leave()
            }
        }
        group.notify(queue: .main) {
            let urls = collected.urls
            MainActor.assumeIsolated { completion(urls) }
        }
    }
}

private final class URLCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [URL] = []
    func append(_ url: URL) { lock.withLock { storage.append(url) } }
    var urls: [URL] { lock.withLock { storage } }
}

private struct NotchExpandedContent: View {
    @Bindable var model: NotchModel
    let claude: ClaudeUsageStore
    let media: NowPlayingStore

    var body: some View {
        VStack(spacing: 14) {
            if let item = media.current {
                MediaRow(item: item, store: media)
                    .transition(.opacity)
            }
            tools
        }
    }

    private var tools: some View {
        HStack(alignment: .top, spacing: 18) {
            ClaudeColumn(store: claude)
                .frame(width: 128)
            ShelfZone(model: model)
            VStack(spacing: 10) {
                NotchIconButton(symbol: "internaldrive", label: "Disk root") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/"))
                }
            }
            .frame(width: 64)
        }
    }
}

private struct ClaudeColumn: View {
    let store: ClaudeUsageStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Claude").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.55))
            if let usage = store.lastUsage {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(alignment: .leading, spacing: 8) {
                        row("Session", usage.fiveHour, now: context.date)
                        row("Week", usage.sevenDay, now: context.date)
                    }
                }
            } else {
                Text("No data").font(.caption).foregroundStyle(.white.opacity(0.55))
            }
        }
    }

    private func row(_ label: String, _ window: UsageWindow?, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label).font(.caption)
                Spacer()
                Text(window.map { Formatters.percent($0.utilization) } ?? "—")
                    .font(.caption.weight(.semibold)).monospacedDigit()
                    .numericValue(window?.utilization ?? 0)
            }
            Meter(fraction: (window?.utilization ?? 0) / 100)
            if let reset = ResetText.make(resetsAt: window?.resetsAt, now: now) {
                Text(reset).font(.caption2).foregroundStyle(.white.opacity(0.5)).lineLimit(1)
            }
        }
    }
}

private struct ShelfZone: View {
    @Bindable var model: NotchModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Shelf").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.55))
                Spacer()
                if !model.shelf.items.isEmpty {
                    Button("Clear") { withAnimation(Motion.spring) { model.shelf.clear() } }
                        .buttonStyle(.plain).font(.caption).foregroundStyle(.white.opacity(0.55))
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(model.isDropTargeted ? 0.6 : 0.18), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(model.isDropTargeted ? 0.08 : 0.03)))
                if model.shelf.items.isEmpty {
                    VStack(spacing: 4) {
                        Image(systemName: "tray.and.arrow.down").font(.title3)
                        Text("Drop files here").font(.caption)
                    }
                    .foregroundStyle(.white.opacity(0.5))
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(model.shelf.items, id: \.self) { url in
                                ShelfFile(url: url) { withAnimation(Motion.spring) { model.shelf.remove(url) } }
                                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                            }
                        }
                        .padding(.horizontal, 10)
                    }
                }
            }
            .frame(height: 108)
        }
    }
}

private struct ShelfFile: View {
    let url: URL
    let onRemove: () -> Void
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 4) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: 44, height: 44)
            Text(url.lastPathComponent)
                .font(.caption2)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 64)
        }
        .overlay(alignment: .topTrailing) {
            if hovering {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill").font(.callout)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.black, .white)
                }
                .buttonStyle(.plain)
                .offset(x: 4, y: -4)
            }
        }
        .onHover { hovering = $0 }
        .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
        .help(url.path)
    }
}

private struct NotchIconButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 18))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(.white.opacity(0.1)))
                Text(label).font(.caption2).foregroundStyle(.white.opacity(0.65))
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: Media

private struct Artwork: View {
    let item: NowPlaying
    let size: CGFloat

    var body: some View {
        Group {
            if let data = item.artworkData, let image = NSImage(data: data) {
                Image(nsImage: image).resizable()
            } else if let url = item.artworkURL {
                AsyncImage(url: url) { image in image.resizable() } placeholder: { placeholder }
            } else {
                placeholder
            }
        }
        .aspectRatio(contentMode: .fill)
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.22, style: .continuous))
    }

    private var placeholder: some View {
        ZStack {
            Color.white.opacity(0.1)
            Image(systemName: "music.note").font(.system(size: size * 0.4)).foregroundStyle(.white.opacity(0.6))
        }
    }
}

/// The closed island while music plays: artwork on the left, moving bars on the right.
private struct CollapsedMedia: View {
    let item: NowPlaying
    let notchWidth: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            Artwork(item: item, size: 20)
                .frame(width: NotchModel.earWidth)
            Spacer().frame(width: notchWidth)
            Equalizer(isPlaying: item.isPlaying)
                .frame(width: NotchModel.earWidth)
        }
    }
}

private struct Equalizer: View {
    let isPlaying: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.12, paused: !isPlaying || reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { index in
                    let phase = sin(t * (5 + Double(index) * 1.7) + Double(index))
                    Capsule()
                        .fill(.white)
                        .frame(width: 2.5, height: isPlaying && !reduceMotion ? 5 + 7 * (phase + 1) / 2 : 4)
                }
            }
            .animation(.easeInOut(duration: 0.12), value: t)
        }
        .frame(height: 14)
    }
}

private struct MediaRow: View {
    let item: NowPlaying
    let store: NowPlayingStore

    var body: some View {
        HStack(spacing: 12) {
            Artwork(item: item, size: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.callout.weight(.semibold)).lineLimit(1)
                Text(item.artist).font(.caption).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Meter(fraction: item.progress(at: context.date))
                }
            }
            HStack(spacing: 14) {
                control("backward.fill") { store.send(.previous) }
                control(item.isPlaying ? "pause.fill" : "play.fill", size: 20) { store.send(.playPause) }
                control("forward.fill") { store.send(.next) }
            }
        }
    }

    private func control(_ symbol: String, size: CGFloat = 14, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 28, height: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

// MARK: Notices

/// The closed island while a notice shows: icon and title on the left, detail on the right.
private struct CollapsedActivity: View {
    let activity: NotchActivity
    let notchWidth: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: activity.symbol).font(.system(size: 12, weight: .semibold))
                Text(activity.title).font(.caption.weight(.semibold)).lineLimit(1)
            }
            .frame(width: NotchModel.activityEarWidth - 10, alignment: .leading)
            .padding(.leading, 10)
            Spacer().frame(width: notchWidth)
            Text(activity.detail ?? "")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
                .frame(width: NotchModel.activityEarWidth - 10, alignment: .trailing)
                .padding(.trailing, 10)
        }
    }
}

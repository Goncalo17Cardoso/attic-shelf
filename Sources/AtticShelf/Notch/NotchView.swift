import AppKit
import AtticShelfCore
import SwiftUI
import UniformTypeIdentifiers

/// Black like the notch itself, so the closed island is invisible.
struct NotchView: View {
    @Bindable var model: NotchModel
    let claude: ClaudeUsageStore
    let onExpandedChange: (Bool) -> Void

    private var size: CGSize { model.isExpanded ? NotchModel.expandedSize : model.notchSize }
    private var radius: CGFloat { model.isExpanded ? 24 : 10 }

    var body: some View {
        ZStack(alignment: .top) {
            UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .continuous)
                .fill(.black)
                .frame(width: size.width, height: size.height)
                .shadow(color: .black.opacity(model.isExpanded ? 0.35 : 0), radius: 12, y: 6)

            if model.isExpanded {
                NotchExpandedContent(model: model, claude: claude)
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

    var body: some View {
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

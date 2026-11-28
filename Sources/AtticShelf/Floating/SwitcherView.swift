import AppKit
import AtticShelfCore
import SwiftUI

/// Drives the ⌥Tab switcher window.
@MainActor @Observable
final class SwitcherController {
    private(set) var model = SwitcherModel(entries: [])
    @ObservationIgnored private var windows: [String: AXUIElement] = [:]
    @ObservationIgnored private var panel: FloatingPanel?
    @ObservationIgnored let tap = SwitcherTap()

    func install() {
        tap.onShow = { [weak self] reversed in self?.show(reversed: reversed) }
        tap.onNext = { [weak self] in withAnimation(Motion.quick) { self?.model.next() } }
        tap.onPrevious = { [weak self] in withAnimation(Motion.quick) { self?.model.previous() } }
        tap.onCommit = { [weak self] in self?.commit() }
        tap.onCancel = { [weak self] in self?.hide() }
        tap.install()
    }

    /// Fills the switcher with fixed entries (used when rendering README images).
    @ObservationIgnored private(set) var previewIcons: [String: NSImage] = [:]

    func preview(_ entries: [SwitcherEntry], icons: [String: NSImage], selected: Int) {
        previewIcons = icons
        model = SwitcherModel(entries: entries)
        while model.selected != selected { model.next() }
    }

    private func show(reversed: Bool) {
        let list = WindowList.current()
        windows = Dictionary(list.map { ($0.entry.id, $0.window) }, uniquingKeysWith: { first, _ in first })
        model = SwitcherModel(entries: list.map(\.entry), reversed: reversed)
        guard !model.entries.isEmpty else { tap.end(); return }

        let panel = FloatingPanel(closesOnResignKey: false) { SwitcherView(controller: self) }
        self.panel = panel
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let center = screen.map { NSPoint(x: $0.frame.midX, y: $0.frame.midY) } ?? mouse
        panel.show(near: center, makeKey: false)
    }

    private func commit() {
        if let entry = model.selectedEntry, let window = windows[entry.id] {
            WindowList.focus(window, pid: entry.pid)
        }
        hide()
    }

    private func hide() {
        panel?.close()
        panel = nil
        windows = [:]
    }
}

struct SwitcherView: View {
    let controller: SwitcherController
    @Namespace private var selection

    var body: some View {
        VStack(spacing: 2) {
            ForEach(Array(controller.model.entries.prefix(12).enumerated()), id: \.element.id) { index, entry in
                HStack(spacing: 10) {
                    if let icon = controller.previewIcons[entry.id] ?? NSRunningApplication(processIdentifier: entry.pid)?.icon {
                        Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(entry.title).lineLimit(1)
                        if entry.title != entry.appName {
                            Text(entry.appName).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background {
                    if index == controller.model.selected {
                        if Motion.reduceMotion {
                            RoundedRectangle(cornerRadius: 8).fill(Theme.selection)
                        } else {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Theme.selection)
                                .matchedGeometryEffect(id: "selection", in: selection)
                        }
                    }
                }
            }
        }
        .padding(8)
        .frame(width: 380)
        .glassSurface(cornerRadius: 20)
    }
}

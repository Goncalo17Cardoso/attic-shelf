import AppKit
import SwiftUI

/// A borderless panel that floats above other apps without activating Attic Shelf,
/// so the app underneath keeps focus (needed to paste into it).
final class FloatingPanel: NSPanel {
    var onClose: (() -> Void)?
    private var isClosing = false
    private let closesOnResignKey: Bool

    init<Content: View>(closesOnResignKey: Bool = true, @ViewBuilder content: () -> Content) {
        self.closesOnResignKey = closesOnResignKey
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 420),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let hosting = NSHostingView(rootView: content().appearEffect())
        hosting.sizingOptions = [.preferredContentSize]
        contentView = hosting
    }

    override var canBecomeKey: Bool { true }

    override func resignKey() {
        super.resignKey()
        if closesOnResignKey { close() }
    }

    override func close() {
        guard !isClosing else { return }
        isClosing = true
        super.close()
        onClose?()
        onClose = nil
    }

    /// Shows the panel centred on the given point, kept inside that screen.
    func show(near point: NSPoint, makeKey: Bool = true) {
        layoutIfNeeded()
        let screen = NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main
        var frame = self.frame
        frame.origin = NSPoint(x: point.x - frame.width / 2, y: point.y - frame.height / 2)
        if let visible = screen?.visibleFrame {
            frame.origin.x = min(max(frame.minX, visible.minX), visible.maxX - frame.width)
            frame.origin.y = min(max(frame.minY, visible.minY), visible.maxY - frame.height)
        }
        setFrame(frame, display: true)
        if makeKey { makeKeyAndOrderFront(nil) } else { orderFrontRegardless() }
    }
}

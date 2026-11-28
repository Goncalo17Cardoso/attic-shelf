import AppKit
import SwiftUI

/// Finds the window that hosts the menu bar panel.
struct WindowReader: NSViewRepresentable {
    let onWindow: (NSWindow?) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in onWindow(view?.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { [weak nsView] in onWindow(nsView?.window) }
    }
}

@MainActor
enum PanelWindow {
    /// Closes the panel the same way a click on the menu bar icon does,
    /// so SwiftUI's own open/closed state stays in sync.
    static func close(_ window: NSWindow?) {
        if let button = statusButton() {
            button.performClick(nil)
        } else {
            window?.orderOut(nil)
        }
    }

    private static func statusButton() -> NSButton? {
        for window in NSApp.windows where String(describing: type(of: window)).contains("NSStatusBarWindow") {
            if let button = findButton(in: window.contentView) { return button }
        }
        return nil
    }

    private static func findButton(in view: NSView?) -> NSButton? {
        guard let view else { return nil }
        if let button = view as? NSButton { return button }
        for subview in view.subviews {
            if let button = findButton(in: subview) { return button }
        }
        return nil
    }
}

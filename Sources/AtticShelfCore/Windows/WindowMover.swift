import AppKit
import ApplicationServices

/// Moves the focused window of another app using the Accessibility API.
@MainActor
public enum WindowMover {
    /// The last app that was active before Attic Shelf, so panel buttons act on it.
    public private(set) static var lastExternalApp: NSRunningApplication?
    private static var observer: NSObjectProtocol?

    public static func trackActiveApp() {
        guard observer == nil else { return }
        remember(NSWorkspace.shared.frontmostApplication)
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { remember(app) }
        }
    }

    private static func remember(_ app: NSRunningApplication?) {
        guard let app, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        lastExternalApp = app
    }

    @discardableResult
    public static func apply(_ position: WindowPosition) -> Bool {
        guard Accessibility.isTrusted else {
            Accessibility.requestOnce()
            return false
        }
        guard let window = targetWindow(), let current = frame(of: window) else { return false }

        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let screens = NSScreen.screens.map {
            WindowLayout.axVisibleFrame(screenVisibleFrame: $0.visibleFrame, primaryScreenHeight: primaryHeight)
        }
        let index = WindowLayout.screenIndex(containing: current, screens: screens) ?? 0
        guard screens.indices.contains(index) else { return false }

        let target = WindowLayout.frame(for: position, visibleFrame: screens[index], current: current)
        // Position, size, then position again: some apps clamp the size against the old position.
        setPosition(target.origin, of: window)
        setSize(target.size, of: window)
        setPosition(target.origin, of: window)
        return true
    }

    private static func targetWindow() -> AXUIElement? {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var app = NSWorkspace.shared.frontmostApplication
        if app?.processIdentifier == ownPID { app = lastExternalApp }
        guard let pid = app?.processIdentifier else { return nil }
        let element = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(element, 0.5)
        var value: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &value) == .success,
           let value, CFGetTypeID(value) == AXUIElementGetTypeID() {
            return (value as! AXUIElement)
        }
        var windows: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &windows) == .success,
           let list = windows as? [AXUIElement] {
            return list.first
        }
        return nil
    }

    public static func frame(of window: AXUIElement) -> CGRect? {
        var positionValue: CFTypeRef?
        var sizeValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &positionValue) == .success,
              AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeValue) == .success,
              let positionValue, let sizeValue
        else { return nil }
        var point = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        return CGRect(origin: point, size: size)
    }

    private static func setPosition(_ point: CGPoint, of window: AXUIElement) {
        var point = point
        if let value = AXValueCreate(.cgPoint, &point) {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, value)
        }
    }

    private static func setSize(_ size: CGSize, of window: AXUIElement) {
        var size = size
        if let value = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, value)
        }
    }
}

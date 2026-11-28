import AppKit
import CoreGraphics

/// Geometry for deciding whether a click landed outside the open panel.
public enum OutsideClick {
    /// Converts an AppKit frame (bottom-left origin) to event-tap coordinates (top-left origin).
    public static func eventFrame(appKitFrame frame: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: frame.minX, y: primaryScreenHeight - frame.maxY, width: frame.width, height: frame.height)
    }

    public static func isOutside(_ point: CGPoint, panels: [CGRect]) -> Bool {
        !panels.isEmpty && !panels.contains { $0.contains(point) }
    }
}

/// While the panel is open, swallows the first click outside it and closes the panel instead,
/// like a native menu. Without this the click reaches the desktop, and macOS
/// "click wallpaper to reveal desktop" moves every window aside. Needs Accessibility.
@MainActor
public final class OutsideClickGuard {
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var swallowingMouseUp = false
    private var panelFrames: () -> [CGRect] = { [] }
    private var onOutside: () -> Void = {}

    public init() {}

    /// `panelFrames` returns the open panel's frames in AppKit coordinates, or none when it is
    /// closed — then every click passes through untouched. Safe to call repeatedly.
    public func start(panelFrames: @escaping () -> [CGRect], onOutside: @escaping () -> Void) {
        self.panelFrames = panelFrames
        self.onOutside = onOutside
        guard port == nil, Accessibility.isTrusted else { return }
        let types: [CGEventType] = [.leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseUp, .rightMouseUp, .otherMouseUp]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let guardian = Unmanaged<OutsideClickGuard>.fromOpaque(context).takeUnretainedValue()
                let location = event.location
                let swallow = MainActor.assumeIsolated { guardian.shouldSwallow(type: type, at: location) }
                return swallow ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: context
        ) else { return }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        self.port = port
        self.source = source
    }

    public func stop() {
        if let port { CGEvent.tapEnable(tap: port, enable: false); CFMachPortInvalidate(port) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        port = nil
        source = nil
        swallowingMouseUp = false
    }

    private func shouldSwallow(type: CGEventType, at location: CGPoint) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return false
        case .leftMouseUp, .rightMouseUp, .otherMouseUp:
            guard swallowingMouseUp else { return false }
            swallowingMouseUp = false
            return true
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
            let frames = panelFrames().map { OutsideClick.eventFrame(appKitFrame: $0, primaryScreenHeight: primaryHeight) }
            guard OutsideClick.isOutside(location, panels: frames) else { return false }
            swallowingMouseUp = true
            let close = onOutside
            Task { @MainActor in close() }
            return true
        default:
            return false
        }
    }
}

import AppKit
import CoreGraphics

/// Global ⌥Tab handling through a keyboard event tap (needs Accessibility).
/// Swallows Tab while ⌥ is held, and Escape while the switcher is showing.
@MainActor
public final class SwitcherTap {
    /// Called with `true` when the switcher opens with ⌥⇧Tab.
    public var onShow: ((Bool) -> Void)?
    public var onNext: (() -> Void)?
    public var onPrevious: (() -> Void)?
    public var onCommit: (() -> Void)?
    public var onCancel: (() -> Void)?

    public private(set) var isShowing = false
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    static let tabKey: Int64 = 48
    static let escapeKey: Int64 = 53

    private let currentFlags: () -> CGEventFlags

    public init(currentFlags: @escaping () -> CGEventFlags = { CGEventSource.flagsState(.combinedSessionState) }) {
        self.currentFlags = currentFlags
    }

    public var isInstalled: Bool { tap != nil }

    /// Installs the tap if Accessibility is granted. Safe to call repeatedly.
    @discardableResult
    public func install() -> Bool {
        guard tap == nil, Accessibility.isTrusted else { return tap != nil }
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let switcher = Unmanaged<SwitcherTap>.fromOpaque(context).takeUnretainedValue()
                let key = event.getIntegerValueField(.keyboardEventKeycode)
                let flags = event.flags
                let swallow = MainActor.assumeIsolated { switcher.shouldSwallow(type: type, key: key, flags: flags) }
                return swallow ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: context
        ) else { return false }
        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        tap = port
        source = runLoopSource
        return true
    }

    public func end() { isShowing = false }

    /// Returns true when the event must not reach other apps.
    /// Callbacks run after the tap returns, so slow work (listing windows over AX)
    /// never holds up keyboard input for the whole system.
    func shouldSwallow(type: CGEventType, key: Int64, flags: CGEventFlags) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            // ⌥ may have been released while the tap was off.
            if isShowing, !currentFlags().contains(.maskAlternate) {
                isShowing = false
                onCommit?()
            }
            return false
        case .keyDown:
            let optionOnly = flags.contains(.maskAlternate) && !flags.contains(.maskCommand) && !flags.contains(.maskControl)
            if key == Self.tabKey, optionOnly {
                if !isShowing {
                    isShowing = true
                    let reversed = flags.contains(.maskShift)
                    later { $0.onShow?(reversed) }
                } else if flags.contains(.maskShift) {
                    later { $0.onPrevious?() }
                } else {
                    later { $0.onNext?() }
                }
                return true
            }
            if isShowing, key == Self.escapeKey {
                isShowing = false
                later { $0.onCancel?() }
                return true
            }
            return false
        case .flagsChanged:
            if isShowing, !flags.contains(.maskAlternate) {
                isShowing = false
                later { $0.onCommit?() }
            }
            return false
        default:
            return false
        }
    }

    private func later(_ work: @escaping @MainActor (SwitcherTap) -> Void) {
        Task { @MainActor [weak self] in
            if let self { work(self) }
        }
    }
}

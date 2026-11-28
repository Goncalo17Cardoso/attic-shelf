import CoreGraphics
import Foundation
import Observation

@MainActor
public protocol KeyboardTapping: AnyObject {
    /// Starts swallowing keys. Returns false without permission.
    func install(onDisabled: @escaping () -> Void) -> Bool
    func reenable() -> Bool
    func remove()
}

/// Blocks the keyboard for a short time so it can be cleaned.
/// Always ends by itself after `duration`, even if nothing else happens.
@MainActor @Observable
public final class KeyboardCleaner {
    public static let defaultDuration: TimeInterval = 60

    public private(set) var isActive = false
    public private(set) var secondsLeft = 0
    /// Called every time the mode ends (timer, button or failure).
    @ObservationIgnored public var onStop: (() -> Void)?

    @ObservationIgnored private let duration: TimeInterval
    @ObservationIgnored private let tap: any KeyboardTapping
    @ObservationIgnored private let sleep: @Sendable (Duration) async throws -> Void
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private(set) var countdown: Task<Void, Never>?

    public init(
        duration: TimeInterval = KeyboardCleaner.defaultDuration,
        tap: any KeyboardTapping = SystemKeyboardTap(),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        now: @escaping () -> Date = Date.init
    ) {
        self.now = now
        self.duration = duration
        self.tap = tap
        self.sleep = sleep
    }

    public func start() {
        guard !isActive else { return }
        let installed = tap.install { [weak self] in self?.tapWasDisabled() }
        guard installed else { return }
        isActive = true
        secondsLeft = Int(duration)
        // A fixed deadline, so a slow main thread can't stretch the block.
        let deadline = now().addingTimeInterval(duration)
        countdown = Task { [weak self, sleep] in
            while let self, self.isActive, self.secondsLeft > 0 {
                do { try await sleep(.seconds(1)) } catch { return }
                guard self.isActive else { return }
                self.secondsLeft = max(0, Int(deadline.timeIntervalSince(self.now()).rounded(.up)))
            }
            self?.stop()
        }
    }

    public func stop() {
        guard isActive else { return }
        isActive = false
        secondsLeft = 0
        countdown?.cancel()
        tap.remove()
        onStop?()
    }

    /// The Mac is going to sleep: never leave the keyboard blocked across it.
    public func systemWillSleep() {
        stop()
    }

    private func tapWasDisabled() {
        guard isActive else { return }
        if !tap.reenable() { stop() }
    }
}

/// Swallows key, modifier and media/brightness events through a session event tap.
@MainActor
public final class SystemKeyboardTap: KeyboardTapping {
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    fileprivate var onDisabled: (() -> Void)?

    public init() {}

    public func install(onDisabled: @escaping () -> Void) -> Bool {
        guard port == nil else { return true }
        self.onDisabled = onDisabled
        let systemDefined: UInt64 = 14 // NX_SYSDEFINED: media and brightness keys
        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue) | (1 << systemDefined)
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: { _, type, event, context in
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let context {
                        let tap = Unmanaged<SystemKeyboardTap>.fromOpaque(context).takeUnretainedValue()
                        MainActor.assumeIsolated { tap.onDisabled?() }
                    }
                    return Unmanaged.passUnretained(event)
                }
                return nil
            },
            userInfo: context
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        self.port = port
        self.source = source
        return true
    }

    public func reenable() -> Bool {
        guard let port else { return false }
        CGEvent.tapEnable(tap: port, enable: true)
        return CGEvent.tapIsEnabled(tap: port)
    }

    public func remove() {
        if let port { CGEvent.tapEnable(tap: port, enable: false); CFMachPortInvalidate(port) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        port = nil
        source = nil
        onDisabled = nil
    }
}

import Carbon.HIToolbox
import Foundation

/// Registers global hotkeys with Carbon's `RegisterEventHotKey`
/// (works without Accessibility permission).
@MainActor
public final class HotkeyCenter {
    public static let shared = HotkeyCenter()

    private var refs: [EventHotKeyRef] = []
    private var actions: [UInt32: HotkeyAction] = [:]
    private var handler: ((HotkeyAction) -> Void)?
    private var eventHandler: EventHandlerRef?

    private init() {}

    /// Replaces every registered hotkey.
    public func register(_ bindings: [HotkeyAction: Hotkey], handler: @escaping (HotkeyAction) -> Void) {
        installHandlerIfNeeded()
        refs.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
        actions.removeAll()
        self.handler = handler

        for (index, (action, hotkey)) in bindings.sorted(by: { $0.key.rawValue < $1.key.rawValue }).enumerated() {
            let id = UInt32(index + 1)
            var ref: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: OSType(0x4154_5348), id: id) // "ATSH"
            let status = RegisterEventHotKey(hotkey.keyCode, Self.carbonModifiers(hotkey.modifiers), hotKeyID, GetEventDispatcherTarget(), 0, &ref)
            if status == noErr, let ref {
                refs.append(ref)
                actions[id] = action
            }
        }
    }

    fileprivate func fire(id: UInt32) {
        guard let action = actions[id] else { return }
        handler?(action)
    }

    private func installHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            let id = hotKeyID.id
            MainActor.assumeIsolated { HotkeyCenter.shared.fire(id: id) }
            return noErr
        }, 1, &spec, nil, &eventHandler)
    }

    static func carbonModifiers(_ modifiers: Hotkey.Modifiers) -> UInt32 {
        var value: UInt32 = 0
        if modifiers.contains(.control) { value |= UInt32(controlKey) }
        if modifiers.contains(.option) { value |= UInt32(optionKey) }
        if modifiers.contains(.shift) { value |= UInt32(shiftKey) }
        if modifiers.contains(.command) { value |= UInt32(cmdKey) }
        return value
    }
}

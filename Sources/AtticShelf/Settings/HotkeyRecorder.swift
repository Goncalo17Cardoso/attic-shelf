import AppKit
import AtticShelfCore
import SwiftUI

/// Click, press a combination with ⌃, ⌥ or ⌘, done. Escape cancels.
struct HotkeyRecorder: View {
    let hotkey: Hotkey?
    let onChange: (Hotkey) -> Void
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            recording ? stop() : start()
        } label: {
            Text(recording ? "Carrega nas teclas…" : (hotkey?.display ?? "—"))
                .font(.callout.monospaced())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(recording ? Theme.selection : Theme.track, in: .rect(cornerRadius: 6))
                .contentTransition(.opacity)
                .animation(Motion.quick, value: recording)
        }
        .buttonStyle(.plain)
        .onDisappear(perform: stop)
    }

    private func start() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stop(); return nil }
            let modifiers = Self.modifiers(event.modifierFlags)
            guard !modifiers.intersection([.control, .option, .command]).isEmpty else { return nil }
            onChange(Hotkey(keyCode: UInt32(event.keyCode), modifiers: modifiers))
            stop()
            return nil
        }
    }

    private func stop() {
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    static func modifiers(_ flags: NSEvent.ModifierFlags) -> Hotkey.Modifiers {
        var result: Hotkey.Modifiers = []
        if flags.contains(.control) { result.insert(.control) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.command) { result.insert(.command) }
        return result
    }
}

import AppKit
import ApplicationServices

public enum Accessibility {
    public static var isTrusted: Bool { AXIsProcessTrusted() }

    nonisolated(unsafe) private static var promptedThisLaunch = false

    /// For actions the user didn't ask permission for (a hotkey, a paste):
    /// shows the system prompt at most once per launch instead of on every use.
    public static func requestOnce() {
        guard !promptedThisLaunch else { return }
        promptedThisLaunch = true
        request()
    }

    /// Shows the system prompt that sends the user to Settings.
    public static func request() {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    @MainActor
    public static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

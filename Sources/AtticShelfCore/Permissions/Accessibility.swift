import AppKit
import ApplicationServices
import Observation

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

/// Live Accessibility state for views. The menu bar panel stays alive between
/// openings, so a value read once in `onAppear` would go stale after the user
/// grants access in System Settings.
@MainActor @Observable
public final class AccessibilityStatus {
    public static let shared = AccessibilityStatus()

    public private(set) var isTrusted = Accessibility.isTrusted
    /// Called when access is granted while the app is running.
    @ObservationIgnored public var onGranted: (() -> Void)?

    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var timer: Timer?

    private init() {
        // Posted when any app's Accessibility entry changes. The new value can
        // lag the notification slightly, so check again a moment later too.
        observer = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.accessibility.api"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refresh()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self?.refresh() }
            }
        }
        updatePolling()
    }

    public func refresh() {
        let trusted = Accessibility.isTrusted
        guard trusted != isTrusted else { return }
        isTrusted = trusted
        updatePolling()
        if trusted { onGranted?() }
    }

    /// Polls only while access is missing, as a fallback for the notification.
    private func updatePolling() {
        if isTrusted {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
    }
}

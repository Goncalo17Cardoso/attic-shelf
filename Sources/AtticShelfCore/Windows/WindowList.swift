import AppKit
import ApplicationServices

/// Windows of regular apps, front to back.
@MainActor
public enum WindowList {
    public static func current() -> [(entry: SwitcherEntry, window: AXUIElement)] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != ownPID && !$0.isHidden
        }
        let byPID = Dictionary(apps.map { ($0.processIdentifier, $0) }, uniquingKeysWith: { first, _ in first })

        // Z-order of apps from the window server (front first); apps without
        // on-screen windows (other Spaces) go after, in launch order.
        var order: [pid_t] = []
        if let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
            for window in info where (window[kCGWindowLayer as String] as? Int) == 0 {
                if let pid = window[kCGWindowOwnerPID as String] as? pid_t, byPID[pid] != nil, !order.contains(pid) {
                    order.append(pid)
                }
            }
        }
        for app in apps where !order.contains(app.processIdentifier) { order.append(app.processIdentifier) }

        var result: [(SwitcherEntry, AXUIElement)] = []
        for pid in order {
            guard let app = byPID[pid] else { continue }
            let element = AXUIElementCreateApplication(pid)
            // A hung app must not stall the switcher for seconds.
            AXUIElementSetMessagingTimeout(element, 0.25)
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &value) == .success,
                  let windows = value as? [AXUIElement] else { continue }
            for (index, window) in windows.enumerated() where isSwitchable(window) {
                let title = string(kAXTitleAttribute, of: window) ?? ""
                let entry = SwitcherEntry(
                    id: "\(pid)-\(index)",
                    pid: pid,
                    appName: app.localizedName ?? "",
                    title: title.isEmpty ? (app.localizedName ?? "") : title
                )
                result.append((entry, window))
            }
        }
        return result
    }

    private static func isSwitchable(_ window: AXUIElement) -> Bool {
        var minimized: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &minimized) == .success,
           (minimized as? Bool) == true { return false }
        return string(kAXSubroleAttribute, of: window) == (kAXStandardWindowSubrole as String)
    }

    private static func string(_ attribute: String, of element: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    public static func focus(_ window: AXUIElement, pid: pid_t) {
        AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
        NSRunningApplication(processIdentifier: pid)?.activate()
    }
}

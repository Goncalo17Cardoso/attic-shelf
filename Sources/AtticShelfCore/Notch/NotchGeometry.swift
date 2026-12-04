import AppKit

public enum NotchGeometry {
    /// The camera notch, from the two menu bar areas on either side of it.
    /// Returns nil for screens without a notch.
    public static func notchRect(screenFrame: CGRect, leftArea: CGRect?, rightArea: CGRect?, topInset: CGFloat) -> CGRect? {
        guard topInset > 0, let leftArea, let rightArea else { return nil }
        let width = rightArea.minX - leftArea.maxX
        guard width > 0 else { return nil }
        return CGRect(x: leftArea.maxX, y: screenFrame.maxY - topInset, width: width, height: topInset)
    }

    @MainActor
    public static func notchRect(of screen: NSScreen) -> CGRect? {
        notchRect(
            screenFrame: screen.frame,
            leftArea: screen.auxiliaryTopLeftArea,
            rightArea: screen.auxiliaryTopRightArea,
            topInset: screen.safeAreaInsets.top
        )
    }

    /// The built-in screen with a notch, if any.
    @MainActor
    public static func notchedScreen() -> NSScreen? {
        NSScreen.screens.first { notchRect(of: $0) != nil }
    }
}

/// Decides where the notch island runs: Macs with a camera notch but without
/// Apple's own Dynamic Island (the 2026 PROLED MacBook Pro has one).
public enum NotchSupport {
    /// Notched Macs released before the PROLED MacBook Pro (MacBook Pro 2021 to M5, MacBook Air M2 to M4).
    static let notchedModelsWithoutIsland: Set<String> = [
        "MacBookPro18,1", "MacBookPro18,2", "MacBookPro18,3", "MacBookPro18,4",
        "Mac14,2", "Mac14,5", "Mac14,6", "Mac14,9", "Mac14,10", "Mac14,15",
        "Mac15,3", "Mac15,6", "Mac15,7", "Mac15,8", "Mac15,9", "Mac15,10", "Mac15,11", "Mac15,12", "Mac15,13",
        "Mac16,1", "Mac16,5", "Mac16,6", "Mac16,7", "Mac16,8", "Mac16,12", "Mac16,13",
        "Mac17,2",
    ]

    /// On by default only for known notched Macs without Apple's island; unknown or newer models stay off.
    public static func automaticallyEnabled(modelIdentifier: String, hasNotch: Bool) -> Bool {
        hasNotch && notchedModelsWithoutIsland.contains(modelIdentifier)
    }

    /// `setting` nil means automatic. A Mac without a notch never shows the island.
    public static func isEnabled(setting: Bool?, modelIdentifier: String, hasNotch: Bool) -> Bool {
        guard hasNotch else { return false }
        return setting ?? automaticallyEnabled(modelIdentifier: modelIdentifier, hasNotch: hasNotch)
    }

    public static var modelIdentifier: String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var buffer = [UInt8](repeating: 0, count: size)
        sysctlbyname("hw.model", &buffer, &size, nil, 0)
        return String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
    }
}

/// Whether the island should be open for a pointer position (AppKit screen coordinates).
public enum NotchHover {
    /// Extra room around the open panel before it closes, so it doesn't flicker at the edge.
    public static let margin: CGFloat = 6

    public static func shouldExpand(pointer: CGPoint, collapsed: CGRect, expanded: CGRect, isExpanded: Bool) -> Bool {
        let zone = isExpanded ? expanded.insetBy(dx: -margin, dy: -margin) : collapsed
        // Include the top edge: the pointer stops at the screen's last row.
        return pointer.x >= zone.minX && pointer.x <= zone.maxX && pointer.y >= zone.minY && pointer.y <= zone.maxY + 1
    }
}

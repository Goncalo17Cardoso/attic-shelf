import CoreGraphics

public enum WindowPosition: Sendable, CaseIterable {
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case maximize, center

    public init?(_ action: HotkeyAction) {
        switch action {
        case .leftHalf: self = .leftHalf
        case .rightHalf: self = .rightHalf
        case .topHalf: self = .topHalf
        case .bottomHalf: self = .bottomHalf
        case .topLeft: self = .topLeft
        case .topRight: self = .topRight
        case .bottomLeft: self = .bottomLeft
        case .bottomRight: self = .bottomRight
        case .maximize: self = .maximize
        case .center: self = .center
        case .clipboard: return nil
        }
    }
}

/// Frame maths in Accessibility coordinates: origin at the top-left of the
/// primary screen, y grows downwards.
public enum WindowLayout {
    public static func frame(for position: WindowPosition, visibleFrame v: CGRect, current: CGRect) -> CGRect {
        // Whole-point split: the first part gets the floor, the second the rest.
        let leftWidth = (v.width / 2).rounded(.down)
        let topHeight = (v.height / 2).rounded(.down)
        let left = CGRect(x: v.minX, y: v.minY, width: leftWidth, height: v.height)
        let right = CGRect(x: v.minX + leftWidth, y: v.minY, width: v.width - leftWidth, height: v.height)
        let topY = v.minY
        let bottomY = v.minY + topHeight
        let bottomHeight = v.height - topHeight

        switch position {
        case .leftHalf: return left
        case .rightHalf: return right
        case .topHalf: return CGRect(x: v.minX, y: topY, width: v.width, height: topHeight)
        case .bottomHalf: return CGRect(x: v.minX, y: bottomY, width: v.width, height: bottomHeight)
        case .topLeft: return CGRect(x: left.minX, y: topY, width: left.width, height: topHeight)
        case .topRight: return CGRect(x: right.minX, y: topY, width: right.width, height: topHeight)
        case .bottomLeft: return CGRect(x: left.minX, y: bottomY, width: left.width, height: bottomHeight)
        case .bottomRight: return CGRect(x: right.minX, y: bottomY, width: right.width, height: bottomHeight)
        case .maximize: return v
        case .center:
            let width = min(current.width, v.width)
            let height = min(current.height, v.height)
            return CGRect(
                x: v.minX + ((v.width - width) / 2).rounded(.down),
                y: v.minY + ((v.height - height) / 2).rounded(.down),
                width: width,
                height: height
            )
        }
    }

    /// Converts an AppKit screen frame (bottom-left origin) to AX coordinates.
    public static func axVisibleFrame(screenVisibleFrame f: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: f.minX, y: primaryScreenHeight - f.maxY, width: f.width, height: f.height)
    }

    /// The screen that holds the largest part of the window, or nil if none does.
    public static func screenIndex(containing window: CGRect, screens: [CGRect]) -> Int? {
        var best: (index: Int, area: CGFloat)?
        for (index, screen) in screens.enumerated() {
            let overlap = screen.intersection(window)
            guard !overlap.isNull else { continue }
            let area = overlap.width * overlap.height
            if area > 0, area > (best?.area ?? 0) { best = (index, area) }
        }
        return best?.index
    }
}

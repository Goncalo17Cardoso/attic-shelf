import AppKit
import AtticShelfCore
import SwiftUI

/// What the notch view shows and whether it is open.
@MainActor @Observable
final class NotchModel {
    var isHovering = false
    var isDropTargeted = false
    var notchSize = CGSize(width: 185, height: 32)
    var shelf = FileShelf()

    /// Something is playing: the closed island grows "ears" on both sides of the notch.
    var showsMedia = false
    /// Something is playing or paused: the open island shows the media row.
    var hasMediaRow = false
    /// A notice shown in the closed island for a few seconds.
    var activity: NotchActivity?

    var isExpanded: Bool { isHovering || isDropTargeted }

    static let earWidth: CGFloat = 40
    static let activityEarWidth: CGFloat = 118
    static let mediaRowHeight: CGFloat = 74

    var collapsedSize: CGSize {
        let ear = activity != nil ? Self.activityEarWidth : (showsMedia ? Self.earWidth : 0)
        return CGSize(width: notchSize.width + ear * 2, height: notchSize.height)
    }

    var expandedSize: CGSize {
        CGSize(width: 520, height: 196 + (hasMediaRow ? Self.mediaRowHeight : 0))
    }

    static let expandedSize = CGSize(width: 520, height: 196)
}

/// A borderless window that sits exactly over the camera notch and grows into
/// a panel underneath it on hover or when files are dragged onto it.
/// A borderless window over the camera notch. It never changes size: the island
/// grows and shrinks inside it. While closed it ignores the mouse, so clicks reach
/// the menu bar; event monitors watch the pointer to open it on hover or file drags.
@MainActor
final class NotchController {
    private let services: AppServices
    let model = NotchModel()
    private var panel: NotchPanel?
    /// An invisible window exactly over the notch that always takes the pointer and file drags,
    /// so dragging a file onto the notch opens the island even while it ignores the mouse.
    private var catcher: NotchPanel?
    private var observers: [NSObjectProtocol] = []
    private var monitors: [Any] = []
    private var notch: CGRect = .zero
    private(set) lazy var events = NotchEventCenter(services: services, model: model)

    /// Big enough for the open island with media and for the widest notice.
    static let windowSize = CGSize(width: 560, height: NotchModel.expandedSize.height + NotchModel.mediaRowHeight + 12)

    init(services: AppServices) {
        self.services = services
    }

    /// Shows or hides the island for the current settings and screen.
    func update(setting: Bool?) {
        let screen = NotchGeometry.notchedScreen()
        let enabled = NotchSupport.isEnabled(setting: setting, modelIdentifier: NotchSupport.modelIdentifier, hasNotch: screen != nil)
        if enabled, let screen {
            show(on: screen)
        } else {
            hide()
        }
        if observers.isEmpty {
            observers.append(NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.update(setting: self?.services.settings.settings.notchIsland) }
            })
        }
    }

    private func show(on screen: NSScreen) {
        guard let notch = NotchGeometry.notchRect(of: screen) else { return }
        self.notch = notch
        model.notchSize = notch.size
        if panel == nil {
            let panel = NotchPanel()
            let hosting = NSHostingView(rootView:
                NotchView(model: model, claude: services.claude, media: services.nowPlaying,
                          onExpandedChange: { [weak self] in self?.expandedChanged($0) })
                    .environment(\.colorScheme, .dark)
            )
            // The window's size is fixed by us; SwiftUI must not size it.
            hosting.sizingOptions = []
            panel.contentView = hosting
            self.panel = panel
        }
        let size = Self.windowSize
        panel?.setFrame(CGRect(x: notch.midX - size.width / 2, y: notch.maxY - size.height, width: size.width, height: size.height), display: true)
        panel?.ignoresMouseEvents = !model.isExpanded
        if catcher == nil {
            let catcher = NotchPanel()
            let view = NotchCatcherView()
            view.onEnter = { [weak self] dragging in self?.open(dragging: dragging) }
            catcher.contentView = view
            self.catcher = catcher
        }
        catcher?.setFrame(notch, display: false)
        catcher?.orderFrontRegardless()
        panel?.orderFrontRegardless()
        startMonitors()
        events.start()
    }

    private func hide() {
        panel?.orderOut(nil)
        panel = nil
        catcher?.orderOut(nil)
        catcher = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
    }

    private func startMonitors() {
        guard monitors.isEmpty else { return }
        let types: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: types, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.pointerMoved() }
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: types, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.pointerMoved() }
            return event
        }) { monitors.append(local) }
    }

    /// The island's rect for a size, top-aligned on the notch (AppKit screen coordinates).
    private func rect(for size: CGSize) -> CGRect {
        CGRect(x: notch.midX - size.width / 2, y: notch.maxY - size.height, width: size.width, height: size.height)
    }

    private func pointerMoved() {
        let open = NotchHover.shouldExpand(
            pointer: NSEvent.mouseLocation,
            collapsed: rect(for: model.collapsedSize),
            expanded: rect(for: model.expandedSize),
            isExpanded: model.isHovering
        )
        guard open != model.isHovering else { return }
        withAnimation(Motion.spring) { model.isHovering = open }
        panel?.ignoresMouseEvents = !model.isExpanded
    }

    private func open(dragging: Bool) {
        guard !model.isHovering else { return }
        withAnimation(Motion.spring) { model.isHovering = true }
        panel?.ignoresMouseEvents = false
    }

    private func expandedChanged(_ expanded: Bool) {
        services.nowPlaying.setFast(expanded)
        panel?.ignoresMouseEvents = !expanded
        if expanded { model.shelf.pruneMissing() }
    }
}

final class NotchPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Opens the island when the pointer or a file drag reaches the notch.
final class NotchCatcherView: NSView {
    var onEnter: ((Bool) -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) { onEnter?(false) }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        onEnter?(true)
        return .copy
    }
}

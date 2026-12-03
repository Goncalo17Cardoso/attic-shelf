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
@MainActor
final class NotchController {
    private let services: AppServices
    let model = NotchModel()
    private var panel: NotchPanel?
    private var collapseWork: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []
    private var lastExpanded = false
    private(set) lazy var events = NotchEventCenter(services: services, model: model)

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
            panel?.orderOut(nil)
            panel = nil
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
        model.notchSize = notch.size
        if panel == nil {
            let panel = NotchPanel()
            panel.contentView = NSHostingView(rootView:
                NotchView(model: model, claude: services.claude, media: services.nowPlaying,
                          onExpandedChange: { [weak self] in self?.expandedChanged($0) },
                          onLayoutChange: { [weak self] in self?.relayout() })
                    .environment(\.colorScheme, .dark)
            )
            self.panel = panel
        }
        resize(expanded: model.isExpanded, notch: notch)
        panel?.orderFrontRegardless()
        events.start()
    }

    /// The closed or open size changed (music started or stopped).
    private func relayout() {
        guard let screen = NotchGeometry.notchedScreen(), let notch = NotchGeometry.notchRect(of: screen) else { return }
        resize(expanded: model.isExpanded, notch: notch)
    }

    private func expandedChanged(_ expanded: Bool) {
        guard expanded != lastExpanded, let screen = NotchGeometry.notchedScreen(),
              let notch = NotchGeometry.notchRect(of: screen) else { return }
        lastExpanded = expanded
        collapseWork?.cancel()
        services.nowPlaying.setFast(expanded)
        if expanded {
            model.shelf.pruneMissing()
            resize(expanded: true, notch: notch)
        } else {
            // Let the closing animation finish before the window shrinks back.
            let work = DispatchWorkItem { [weak self] in
                guard let self, !self.model.isExpanded else { return }
                self.resize(expanded: false, notch: notch)
            }
            collapseWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
        }
    }

    private func resize(expanded: Bool, notch: CGRect) {
        let size = expanded ? model.expandedSize : model.collapsedSize
        let frame = CGRect(x: notch.midX - size.width / 2, y: notch.maxY - size.height, width: size.width, height: size.height)
        panel?.setFrame(frame, display: true)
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

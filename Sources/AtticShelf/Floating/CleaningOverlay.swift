import AppKit
import AtticShelfCore
import SwiftUI

/// Shows a full-screen glass layer on every screen while the keyboard is blocked.
@MainActor
final class CleaningController {
    let cleaner = KeyboardCleaner()
    private var windows: [NSWindow] = []

    private var sleepObserver: NSObjectProtocol?

    init() {
        cleaner.onStop = { [weak self] in self?.hideOverlay() }
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.cleaner.systemWillSleep() }
        }
    }

    func start() {
        guard Accessibility.isTrusted else {
            Accessibility.request()
            return
        }
        cleaner.start()
        guard cleaner.isActive else { return }
        showOverlay()
    }

    private func showOverlay() {
        windows = NSScreen.screens.map { screen in
            let window = NSWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.level = .screenSaver
            window.backgroundColor = .clear
            window.isOpaque = false
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.contentView = NSHostingView(rootView: CleaningOverlay(cleaner: cleaner))
            window.setFrame(screen.frame, display: true)
            window.alphaValue = 0
            window.orderFrontRegardless()
            return window
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            windows.forEach { $0.animator().alphaValue = 1 }
        }
    }

    private func hideOverlay() {
        let closing = windows
        windows = []
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            closing.forEach { $0.animator().alphaValue = 0 }
        } completionHandler: {
            MainActor.assumeIsolated { closing.forEach { $0.orderOut(nil) } }
        }
    }
}

struct CleaningOverlay: View {
    let cleaner: KeyboardCleaner

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
            VStack(spacing: 16) {
                Image(systemName: "keyboard")
                    .font(.system(size: 44, weight: .light))
                Text("A limpar o teclado")
                    .font(.title.weight(.semibold))
                Text("Termina sozinho em \(cleaner.secondsLeft) s")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(Motion.quick, value: cleaner.secondsLeft)
                Button("Terminar") { cleaner.stop() }
                    .glassButtonStyle()
                    .controlSize(.large)
            }
            .padding(40)
            .glassSurface(cornerRadius: 28)
            .appearEffect()
        }
        .ignoresSafeArea()
        .tint(.primary)
    }
}

/// The card on the home panel.
struct CleaningCard: View {
    let controller: CleaningController

    var body: some View {
        ModuleCard(title: "Teclado", systemImage: "keyboard") {
            Button {
                controller.start()
            } label: {
                Text("Limpar teclado").frame(maxWidth: .infinity)
            }
            .glassButtonStyle()
        }
    }
}

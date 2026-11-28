import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if let folder = PreviewRenderer.outputFolder {
            Task { @MainActor in
                await PreviewRenderer.run(into: folder)
                exit(0)
            }
            return
        }
        AppServices.shared.start()
    }
}

@main
struct AtticShelfApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    private let services = AppServices.shared

    var body: some Scene {
        MenuBarExtra {
            PanelView()
                .environment(services)
                .environment(services.navigation)
        } label: {
            MenuBarLabel(services: services)
        }
        .menuBarExtraStyle(.window)
    }
}

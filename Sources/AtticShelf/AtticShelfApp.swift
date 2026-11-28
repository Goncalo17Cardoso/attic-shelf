import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppServices.shared.start()
    }
}

@main
struct AtticShelfApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    private let services = AppServices.shared

    var body: some Scene {
        MenuBarExtra("Attic Shelf", systemImage: "books.vertical") {
            PanelView()
                .environment(services)
                .environment(services.navigation)
        }
        .menuBarExtraStyle(.window)
    }
}

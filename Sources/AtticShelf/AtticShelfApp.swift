import SwiftUI

@main
struct AtticShelfApp: App {
    @State private var services = AppServices()

    var body: some Scene {
        MenuBarExtra("Attic Shelf", systemImage: "books.vertical") {
            PanelView()
                .environment(services)
                .environment(services.navigation)
        }
        .menuBarExtraStyle(.window)
    }
}

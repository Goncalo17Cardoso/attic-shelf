import SwiftUI

@main
struct AtticShelfApp: App {
    @State private var navigation = PanelNavigation()

    var body: some Scene {
        MenuBarExtra("Attic Shelf", systemImage: "books.vertical") {
            PanelView()
                .environment(navigation)
        }
        .menuBarExtraStyle(.window)
    }
}

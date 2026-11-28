import SwiftUI

enum PanelRoute: Hashable {
    case home, clipboard, settings
}

@MainActor @Observable
final class PanelNavigation {
    var route: PanelRoute = .home
}

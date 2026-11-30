import SwiftUI

enum PanelRoute: Hashable {
    case home, clipboard, settings, cleanup
}

@MainActor @Observable
final class PanelNavigation {
    private(set) var route: PanelRoute = .home

    func go(_ route: PanelRoute) {
        withAnimation(Motion.spring) { self.route = route }
    }
}

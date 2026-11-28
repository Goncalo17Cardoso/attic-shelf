import AtticShelfCore
import SwiftUI

/// Owns every long-lived store so the panel can come and go.
@MainActor @Observable
final class AppServices {
    let navigation = PanelNavigation()
    let claude = ClaudeUsageStore()
    let system = SystemStatsStore()
    let battery = BatteryMonitor()

    init() {
        claude.start()
        battery.start()
    }
}

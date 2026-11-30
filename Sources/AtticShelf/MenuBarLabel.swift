import AtticShelfCore
import SwiftUI

/// Icon plus optional text in the menu bar.
struct MenuBarLabel: View {
    let services: AppServices

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "books.vertical")
            if let text {
                Text(text).monospacedDigit()
            }
        }
    }

    private var text: String? {
        switch services.settings.settings.menuBarText {
        case .none:
            return nil
        case .cpu:
            return Formatters.percent(services.system.cpu)
        case .battery:
            return services.battery.state.map { "\($0.percent)%" }
        case .claudeSession, .claudeWeek, .claudeBoth:
            guard let usage = services.claude.lastUsage else { return nil }
            return services.settings.settings.menuBarText.claudeText(for: usage)
        }
    }
}

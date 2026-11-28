import AtticShelfCore
import SwiftUI

struct BatteryCard: View {
    let state: BatteryState

    var body: some View {
        ModuleCard(title: "Battery", systemImage: symbol) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(state.percent)%")
                        .font(.title2.weight(.semibold))
                        .monospacedDigit()
                        .numericValue(Double(state.percent))
                    Spacer()
                    Text(statusText).font(.callout).foregroundStyle(.secondary)
                }
                Meter(fraction: Double(state.percent) / 100)
                if let details {
                    Text(details).font(.caption).foregroundStyle(.tertiary)
                }
            }
        }
    }

    private var symbol: String {
        switch state.status {
        case .charging: "battery.100percent.bolt"
        case .charged: "battery.100percent"
        case .onBattery: state.percent < 25 ? "battery.25percent" : "battery.75percent"
        }
    }

    private var statusText: String {
        let time = state.minutesRemaining.map(Self.duration)
        switch state.status {
        case .charging: return time.map { "Charging · \($0) until full" } ?? "Charging"
        case .charged: return "Charged"
        case .onBattery: return time.map { "On battery · \($0) left" } ?? "On battery"
        }
    }

    private var details: String? {
        let parts = [
            state.cycleCount.map { "\($0) cycles" },
            state.healthPercent.map { "health \($0)%" },
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func duration(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }
}

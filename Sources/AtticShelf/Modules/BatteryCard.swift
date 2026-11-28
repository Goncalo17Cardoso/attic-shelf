import AtticShelfCore
import SwiftUI

struct BatteryCard: View {
    let state: BatteryState

    var body: some View {
        ModuleCard(title: "Bateria", systemImage: symbol) {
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
        case .charging: return time.map { "A carregar · \($0) até cheia" } ?? "A carregar"
        case .charged: return "Carregada"
        case .onBattery: return time.map { "Na bateria · \($0)" } ?? "Na bateria"
        }
    }

    private var details: String? {
        let parts = [
            state.cycleCount.map { "\($0) ciclos" },
            state.healthPercent.map { "saúde \($0)%" },
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func duration(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }
}

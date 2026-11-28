import AtticShelfCore
import SwiftUI

struct SystemCard: View {
    let store: SystemStatsStore

    var body: some View {
        ModuleCard(title: "Sistema", systemImage: "cpu") {
            VStack(spacing: 8) {
                StatRow(label: "CPU", value: Formatters.percent(store.cpu), fraction: store.cpu / 100)
                if let memory = store.memory {
                    StatRow(
                        label: "Memória",
                        value: "\(Formatters.bytes(memory.used)) / \(Formatters.bytes(memory.total))",
                        fraction: Double(memory.used) / Double(max(1, memory.total))
                    )
                }
                if let disk = store.disk {
                    StatRow(
                        label: "Disco",
                        value: "\(Formatters.bytes(disk.free)) livres",
                        fraction: 1 - Double(disk.free) / Double(max(1, disk.total))
                    )
                }
                HStack {
                    Text("Rede").font(.callout)
                    Spacer()
                    Text("↓ \(Formatters.rate(store.down))  ↑ \(Formatters.rate(store.up))")
                        .font(.callout)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct StatRow: View {
    let label: String
    let value: String
    var fraction: Double?
    var animatedValue: Double?

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(label).font(.callout)
                Spacer()
                Text(value).font(.callout).monospacedDigit().foregroundStyle(.secondary)
                    .numericValue(animatedValue ?? fraction ?? 0)
            }
            if let fraction { Meter(fraction: fraction) }
        }
    }
}

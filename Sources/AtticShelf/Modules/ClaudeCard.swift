import AtticShelfCore
import SwiftUI

struct ClaudeCard: View {
    let store: ClaudeUsageStore

    var body: some View {
        ModuleCard(title: "Claude", systemImage: "sparkle") {
            switch store.state {
            case .loading:
                Text("A carregar…").foregroundStyle(.secondary)
            case .noCredentials:
                Text("Inicia sessão no Claude Code para ver o uso").foregroundStyle(.secondary)
            case .sessionExpired:
                Text("Sessão expirada — abre o Claude Code").foregroundStyle(.secondary)
            case .accessDenied:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Acesso ao Keychain recusado.").foregroundStyle(.secondary)
                    Button("Tentar de novo") { Task { await store.retry() } }
                        .buttonStyle(.plain)
                        .font(.callout.weight(.semibold))
                }
            case .unavailable:
                Text("Sem ligação. A tentar de novo em breve.").foregroundStyle(.secondary)
            case .loaded(let usage):
                // Re-render every minute so the countdown stays current.
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    VStack(alignment: .leading, spacing: 10) {
                        UsageRow(label: "Sessão", window: usage.fiveHour, now: context.date)
                        UsageRow(label: "Semana", window: usage.sevenDay, now: context.date)
                        if store.isStale {
                            Text("desatualizado").font(.caption2).foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }
}

private struct UsageRow: View {
    let label: String
    let window: UsageWindow?
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.callout)
                Spacer()
                Text(window.map { Formatters.percent($0.utilization) } ?? "—")
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                    .numericValue(window?.utilization ?? 0)
            }
            Meter(fraction: (window?.utilization ?? 0) / 100)
            if let text = ResetText.make(resetsAt: window?.resetsAt, now: now) {
                Text(text).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

import AtticShelfCore
import SwiftUI

/// Home panel card: scan, then show how much can be freed.
struct CleanupCard: View {
    let store: CleanupStore
    @Environment(PanelNavigation.self) private var navigation

    var body: some View {
        ModuleCard(title: "Disk cleanup", systemImage: "externaldrive") {
            HStack {
                if store.isScanning {
                    ProgressView().controlSize(.small)
                    Text("Scanning…").foregroundStyle(.secondary)
                } else if store.hasScanned {
                    Text(store.items.isEmpty ? "Nothing to clean" : "\(Formatters.bytes(store.totalSize)) can be freed")
                        .font(.callout)
                        .contentTransition(.opacity)
                } else {
                    Text("Caches, logs and temporary files").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button(store.hasScanned && !store.items.isEmpty ? "Review" : "Scan") {
                    if store.hasScanned && !store.items.isEmpty {
                        navigation.go(.cleanup)
                    } else {
                        Task { await store.scan() }
                    }
                }
                .buttonStyle(.plain)
                .font(.callout.weight(.semibold))
                .disabled(store.isScanning)
            }
            .animation(Motion.spring, value: store.isScanning)
        }
    }
}

/// The list: grouped by category, everything selectable, then to the Trash.
struct CleanupListView: View {
    let store: CleanupStore
    @State private var confirmEmptyTrash = false
    @State private var trashMessage: String?

    var body: some View {
        SubpageView(title: "Disk cleanup") {
            if store.items.isEmpty {
                Text(store.isScanning ? "Scanning…" : "Nothing to clean").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.spacing) {
                        ForEach(CleanupCategory.allCases, id: \.self) { category in
                            let rows = store.items.filter { $0.category == category }
                            if !rows.isEmpty { section(category, rows) }
                        }
                    }
                }
                .frame(height: 340)
                .animation(Motion.spring, value: store.items)
            }

            if let result = store.lastResult {
                Text(resultText(result)).font(.caption).foregroundStyle(.secondary)
                    .transition(.opacity)
            }

            HStack {
                Button("Rescan") { Task { await store.scan() } }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .disabled(store.isScanning || store.isCleaning)
                Spacer()
                Button {
                    Task { await store.moveSelectedToTrash() }
                } label: {
                    Text(store.isCleaning ? "Moving…" : "Move to Trash (\(Formatters.bytes(store.selectedSize)))")
                        .monospacedDigit()
                }
                .glassButtonStyle()
                .disabled(store.selectedSize == 0 || store.isCleaning)
            }
            .font(.callout)

            Divider().opacity(0.4)

            HStack {
                Text(trashMessage ?? "Files in the Trash still use space until it's emptied.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Empty Trash…") { confirmEmptyTrash = true }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.semibold))
            }
        }
        .confirmationDialog("Empty the Trash?", isPresented: $confirmEmptyTrash) {
            Button("Empty Trash", role: .destructive) {
                trashMessage = store.emptyTrash() ? "Trash emptied." : "Couldn't empty the Trash. Allow Attic Shelf to control Finder in System Settings ▸ Privacy & Security ▸ Automation."
            }
        } message: {
            Text("Everything in the Trash is deleted permanently. This can't be undone.")
        }
    }

    private func section(_ category: CleanupCategory, _ rows: [CleanupItem]) -> some View {
        let allSelected = rows.allSatisfy(store.isSelected)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Toggle(isOn: Binding(get: { allSelected }, set: { store.setCategory(category, selected: $0) })) {
                    Text(category.title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                .toggleStyle(.checkbox)
                Spacer()
                Text(Formatters.bytes(rows.reduce(0) { $0 + $1.size }))
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            ForEach(rows) { item in
                HStack {
                    Toggle(isOn: Binding(get: { store.isSelected(item) }, set: { _ in store.toggle(item) })) {
                        Text(item.name).lineLimit(1).truncationMode(.middle)
                    }
                    .toggleStyle(.checkbox)
                    .help(item.url.path)
                    Spacer()
                    Text(Formatters.bytes(item.size)).foregroundStyle(.secondary).monospacedDigit()
                }
                .font(.callout)
                .transition(.opacity)
            }
        }
        .padding(Theme.spacing)
        .glassSurface()
    }

    private func resultText(_ result: CleanupResult) -> String {
        var text = "Moved \(result.movedCount) item\(result.movedCount == 1 ? "" : "s") (\(Formatters.bytes(result.movedSize))) to the Trash."
        if result.failedCount > 0 {
            text += " \(result.failedCount) couldn't be moved — macOS protects them or an app is using them."
        }
        return text
    }
}

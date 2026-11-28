import AtticShelfCore
import SwiftUI

/// The three latest items, shown on the home panel.
struct ClipboardCard: View {
    let store: ClipboardStore
    @Environment(PanelNavigation.self) private var navigation

    var body: some View {
        ModuleCard(title: "Clipboard", systemImage: "doc.on.clipboard") {
            let latest = store.history.items.prefix(3)
            if latest.isEmpty {
                Text("Nada copiado ainda").foregroundStyle(.secondary)
            } else {
                VStack(spacing: 2) {
                    ForEach(latest) { item in
                        ClipboardRow(item: item, store: store) { store.copy(item) }
                            .transition(Motion.reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    }
                }
                .animation(Motion.spring, value: latest.map(\.id))
            }
            Button("Ver tudo") { navigation.go(.clipboard) }
                .buttonStyle(.borderless)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct ClipboardRow: View {
    let item: ClipboardItem
    let store: ClipboardStore
    var selected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if item.kind == .image, let image = store.image(for: item) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 28)
                        .clipShape(.rect(cornerRadius: 4))
                    Text("Imagem").foregroundStyle(.secondary)
                } else {
                    Text(item.text?.replacingOccurrences(of: "\n", with: " ") ?? "")
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer(minLength: 0)
                if item.pinned {
                    Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .contentShape(.rect)
            .background(selected ? Theme.selection : .clear, in: .rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(item.pinned ? "Desafixar" : "Fixar") { store.togglePin(item.id) }
            Button("Apagar") { store.remove(item.id) }
        }
    }
}

/// Full history with search, inside the panel.
struct ClipboardListView: View {
    let store: ClipboardStore
    @State private var query = ""

    var body: some View {
        SubpageView(title: "Clipboard") {
            TextField("Pesquisar", text: $query)
                .textFieldStyle(.plain)
                .padding(8)
                .glassSurface(cornerRadius: 8)
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(store.history.search(query)) { item in
                        HStack(spacing: 4) {
                            ClipboardRow(item: item, store: store) { store.copy(item) }
                            Button { store.togglePin(item.id) } label: {
                                Image(systemName: item.pinned ? "pin.fill" : "pin")
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(height: 320)
            HStack {
                Spacer()
                Button("Limpar") { store.clearUnpinned() }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// The ⌃⌥V picker: arrows choose, Return pastes, Escape closes.
struct ClipboardPicker: View {
    let store: ClipboardStore
    let close: () -> Void
    @State private var query = ""
    @State private var selection = 0
    @FocusState private var focused: Bool

    private var results: [ClipboardItem] { store.history.search(query) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Pesquisar no clipboard", text: $query)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($focused)
                .onSubmit(pasteSelection)
                .onChange(of: query) { selection = 0 }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                            ClipboardRow(item: item, store: store, selected: index == selection) {
                                paste(item)
                            }
                            .id(index)
                        }
                    }
                }
                .onChange(of: selection) { withAnimation(Motion.quick) { proxy.scrollTo(selection) } }
            }
            if results.isEmpty {
                Text("Sem resultados").foregroundStyle(.secondary)
            }
        }
        .padding(Theme.spacing)
        .frame(width: 360, height: 420, alignment: .top)
        .glassSurface(cornerRadius: 20)
        .tint(.primary)
        .onAppear { focused = true }
        .onKeyPress(.downArrow) { withAnimation(Motion.quick) { selection = min(selection + 1, max(0, results.count - 1)) }; return .handled }
        .onKeyPress(.upArrow) { withAnimation(Motion.quick) { selection = max(selection - 1, 0) }; return .handled }
        .onKeyPress(.escape) { close(); return .handled }
    }

    private func pasteSelection() {
        guard results.indices.contains(selection) else { return }
        paste(results[selection])
    }

    private func paste(_ item: ClipboardItem) {
        close()
        store.copyAndPaste(item)
    }
}

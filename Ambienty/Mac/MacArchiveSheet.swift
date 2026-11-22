#if os(macOS)
import SwiftUI

/// The archive window: always in selection mode, as on iOS. Tick mixes, then restore them or delete
/// them for good.
struct MacArchiveSheet: View {
    @ObservedObject var presets: PresetStore
    var close: () -> Void
    @State private var selection = Set<UUID>()
    @State private var pendingDelete: [Preset] = []

    private var selected: [Preset] { presets.archived.filter { selection.contains($0.id) } }
    private var allSelected: Bool { !presets.archived.isEmpty && selection.count == presets.archived.count }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                if presets.archived.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .frame(maxHeight: .infinity)
            footer
        }
        .confirmationDialog(deleteTitle,
                            isPresented: Binding(get: { !pendingDelete.isEmpty },
                                                 set: { if !$0 { pendingDelete = [] } }),
                            titleVisibility: .visible) {
            Button("Delete Permanently", role: .destructive) {
                withAnimation {
                    pendingDelete.forEach(presets.delete)
                    selection.subtract(pendingDelete.map(\.id))
                }
            }
        } message: {
            Text("This can’t be undone.")
        }
    }

    // MARK: - Parts

    private var header: some View {
        ZStack {
            Text(selection.isEmpty ? "Archive" : "\(selection.count) selected")
                .font(.title3.weight(.semibold))
            HStack {
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .frame(width: 40, height: 40)
                        .glass(in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Close")
                Spacer()
                if !presets.archived.isEmpty {
                    Button(allSelected ? "Deselect all" : "Select all") {
                        withAnimation(.easeOut(duration: 0.15)) {
                            selection = allSelected ? [] : Set(presets.archived.map(\.id))
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.body.weight(.medium))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 4) {
                ForEach(presets.archived) { preset in
                    row(preset)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
    }

    private func row(_ preset: Preset) -> some View {
        let isSelected = selection.contains(preset.id)
        return Button {
            withAnimation(.easeOut(duration: 0.15)) {
                if isSelected { selection.remove(preset.id) } else { selection.insert(preset.id) }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .frame(width: 26)
                Image(systemName: preset.symbol)
                    .font(.callout)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.name)
                        .font(.body.weight(.medium))
                    SoundSummary(names: preset.sounds.map(\.sound.name))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(isSelected ? 0.1 : 0),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .contextMenu {
            Button { restore([preset]) } label: {
                Label("Restore", systemImage: "arrow.uturn.backward")
            }
            Button(role: .destructive) { pendingDelete = [preset] } label: {
                Label("Delete Permanently", systemImage: "trash")
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "archivebox.fill")
                .font(.largeTitle.bold())
            Text("Mixes you archive\nshow up here")
                .font(.body)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button { restore(selected) } label: {
                Label("Restore", systemImage: "arrow.uturn.backward")
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .glass(in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            Button { pendingDelete = selected } label: {
                Label("Delete", systemImage: "trash")
                    .foregroundStyle(PillTint.archive.label)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .glass(in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .font(.body.weight(.medium))
        .disabled(selection.isEmpty)
        .opacity(selection.isEmpty ? 0.4 : 1)
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 20)
        .opacity(presets.archived.isEmpty ? 0 : 1)
    }

    private var deleteTitle: String {
        pendingDelete.count == 1 ? "Delete “\(pendingDelete[0].name)” permanently?"
                                 : "Delete \(pendingDelete.count) mixes permanently?"
    }

    private func restore(_ items: [Preset]) {
        withAnimation {
            items.forEach(presets.restore)
            selection.subtract(items.map(\.id))
        }
    }
}
#endif

import SwiftUI

/// Settings page, pushed from the main screen. For now it holds only the preset archive.
struct SettingsView: View {
    @ObservedObject var presets: PresetStore

    var body: some View {
        PresetArchiveView(presets: presets)
            // The main screen hides the bar; this page needs it for the back button
            .toolbar(.visible, for: .navigationBar)
    }
}

/// Archived presets, always in selection mode: tick some or all, then restore or delete them for good.
private struct PresetArchiveView: View {
    @ObservedObject var presets: PresetStore
    @State private var pendingDelete: [Preset] = []
    @State private var editMode = EditMode.active
    @State private var selection = Set<UUID>()

    private var isSelecting: Bool { !presets.archived.isEmpty }
    private var isAllSelected: Bool { !presets.archived.isEmpty && selection.count == presets.archived.count }
    private var selected: [Preset] { presets.archived.filter { selection.contains($0.id) } }

    var body: some View {
        List(selection: $selection) {
            ForEach(presets.archived) { preset in
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preset.name)
                        Text(preset.summary)
                            .font(.footnote)
                            .foregroundStyle(.primary.opacity(0.5))
                    }
                } icon: {
                    Image(systemName: preset.symbol)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .tag(preset.id)
                .contextMenu {
                    Button {
                        restore([preset])
                    } label: {
                        Label("Restore", systemImage: "arrow.uturn.backward")
                    }
                    Button(role: .destructive) {
                        pendingDelete = [preset]
                    } label: {
                        Label("Delete Permanently", systemImage: "trash")
                    }
                }
            }
        }
        // The list's default top inset leaves a gap under the bar that looks like a missing header
        .contentMargins(.top, 12, for: .scrollContent)
        // Same colour as the All sounds sheet
        .scrollContentBackground(.hidden)
        .background(Color.sheetBackground)
        .environment(\.editMode, $editMode)
        .navigationTitle("Archive")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !presets.archived.isEmpty {
                    Button(isAllSelected ? "Deselect All" : "Select All") {
                        withAnimation {
                            selection = isAllSelected ? [] : Set(presets.archived.map(\.id))
                        }
                    }
                }
            }
            if isSelecting {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button("Restore") {
                        restore(selected)
                    }
                    .disabled(selection.isEmpty)
                    Spacer()
                    Button("Delete", role: .destructive) {
                        pendingDelete = selected
                    }
                    .tint(.red)
                    .disabled(selection.isEmpty)
                }
            }
        }
        .toolbar(isSelecting ? .visible : .hidden, for: .bottomBar)
        .overlay {
            if presets.archived.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "archivebox.fill")
                        // Large Title / Emphasized
                        .font(.largeTitle.bold())
                    Text("Mixes you archive\nshow up here")
                        // Headline / Regular; iOS applies the style's tracking itself
                        .font(.headline)
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(Color(white: 0xf5 / 255))
                // Apple's text styles are SF Pro, not the app's rounded default
                .fontDesign(.default)
                .accessibilityElement(children: .combine)
            }
        }
        .alert(deleteTitle,
               isPresented: Binding(get: { !pendingDelete.isEmpty }, set: { if !$0 { pendingDelete = [] } })) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                withAnimation {
                    pendingDelete.forEach(presets.delete)
                    selection.subtract(pendingDelete.map(\.id))
                }
            }
        } message: {
            Text("This can’t be undone.")
        }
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

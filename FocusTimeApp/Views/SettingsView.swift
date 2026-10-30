import SwiftUI

/// Settings page, pushed from the main screen and built from native Form controls.
struct SettingsView: View {
    @ObservedObject var presets: PresetStore

    @AppStorage(SettingsKey.visualStyle) private var visualStyle = VisualStyle.sand

    var body: some View {
        Form {
            Section("Background") {
                BackgroundPicker(selection: $visualStyle)
                    .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
            }

            Section {
                NavigationLink {
                    PresetArchiveView(presets: presets)
                } label: {
                    Label("Preset Archive", systemImage: "archivebox")
                        .badge(presets.archived.count)
                }
            }

            Section {
                Link(destination: URL(string: "https://buymeacoffee.com/lenkevich")!) {
                    HStack(spacing: 4) {
                        Text("Support the developer")
                            .underline()
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.body)
                    .frame(maxWidth: .infinity)
                }
                .tint(.secondary)
                .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        // The main screen hides the bar; this page needs it for the back button
        .toolbar(.visible, for: .navigationBar)
    }
}

/// Cards with a live-looking preview of each background.
private struct BackgroundPicker: View {
    @Binding var selection: VisualStyle

    var body: some View {
        HStack(spacing: 10) {
            ForEach(VisualStyle.allCases) { style in
                Button {
                    selection = style
                } label: {
                    VStack(spacing: 8) {
                        VisualStylePreview(style: style)
                            .aspectRatio(3 / 4.6, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(selection == style ? Color.accentColor : .clear, lineWidth: 3)
                            }
                        HStack(spacing: 4) {
                            if selection == style {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.tint)
                            }
                            Text(style.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == style ? .isSelected : [])
            }
        }
    }
}

/// Archived presets: swipe to restore or delete for good, or Select several at once.
private struct PresetArchiveView: View {
    @ObservedObject var presets: PresetStore
    @State private var pendingDelete: [Preset] = []
    @State private var editMode = EditMode.inactive
    @State private var selection = Set<UUID>()

    private var isSelecting: Bool { editMode.isEditing }
    private var selected: [Preset] { presets.archived.filter { selection.contains($0.id) } }

    var body: some View {
        List(selection: $selection) {
            ForEach(presets.archived) { preset in
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.name)
                    Text(preset.summary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .tag(preset.id)
                .swipeActions(edge: .leading) {
                    Button {
                        restore([preset])
                    } label: {
                        Label("Restore", systemImage: "arrow.uturn.backward")
                    }
                    .tint(.green)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        pendingDelete = [preset]
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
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
        .environment(\.editMode, $editMode)
        .navigationTitle("Preset Archive")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !presets.archived.isEmpty {
                    Button(isSelecting ? "Done" : "Select") {
                        withAnimation {
                            editMode = isSelecting ? .inactive : .active
                            selection.removeAll()
                        }
                    }
                    .fontWeight(isSelecting ? .semibold : .regular)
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
                ContentUnavailableView("No Archived Presets", systemImage: "archivebox",
                                       description: Text("Presets you archive with the archive button show up here."))
            }
        }
        .onChange(of: presets.archived.isEmpty) { _, isEmpty in
            if isEmpty { editMode = .inactive }
        }
        .confirmationDialog(deleteTitle,
                            isPresented: Binding(get: { !pendingDelete.isEmpty }, set: { if !$0 { pendingDelete = [] } }),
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

    private var deleteTitle: String {
        pendingDelete.count == 1 ? "Delete “\(pendingDelete[0].name)” permanently?"
                                 : "Delete \(pendingDelete.count) presets permanently?"
    }

    private func restore(_ items: [Preset]) {
        withAnimation {
            items.forEach(presets.restore)
            selection.subtract(items.map(\.id))
        }
    }
}

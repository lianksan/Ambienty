import SwiftUI

/// Settings page, pushed from the main screen. For now it holds only the preset archive.
extension ToolbarItemPlacement {
    /// Restore and Delete: the bottom bar on iOS, the toolbar on the Mac
    static var actionsBar: ToolbarItemPlacement {
        #if os(iOS)
        .bottomBar
        #else
        .primaryAction
        #endif
    }
}

struct SettingsView: View {
    @ObservedObject var presets: PresetStore
    /// Shown as a full-screen cover (iPad) instead of pushed: it closes with its own button
    var isModal = false

    var body: some View {
        PresetArchiveView(presets: presets)
            #if os(iOS)
            // The main screen hides the bar; this page needs it for the back or close button
            .toolbar(.visible, for: .navigationBar)
            #endif
            .toolbar {
                if isModal {
                    ToolbarItem(placement: .sheetLeading) {
                        SheetCloseButton()
                    }
                }
            }
    }
}

/// Archived presets, always in selection mode: tick some or all, then restore or delete them for good.
private struct PresetArchiveView: View {
    @ObservedObject var presets: PresetStore
    @State private var pendingDelete: [Preset] = []
    #if os(iOS)
    @State private var editMode = EditMode.active
    #endif
    @State private var selection = Set<UUID>()
    @Environment(\.displayScale) private var displayScale

    /// Gap between the checkbox and the icon, and between the icon and the text
    private static let gap: CGFloat = 10
    /// Icons sit in a fixed column, so names line up whatever the symbol's width
    private static let iconWidth: CGFloat = 24
    /// Separators stop this far from the screen edges; also the rows' trailing padding
    private static let separatorInset: CGFloat = 16
    private static let rowPadding: CGFloat = 15
    /// Widest the list gets, so rows on iPad don't stretch across the whole screen
    private static let maxWidth: CGFloat = 640

    private var isSelecting: Bool { !presets.archived.isEmpty }
    private var selected: [Preset] { presets.archived.filter { selection.contains($0.id) } }

    var body: some View {
        List(selection: $selection) {
            ForEach(presets.archived) { preset in
                HStack(spacing: Self.gap) {
                    Image(systemName: preset.symbol)
                        .font(.callout)
                        .foregroundStyle(.primary)
                        .frame(width: Self.iconWidth)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preset.name)
                        SoundSummary(names: preset.sounds.map(\.sound.name))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Separator under each row, inset from both screen edges. The list's own can't be
                // inset past the checkbox, so it's drawn here and reaches out of the content
                .overlay(alignment: .bottom) {
                    GeometryReader { proxy in
                        let frame = proxy.frame(in: .named("archiveList"))
                        Rectangle()
                            .fill(Color.separatorLine)
                            .frame(width: frame.maxX - Self.separatorInset, height: 1 / displayScale)
                            .offset(x: Self.separatorInset - frame.minX,
                                    y: proxy.size.height + Self.rowPadding - 1 / displayScale)
                    }
                }
                .tag(preset.id)
                // The checkbox sits as far from the icon as the icon from the text; a selected row
                // gets a faint glow of its own instead of the system's grey fill
                .listRowInsets(EdgeInsets(top: Self.rowPadding, leading: Self.gap,
                                          bottom: Self.rowPadding, trailing: Self.separatorInset))
                .listRowBackground(Color.primary.opacity(selection.contains(preset.id) ? 0.1 : 0)
                    .animation(.easeOut(duration: 0.2), value: selection))
                .listRowSeparator(.hidden)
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
        .listStyle(.plain)
        .coordinateSpace(.named("archiveList"))
        .frame(maxWidth: Self.maxWidth)
        .frame(maxWidth: .infinity)
        // The list's default top inset leaves a gap under the bar that looks like a missing header
        .contentMargins(.top, 12, for: .scrollContent)
        // Backgrounds / Secondary, the same shade as the elevated sheets
        .scrollContentBackground(.hidden)
        .background(Color.backgroundSecondary)
        #if os(iOS)
        .environment(\.editMode, $editMode)
        #endif
        .navigationTitle(selection.isEmpty ? "Archive" : "\(selection.count) selected")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            if isSelecting {
                ToolbarItemGroup(placement: .actionsBar) {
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
                    // Attached to the button, so the popup grows out of it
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
            }
        }
        #if os(iOS)
        .toolbar(isSelecting ? .visible : .hidden, for: .bottomBar)
        #endif
        .overlay {
            if presets.archived.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "archivebox.fill")
                        // Large Title / Emphasized
                        .font(.largeTitle.bold())
                    Text("Mixes you archive\nshow up here")
                        // Body: 17 pt regular; iOS applies the style's tracking itself
                        .font(.body)
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(.primary)
                .accessibilityElement(children: .combine)
            }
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

/// Sound names on one line: as many as fit, then "N more" for the rest.
struct SoundSummary: View {
    let names: [String]

    var body: some View {
        if names.isEmpty {
            Text("No sounds")
        } else {
            // The first candidate that fits the row's width wins
            ViewThatFits(in: .horizontal) {
                ForEach(Array(stride(from: names.count, through: 1, by: -1)), id: \.self) { count in
                    Text(text(showing: count))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                // Even one name with the count is too long: cut it short
                Text(text(showing: 1))
                    .lineLimit(1)
            }
        }
    }

    private func text(showing count: Int) -> String {
        let shown = names.prefix(count).joined(separator: " · ")
        return count == names.count ? shown : shown + " · \(names.count - count) more"
    }
}

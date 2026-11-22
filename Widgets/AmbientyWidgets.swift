import WidgetKit
import SwiftUI
import AppIntents

@main
struct AmbientyWidgets: WidgetBundle {
    var body: some Widget {
        MixesWidget()
        MixControl()
    }
}

// MARK: - Home screen widget

/// Which mixes the widget shows; as many as its size has room for.
struct SelectMixesIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Mixes"
    static let description = IntentDescription("Choose the mixes to play from the widget.")

    @Parameter(title: "Mixes", size: [.systemSmall: 4, .systemMedium: 4, .systemLarge: 8])
    var mixes: [MixEntity]?
}

struct MixesEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    /// The mixes to draw, already picked from the configuration
    let mixes: [WidgetMix]
}

struct MixesProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> MixesEntry {
        MixesEntry(date: .now, snapshot: .placeholder, mixes: WidgetSnapshot.placeholder.mixes)
    }

    func snapshot(for configuration: SelectMixesIntent, in context: Context) async -> MixesEntry {
        entry(for: configuration, family: context.family)
    }

    func timeline(for configuration: SelectMixesIntent, in context: Context) async -> Timeline<MixesEntry> {
        // The app reloads the widget whenever what plays changes
        Timeline(entries: [entry(for: configuration, family: context.family)], policy: .never)
    }

    private func entry(for configuration: SelectMixesIntent, family: WidgetFamily) -> MixesEntry {
        let snapshot = WidgetStore.read()
        let limit = MixesWidgetView.capacity(of: family)
        let chosen = (configuration.mixes ?? []).compactMap { entity in
            snapshot.mixes.first { $0.id == entity.id }
        }
        // Only the mixes the user put into the widget's slots
        return MixesEntry(date: .now, snapshot: snapshot, mixes: Array(chosen.prefix(limit)))
    }
}

struct MixesWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: SharedConfig.mixesWidgetKind, intent: SelectMixesIntent.self,
                               provider: MixesProvider()) { entry in
            MixesWidgetView(entry: entry)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Mixes")
        .description("Play and pause your mixes.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct MixesWidgetView: View {
    let entry: MixesEntry
    @Environment(\.widgetFamily) private var family

    static func capacity(of family: WidgetFamily) -> Int {
        switch family {
        case .systemSmall, .systemMedium: 4
        default: 8
        }
    }

    /// The slots to draw: the chosen mixes, then empty places up to the minimum
    private var slots: [WidgetMix?] {
        let minimum = Self.capacity(of: family)
        return entry.mixes.map { Optional($0) } + Array(repeating: nil, count: max(0, minimum - entry.mixes.count))
    }

    var body: some View {
        if family == .systemSmall {
            // Round toggles, icon only
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                ForEach(Array(slots.enumerated()), id: \.offset) { _, mix in
                    if let mix {
                        toggle(mix) { MixCircle(mix: mix, isOn: entry.snapshot.isOn(mix.id)) }
                    } else {
                        Circle().fill(Color.white.opacity(0.06)).aspectRatio(1, contentMode: .fit)
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .center)
        } else {
            // Stretched toggles, icon and name
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                ForEach(Array(slots.enumerated()), id: \.offset) { _, mix in
                    if let mix {
                        toggle(mix) { MixPill(mix: mix, isOn: entry.snapshot.isOn(mix.id)) }
                    } else {
                        Capsule().fill(Color.white.opacity(0.06)).frame(height: 44)
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func toggle<Content: View>(_ mix: WidgetMix, @ViewBuilder content: () -> Content) -> some View {
        // Says outright what the tap should do, so it holds even when the app is cold-started by it
        Button(intent: SetMixIntent(mixID: mix.id, value: !entry.snapshot.isOn(mix.id))) { content() }
            .buttonStyle(.plain)
            .accessibilityLabel(mix.name)
            .accessibilityValue(entry.snapshot.isOn(mix.id) ? "Playing" : "Paused")
    }
}

/// A toggle that is just an icon in a circle: filled while the mix plays.
private struct MixCircle: View {
    let mix: WidgetMix
    let isOn: Bool

    var body: some View {
        Image(systemName: mix.symbol)
            .font(.title2)
            .foregroundStyle(isOn ? Color.black : .white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(isOn ? Color.white : Color.white.opacity(0.16), in: Circle())
    }
}

/// A stretched toggle: icon and name.
private struct MixPill: View {
    let mix: WidgetMix
    let isOn: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: mix.symbol)
                .font(.headline)
                .frame(width: 24)
            Text(mix.name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(isOn ? Color.black : .white)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 56)
        .background(isOn ? Color.white : Color.white.opacity(0.16), in: Capsule())
    }
}

// MARK: - Control Center

struct MixControlConfiguration: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Mix"

    @Parameter(title: "Mix") var mix: MixEntity?
}

struct MixControl: ControlWidget {
    struct Value {
        var mix: WidgetMix
        var isOn: Bool
    }

    struct Provider: AppIntentControlValueProvider {
        func previewValue(configuration: MixControlConfiguration) -> Value {
            Value(mix: WidgetSnapshot.placeholder.mixes[0], isOn: false)
        }

        func currentValue(configuration: MixControlConfiguration) async throws -> Value {
            let snapshot = WidgetStore.read()
            // Nothing chosen yet: the user's own mix
            let mix = snapshot.mixes.first { $0.id == configuration.mix?.id } ?? snapshot.mixes.first ?? WidgetSnapshot.placeholder.mixes[0]
            return Value(mix: mix, isOn: snapshot.isOn(mix.id))
        }
    }

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: SharedConfig.mixControlKind, provider: Provider()) { value in
            ControlWidgetToggle(isOn: value.isOn, action: SetMixIntent(mixID: value.mix.id)) {
                Label(value.mix.name, systemImage: value.mix.symbol)
            } valueLabel: { isOn in
                Text(isOn ? "Playing" : "Paused")
            }
            // The playing mix is filled with the accent colour
            .tint(Color(red: 0.42, green: 0.45, blue: 1.0))
        }
        .displayName("Mix")
        .description("Play and pause a mix.")
    }
}

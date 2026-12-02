import SwiftData
import SwiftUI
import WidgetKit

/// What the widget shows: a kudo of the day, like pulling a note out of the jar.
struct KudoEntry: TimelineEntry {
    struct Kudo {
        let text: String
        let date: Date
        let colorName: String
    }

    let date: Date
    let kudo: Kudo?

    static let sample = KudoEntry(
        date: .now,
        kudo: Kudo(text: String(localized: "widget_sample_text"), date: .now, colorName: "yellow")
    )
}

struct KudoProvider: TimelineProvider {
    func placeholder(in context: Context) -> KudoEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (KudoEntry) -> Void) {
        if context.isPreview {
            completion(.sample)
        } else {
            completion(KudoEntry(date: .now, kudo: Self.kudoOfTheDay(from: Self.loadKudos(), on: .now)))
        }
    }

    /// One entry for today; WidgetKit asks again after midnight. Reloads during
    /// the day (leaving the app, a Siri save) pick the same kudo again.
    func getTimeline(in context: Context, completion: @escaping (Timeline<KudoEntry>) -> Void) {
        let now = Date.now
        let entry = KudoEntry(date: now, kudo: Self.kudoOfTheDay(from: Self.loadKudos(), on: now))
        let calendar = Calendar.current
        let nextMidnight = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: now) ?? now)
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }

    static func kudoOfTheDay(from kudos: [KudoEntry.Kudo], on date: Date) -> KudoEntry.Kudo? {
        KudoOfTheDay.index(count: kudos.count, on: date).map { kudos[$0] }
    }

    /// Kudos with text, read straight from the app's store (photo-only kudos
    /// would be an empty note here). Empty when the app hasn't run yet.
    private static func loadKudos() -> [KudoEntry.Kudo] {
        do {
            guard let container = try KudosStore.makeReadOnlyContainer() else { return [] }
            // Sorted, so the same day maps to the same kudo on every reload.
            var descriptor = FetchDescriptor<AccomplishmentEntity>(
                predicate: #Predicate { $0.text != "" },
                sortBy: [SortDescriptor(\.date), SortDescriptor(\.id)]
            )
            descriptor.propertiesToFetch = [\.text, \.date, \.colorHex, \.id]
            return try ModelContext(container).fetch(descriptor).map {
                KudoEntry.Kudo(text: $0.text, date: $0.date, colorName: $0.colorHex)
            }
        } catch {
            print("Widget could not read kudos: \(error)")
            return []
        }
    }
}

struct KudoWidgetView: View {
    let entry: KudoEntry
    @Environment(\.widgetFamily) private var family

    /// Sticky notes stay pastel in dark mode, so the ink stays dark too.
    private let ink = Color(red: 0.15, green: 0.13, blue: 0.1)

    var body: some View {
        Group {
            if let kudo = entry.kudo {
                VStack(alignment: .leading, spacing: 6) {
                    Text(kudo.text)
                        .font(family == .systemSmall ? .callout : .title3)
                        .fontWeight(.medium)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    Text(kudo.date, format: .dateTime.day().month().year())
                        .font(.caption2)
                        .opacity(0.7)
                }
                .accessibilityElement(children: .combine)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("widget_empty_title")
                        .font(.headline)
                    Text("widget_empty_message")
                        .font(.caption)
                        .opacity(0.8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .foregroundStyle(ink)
        .containerBackground(for: .widget) {
            Self.noteColor(entry.kudo?.colorName ?? "yellow")
        }
    }

    private static func noteColor(_ name: String) -> Color {
        let rgb = (AccomplishmentColor(rawValue: name.lowercased()) ?? .yellow).rgbValues
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

struct KudoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KudoWidget", provider: KudoProvider()) { entry in
            KudoWidgetView(entry: entry)
        }
        .configurationDisplayName("widget_display_name")
        .description("widget_description")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct KudosWidgetBundle: WidgetBundle {
    var body: some Widget {
        KudoWidget()
    }
}

#Preview(as: .systemSmall) {
    KudoWidget()
} timeline: {
    KudoEntry.sample
    KudoEntry(date: .now, kudo: nil)
}

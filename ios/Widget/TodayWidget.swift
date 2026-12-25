import SwiftUI
import WidgetKit

/// The next session and what is due, from the file the app leaves after each sync.
struct TodayEntry: TimelineEntry { let date: Date; let snapshot: TodaySnapshot? }

struct TodayProvider: TimelineProvider {
    static let sample = TodaySnapshot(writtenAt: .now, sessions: [.init(uid: "s", name: "Changing Landscapes", type: "Lecture", room: "Hillside Theatre 1", start: .now.addingTimeInterval(2400), end: .now.addingTimeInterval(6000), prep: "Not handed in")],
                                      todos: [.init(title: "Return the library book", due: "2000-01-01")], workspaces: [])
    func placeholder(in context: Context) -> TodayEntry { TodayEntry(date: .now, snapshot: Self.sample) }
    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) { completion(TodayEntry(date: .now, snapshot: context.isPreview ? Self.sample : .load())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let snapshot = TodaySnapshot.load(), now = Date()
        // Change when a session starts or ends, and at midnight.
        let midnight = london.startOfDay(for: now.addingTimeInterval(90_000))
        let changes = (snapshot?.sessions ?? []).flatMap { [$0.start, $0.end] }.filter { $0 > now && $0 < now.addingTimeInterval(172_800) }
        let dates = ([now, midnight] + changes).sorted().prefix(24)
        completion(Timeline(entries: dates.map { TodayEntry(date: $0, snapshot: snapshot) }, policy: .atEnd))
    }
}

private let london: Calendar = { var c = Calendar(identifier: .iso8601); c.timeZone = TimeZone(identifier: "Europe/London")!; return c }()
private func dayKey(_ date: Date) -> String { let c = london.dateComponents([.year, .month, .day], from: date); return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!) }

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry
    private var next: TodaySnapshot.Session? { entry.snapshot?.sessions.first { $0.end > entry.date } }
    private var due: [TodaySnapshot.Todo] { (entry.snapshot?.todos ?? []).filter { $0.due <= dayKey(entry.date) } }

    var body: some View {
        Group {
            switch family {
            case .accessoryInline: Text(next.map { "\(when($0)) \($0.name)" } ?? "No more sessions")
            case .accessoryRectangular:
                if let next { VStack(alignment: .leading) { Text(when(next)).font(.headline); Text(next.name).lineLimit(1); Text(next.room ?? next.type).lineLimit(1).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading) }
                else { Text(entry.snapshot == nil ? "Open Study Copilot" : "No more sessions") }
            default: home
            }
        }
        .containerBackground(Theme.card, for: .widget)
        .widgetURL(URL(string: next.map { "studycopilot://session/\($0.uid.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")" } ?? "studycopilot://today"))
    }

    private var home: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                if let next {
                    Text(when(next)).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                    Text(next.name).font(.headline).lineLimit(3).minimumScaleFactor(0.8)
                    if let room = next.room { Text(room).font(.subheadline).lineLimit(2) }
                    Spacer(minLength: 0)
                    Text(next.prep.map { $0 == "Not handed in" ? "Prep not handed in" : $0 } ?? "Prep done").font(.caption2).foregroundStyle(Theme.secondary)
                } else if entry.snapshot == nil { Text("Open Study Copilot to fill this in.").font(.subheadline).foregroundStyle(Theme.secondary) }
                else { Text("No more sessions").font(.headline); Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if family == .systemMedium {
                VStack(alignment: .leading, spacing: 5) {
                    Text(due.isEmpty ? "Nothing due" : "\(due.count) due").font(.caption.weight(.semibold)).foregroundStyle(Theme.secondary)
                    ForEach(due.prefix(3), id: \.self) { Text($0.title).font(.subheadline).lineLimit(1) }
                    Spacer(minLength: 0)
                    Link(destination: URL(string: "studycopilot://capture")!) { Label("Capture", systemImage: "plus").font(.caption.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 6).background(Theme.fill, in: .capsule) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(Theme.text)
    }
    private func when(_ s: TodaySnapshot.Session) -> String {
        if s.start <= entry.date { return "Now, until \(time(s.end))" }
        if dayKey(s.start) == dayKey(entry.date) { return time(s.start) }
        var day = Date.FormatStyle(locale: Locale(identifier: "en_GB")).weekday(.abbreviated); day.timeZone = london.timeZone
        return "\(s.start.formatted(day)) \(time(s.start))"
    }
    private func time(_ d: Date) -> String { let c = london.dateComponents([.hour, .minute], from: d); return String(format: "%02d:%02d", c.hour!, c.minute!) }
}

@main
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: TodayProvider()) { TodayWidgetView(entry: $0) }
            .configurationDisplayName("Today").description("Your next session and what is due.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

import SwiftUI
import StudyKit

/// Fits what's due into the day's free time. Nothing reaches the calendar until it's confirmed.
struct PlanDayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var day: String
    @State private var from = 9 * 60
    @State private var until = 21 * 60
    @State private var minutes = TimeBlocks.defaultBlockMinutes
    @State private var skipped: Set<String> = []
    @State private var extra: Set<String> = []
    @State private var anchors: [Anchor] = []
    @State private var plan: TimeBlocks.Placement?
    @State private var added: Set<String> = []
    private struct Anchor: Identifiable { let id = UUID(); var title = ""; var from = 12 * 60; var until = 13 * 60 }

    var body: some View {
        let kept = model.store.calendarEvents(CalendarView.range(for: day)), all = tasks()
        NavigationStack {
            Form {
                if let plan { proposal(plan) } else {
                    Section {
                        Picker("Day", selection: $day) { ForEach(0..<7, id: \.self) { i in let k = LondonDay.shift(LondonDay.key(), i); Text(i == 0 ? "Today" : i == 1 ? "Tomorrow" : CaptureLogic.shortDayLabel(k)).tag(k) } }
                        ClockPicker("From", $from); ClockPicker("Until", $until)
                        Stepper("\(minutes) min for each", value: $minutes, in: 15...180, step: 15)
                    } footer: {
                        if kept == nil { Text("Your calendar for this day hasn't loaded, so the plan can't avoid what's in it. Connect and pull down on Calendar first.").foregroundStyle(Theme.warning) }
                        else { Text("Your sessions, events and routines are kept free.") }
                    }
                    Section("What to fit in") {
                        if all.due.isEmpty { Text("Nothing is due by then. Choose something else below.").foregroundStyle(Theme.secondary) }
                        ForEach(all.due) { t in Toggle(t.title, isOn: Binding { !skipped.contains(t.id) } set: { if $0 { skipped.remove(t.id) } else { skipped.insert(t.id) } }) }
                        if !all.other.isEmpty { DisclosureGroup("Other todos") { ForEach(all.other) { t in Toggle(t.title, isOn: Binding { extra.contains(t.id) } set: { if $0 { extra.insert(t.id) } else { extra.remove(t.id) } }) } } }
                    }
                    Section("Also keep free") {
                        ForEach($anchors) { $a in VStack { TextField("Lunch, gym…", text: $a.title); ClockPicker("From", $a.from); ClockPicker("Until", $a.until) } }.onDelete { anchors.remove(atOffsets: $0) }
                        Button("Add a time", systemImage: "plus") { anchors.append(Anchor()) }
                    }
                    Button("Make a plan") { make() }.bold().disabled(kept == nil || until <= start || chosen(all).isEmpty)
                }
            }
            .navigationTitle("Plan my day").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(plan == nil ? "Cancel" : "Back") { if plan == nil { dismiss() } else { plan = nil } } } }
            .task(id: day) { if kept == nil { try? await model.store.refreshCalendar(CalendarView.range(for: day)) } }
        }
        .interactiveDismissDisabled(plan != nil)
    }

    @ViewBuilder private func proposal(_ p: TimeBlocks.Placement) -> some View {
        Section {
            if p.placed.isEmpty { Text("There's no gap long enough. Go back and shorten the blocks or widen the hours.") }
            ForEach(p.placed) { b in
                VStack(alignment: .leading, spacing: 6) {
                    RowText(b.candidate.title, "\(TimeBlocks.formatHHmm(b.startMinutes)) to \(TimeBlocks.formatHHmm(b.endMinutes))")
                    if added.contains(b.id) { Tag("In your calendar", "checkmark", Theme.named("mint")) } else {
                        Stepper("\(b.endMinutes - b.startMinutes) min", onIncrement: b.endMinutes + 5 <= limit(b, p) ? { stretch(b, 5) } : nil, onDecrement: b.endMinutes - b.startMinutes > TimeBlocks.minBlockMinutes ? { stretch(b, -5) } : nil).font(.subheadline)
                    }
                }
                .swipeActions { if !added.contains(b.id) { Button("Leave out", systemImage: "xmark") { plan?.placed.removeAll { $0.id == b.id } }.tint(Theme.warning) } }
            }
        } header: { Text(CalendarLogic.formatDayHeading(day)) } footer: { Text("Swipe a block to leave it out.") }
        if !p.unplaced.isEmpty { Section("Didn't fit") { ForEach(p.unplaced) { Text($0.title) } } }
        Section {
            WorkButton("Add \(p.placed.count { !added.contains($0.id) }) to Google Calendar") { try await confirm(p) }.bold().disabled(p.placed.allSatisfy { added.contains($0.id) })
            if added.isEmpty { Button("Try another order", systemImage: "shuffle") { make() } }
        }
    }

    /// Today starts from the next quarter hour.
    private var start: Int {
        guard day == LondonDay.key(), let now = TimeBlocks.parseHHmm(LondonDay.time(Date())) else { return from }
        return max(from, (now + 14) / 15 * 15)
    }
    private func tasks() -> (due: [TimeBlocks.Candidate], other: [TimeBlocks.Candidate]) {
        let todos = model.store.rows(Todo.self).filter { $0.completedAt == nil && $0.parentId == nil }, study = model.store.rows(EducationTask.self).filter { $0.completedAt == nil }
        let isDue = { (d: String?) in d.map { $0 <= day } ?? false }
        return (TimeBlocks.candidates(todos: todos.filter { isDue($0.dueDate) }, educationTasks: study.filter { isDue($0.dueDate) }),
                TimeBlocks.candidates(todos: todos.filter { !isDue($0.dueDate) }, educationTasks: study.filter { !isDue($0.dueDate) }))
    }
    private func chosen(_ all: (due: [TimeBlocks.Candidate], other: [TimeBlocks.Candidate])) -> [TimeBlocks.Candidate] { all.due.filter { !skipped.contains($0.id) } + all.other.filter { extra.contains($0.id) } }
    private func make() {
        let events = model.store.calendarEvents(CalendarView.range(for: day))?.events ?? []
        var busy = model.store.agenda(day, events: events).compactMap { item in CalendarLogic.timedRange(of: item).map { TimeBlocks.Busy(id: item.id, title: item.title, startMinutes: $0.startMinutes, endMinutes: $0.endMinutes) } }
        busy += anchors.filter { $0.until > $0.from }.map { TimeBlocks.Busy(id: $0.id.uuidString, title: $0.title, startMinutes: $0.from, endMinutes: $0.until) }
        var rng = SystemRandomNumberGenerator()
        plan = TimeBlocks.plan(window: .init(startMinutes: start, endMinutes: until), busy: busy, candidates: chosen(tasks()), durationMinutes: minutes, using: &rng)
        added = []
    }
    /// A block can grow to the next block in its gap, or the gap's end.
    private func limit(_ b: TimeBlocks.Placed, _ p: TimeBlocks.Placement) -> Int { p.placed.filter { $0.startMinutes > b.startMinutes }.map(\.startMinutes).min().map { min($0, b.gapEndMinutes) } ?? b.gapEndMinutes }
    private func stretch(_ b: TimeBlocks.Placed, _ by: Int) { if let i = plan?.placed.firstIndex(where: { $0.id == b.id }) { plan?.placed[i].endMinutes += by } }
    /// One at a time, remembering what's in, so a dropped connection never adds one twice.
    private func confirm(_ p: TimeBlocks.Placement) async throws {
        for b in p.placed where !added.contains(b.id) {
            guard let at = LondonDay.date(day, TimeBlocks.formatHHmm(b.startMinutes)) else { continue }
            try await model.store.confirmTimeBlock(title: b.candidate.title, start: at, minutes: b.endMinutes - b.startMinutes)
            added.insert(b.id)
        }
        dismiss(); model.say("Your plan is in Google Calendar")
    }
}

/// A time of day held as minutes, so a date never gets mixed in.
private struct ClockPicker: View {
    let title: String
    @Binding var minutes: Int
    init(_ title: String, _ minutes: Binding<Int>) { self.title = title; _minutes = minutes }
    var body: some View {
        DatePicker(title, selection: Binding { LondonDay.date("2026-01-05", TimeBlocks.formatHHmm(minutes)) ?? Date() } set: { minutes = TimeBlocks.parseHHmm(LondonDay.time($0)) ?? minutes }, displayedComponents: .hourAndMinute)
            .environment(\.timeZone, LondonDay.zone)
    }
}

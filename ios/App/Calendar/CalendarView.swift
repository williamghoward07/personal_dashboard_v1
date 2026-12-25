import SwiftUI
import StudyKit

/// When? The chosen day, then the rest of its week.
struct CalendarView: View {
    private enum Sheet: Identifiable { case event, plan, routines, month; var id: Self { self } }
    @Environment(AppModel.self) private var model
    @State private var day = LondonDay.key()
    @State private var sheet: Sheet?
    @State private var problem: String?
    @State private var removing: RoutineInstance?

    var body: some View {
        let store = model.store, range = Self.range(for: day), kept = store.calendarEvents(range), monday = LondonDay.monday(of: day)
        let days = (0...LondonDay.days(from: day, to: LondonDay.shift(monday, 6))).map { LondonDay.shift(day, $0) }, agenda = store.agenda(days: Set(days), events: kept?.events ?? [])
        List {
            SyncNote()
            if kept == nil {
                Text(problem.map { "Your Google Calendar for this week hasn't loaded: \($0)" } ?? "Loading this week's calendar…").foregroundStyle(problem == nil ? Theme.secondary : Theme.warning)
            } else if let problem { Text("Showing the last copy of this week: \(problem)").font(.subheadline).foregroundStyle(Theme.warning) }
            ForEach(days, id: \.self) { key in
                let items = agenda[key] ?? []
                if !items.isEmpty || key == day {
                    Section(key == LondonDay.key() ? "Today, \(CaptureLogic.shortDayLabel(key))" : CalendarLogic.formatDayHeading(key)) {
                        if items.isEmpty { Text(kept == nil ? "Nothing from the app itself. Calendar events aren't here yet." : "Nothing planned.").foregroundStyle(Theme.secondary) }
                        ForEach(items) { item in
                            if case .routine(let r) = item { AgendaRow(item: item).swipeActions { Button("Remove", systemImage: "trash") { removing = r }.tint(Theme.danger) }.contextMenu { Button("Remove from calendar", systemImage: "trash", role: .destructive) { removing = r } } } else { AgendaRow(item: item) }
                        }
                    }
                }
            }
            if let kept { Age("Calendar", kept.fetchedAt).listRowBackground(Color.clear) }
        }
        .studyList().refreshable { await model.refresh(force: true); await load() }
        .safeAreaInset(edge: .top, spacing: 0) { WeekStrip(day: $day).background(Theme.background) }
        .navigationTitle(Self.monthTitle(day)).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button("Go to a date", systemImage: "calendar") { sheet = .month } }
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Add", systemImage: "plus") {
                    Button("New event", systemImage: "calendar.badge.plus") { sheet = .event }
                    Button("Plan my day", systemImage: "wand.and.stars") { sheet = .plan }
                    Button("Routines", systemImage: "repeat") { sheet = .routines }
                }
            }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .event: EventEditor(day: day)
            case .plan: PlanDayView(day: max(day, LondonDay.key()))
            case .routines: RoutinesView(day: day)
            case .month:
                NavigationStack {
                    DatePicker("Date", selection: Binding { LondonDay.start(day) ?? Date() } set: { day = LondonDay.key($0); sheet = nil }, displayedComponents: .date)
                        .datePickerStyle(.graphical).environment(\.timeZone, LondonDay.zone).environment(\.calendar, LondonDay.calendar).padding()
                        .toolbar { Button("Today") { day = LondonDay.key(); sheet = nil } }
                }.presentationDetents([.medium, .large])
            }
        }
        .confirmationDialog("Remove “\(removing?.routineName ?? "")” from your Google Calendar?", isPresented: Binding { removing != nil } set: { if !$0 { removing = nil } }, titleVisibility: .visible, presenting: removing) { r in
            Button("Remove", role: .destructive) { Task { do { try await store.removeRoutineInstance(r.id); await load() } catch { model.say("Couldn't remove it: \(error.localizedDescription)") } } }
        }
        .task(id: "\(monday)-\(store.calendarVersion)") { await load() }
    }

    private func load() async {
        do { try await model.store.refreshCalendar(Self.range(for: day)); problem = nil } catch is CancellationError {} catch { problem = error.localizedDescription }
    }
    /// The app keeps this week and next together; any other week is fetched on its own.
    static func range(for day: String) -> LondonDay.Range {
        let kept = AppModel.agendaRange()
        if day >= kept.startKey, day < kept.endKey { return kept }
        let monday = LondonDay.monday(of: day)
        return .init(startKey: monday, endKey: LondonDay.shift(monday, 7))
    }
    private static func monthTitle(_ day: String) -> String {
        var style = Date.FormatStyle().month(.wide).year(); style.timeZone = LondonDay.zone
        return (LondonDay.start(day) ?? Date()).formatted(style)
    }
}

/// Seven days to tap. Swipe or use the arrows for other weeks.
private struct WeekStrip: View {
    @Binding var day: String
    var body: some View {
        let monday = LondonDay.monday(of: day), today = LondonDay.key()
        HStack(spacing: 0) {
            step("chevron.left", "Previous week", -7)
            ForEach(0..<7, id: \.self) { i in
                let key = LondonDay.shift(monday, i), on = key == day
                Button { day = key } label: {
                    VStack(spacing: 2) {
                        Text(["M", "T", "W", "T", "F", "S", "S"][i]).font(.caption2)
                        Text("\(Int(key.suffix(2)) ?? 0)").font(.body.weight(on || key == today ? .bold : .regular))
                        Circle().fill(key == today ? (on ? .white : Theme.accent) : .clear).frame(width: 4, height: 4)
                    }
                    .foregroundStyle(on ? .white : Theme.text).frame(maxWidth: .infinity, minHeight: 52).background(on ? Theme.fill : .clear, in: .rect(cornerRadius: 12)).contentShape(.rect)
                }
                .accessibilityLabel(CalendarLogic.formatDayHeading(key)).accessibilityAddTraits(on ? .isSelected : [])
            }
            step("chevron.right", "Next week", 7)
        }
        .buttonStyle(.plain).padding(.horizontal, 8).padding(.bottom, 6)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in if abs(v.translation.width) > abs(v.translation.height) { move(v.translation.width < 0 ? 7 : -7) } })
    }
    private func step(_ symbol: String, _ label: String, _ by: Int) -> some View {
        Button { move(by) } label: { Image(systemName: symbol).foregroundStyle(Theme.secondary).frame(width: 30, height: 52).contentShape(.rect) }.accessibilityLabel(label)
    }
    /// Another week opens on its Monday, and this week on today.
    private func move(_ by: Int) { let monday = LondonDay.shift(LondonDay.monday(of: day), by), today = LondonDay.key(); day = LondonDay.monday(of: today) == monday ? today : monday }
}

private struct EventEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let day: String
    @State private var title = ""
    @State private var notes = ""
    @State private var timed = true
    @State private var at = Date()
    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title)
                Toggle("At a time", isOn: $timed)
                DatePicker("When", selection: $at, displayedComponents: timed ? [.date, .hourAndMinute] : .date).environment(\.timeZone, LondonDay.zone)
                TextField("Notes", text: $notes, axis: .vertical)
                Section { WorkButton("Add to Google Calendar") { try await model.store.createEvent(title: title, date: LondonDay.key(at), time: timed ? LondonDay.time(at) : nil, notes: notes.isEmpty ? nil : notes); dismiss(); model.say("Added “\(title)”") }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty) }
                    footer: { Text("This goes straight into Google Calendar, so it needs a connection. Change it later in Google Calendar.") }
            }
            .navigationTitle("New event").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear { at = LondonDay.date(day, day == LondonDay.key() ? String(format: "%02d:00", min(23, LondonDay.calendar.component(.hour, from: Date()) + 1)) : "09:00") ?? Date() }
        }
    }
}

/// Routines are timed stacks that go into Google Calendar. They have no done state.
private struct RoutinesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let day: String
    @State private var picked: Routine?
    @State private var editing: Routine?
    @State private var deleting: Routine?

    var body: some View {
        let store = model.store
        NavigationStack {
            List {
                let all = store.rows(Routine.self).sorted { $0.name < $1.name }
                if all.isEmpty { EmptyNote("No routines yet", "repeat", "A routine is a set of steps with times, such as a wind-down, that you put into your calendar in one go.") }
                ForEach(all) { r in
                    let steps = steps(r)
                    Button { picked = r } label: { Label { RowText(r.name, "\(steps.map(\.durationMinutes).reduce(0, +)) min · \(steps.map(\.name).joined(separator: ", "))") } icon: { Image(systemName: "repeat").foregroundStyle(Theme.hex(r.colour)) } }
                        .accessibilityHint("Choose a time for it").disabled(steps.isEmpty)
                        .swipeActions { Button("Delete", systemImage: "trash") { deleting = r }.tint(Theme.danger); Button("Edit", systemImage: "pencil") { editing = r }.tint(Theme.accent) }
                        .contextMenu { Button("Edit", systemImage: "pencil") { editing = r }; Button("Delete", systemImage: "trash", role: .destructive) { deleting = r } }
                }
            }
            .studyList().navigationTitle("Routines").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }; ToolbarItem { Button("New routine", systemImage: "plus") { editing = Routine(colour: "#4E8076", name: "") } } }
            .navigationDestination(item: $picked) { r in SchedulePicker(routine: r, day: day) { dismiss() } }
            .sheet(item: $editing) { RoutineEditor(routine: $0, steps: steps($0)) }
            .confirmationDialog("Delete “\(deleting?.name ?? "")”?", isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }, titleVisibility: .visible, presenting: deleting) { r in
                Button("Delete routine", role: .destructive) { store.delete(Routine.self, r.id, summary: "Delete “\(r.name)”") }
            } message: { _ in Text("Times already in your calendar stay there.") }
        }
    }
    private func steps(_ r: Routine) -> [RoutineStep] { model.store.rows(RoutineStep.self).filter { $0.routineId == r.id }.sorted { $0.sortOrder < $1.sortOrder } }
}

private struct SchedulePicker: View {
    @Environment(AppModel.self) private var model
    let routine: Routine, day: String, done: () -> Void
    @State private var at = Date()
    var body: some View {
        Form {
            DatePicker("Start", selection: $at).environment(\.timeZone, LondonDay.zone)
            WorkButton("Add to Google Calendar") { try await model.store.scheduleRoutine(routine.id, at: at); done(); model.say("Added “\(routine.name)”") }
        }
        .navigationTitle(routine.name).onAppear { if day != LondonDay.key() { at = LondonDay.date(day, LondonDay.time(Date())) ?? Date() } }
    }
}

private struct RoutineEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var routine: Routine
    @State var steps: [RoutineStep]
    private static let colours = [("Teal", "#4E8076"), ("Green", "#62774F"), ("Blue", "#527B88"), ("Purple", "#8167A4"), ("Pink", "#9B5E80"), ("Orange", "#9C572E")]
    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $routine.name)
                Picker("Colour", selection: $routine.colour) {
                    if !Self.colours.contains(where: { $0.1 == routine.colour }) { Text("Current").tag(routine.colour) }
                    ForEach(Self.colours, id: \.1) { Text($0.0).tag($0.1) }
                }
                Section("Steps") {
                    ForEach($steps) { $s in
                        VStack(alignment: .leading) { TextField("Step", text: $s.name); Stepper("\(s.durationMinutes) min", value: $s.durationMinutes, in: 5...240, step: 5) }
                    }
                    .onDelete { steps.remove(atOffsets: $0) }.onMove { steps.move(fromOffsets: $0, toOffset: $1) }
                    Button("Add a step", systemImage: "plus") { steps.append(RoutineStep(durationMinutes: 10, name: "", routineId: routine.id, sortOrder: steps.count)) }
                }
            }
            .navigationTitle("Routine").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(routine.name.trimmingCharacters(in: .whitespaces).isEmpty || !steps.contains { !$0.name.isEmpty }) } }
        }
    }
    private func save() {
        let store = model.store, old = store.rows(RoutineStep.self).filter { $0.routineId == routine.id }, kept = steps.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        if store.row(Routine.self, routine.id) == nil { store.insert(routine, summary: "Add “\(routine.name)”") } else { store.update(Routine.self, routine.id, [.name: .string(routine.name), .colour: .string(routine.colour)], summary: "Edit “\(routine.name)”") }
        for gone in old where !kept.contains(where: { $0.id == gone.id }) { store.delete(RoutineStep.self, gone.id, summary: "Delete step") }
        for (i, s) in kept.enumerated() {
            var s = s; s.sortOrder = i
            if let before = old.first(where: { $0.id == s.id }) {
                if before != s { store.update(RoutineStep.self, s.id, [.name: .string(s.name), .durationMinutes: .init(s.durationMinutes), .sortOrder: .init(i)], summary: "Edit step") }
            } else { store.insert(s, summary: "Add step") }
        }
        dismiss()
    }
}

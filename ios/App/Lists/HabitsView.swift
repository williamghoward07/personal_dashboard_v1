import SwiftUI
import StudyKit

struct HabitsView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: Habit?
    @State private var makingRoutine = false

    var body: some View {
        let store = model.store, today = LondonDay.key(), week = LondonDay.week()
        let plan = HabitLogic.schedule(store.rows(Habit.self), completions: store.rows(HabitCompletion.self).filter { week.contains($0.completedOn) }, todayKey: today)
            .sorted { ($0.habit.sortOrder, $0.habit.id) < ($1.habit.sortOrder, $1.habit.id) }
        let now = plan.filter { $0.scheduledToday || $0.completedToday }, other = plan.filter { !$0.scheduledToday && !$0.completedToday }
        List {
            SyncNote()
            if plan.isEmpty { EmptyNote("No habits yet", "repeat", "Add one, or set up a morning routine with steps to tick.") }
            if !now.isEmpty { Section("Today") { ForEach(now) { HabitRow(schedule: $0, day: today) } } }
            if !other.isEmpty { Section("Not today") { ForEach(other) { HabitRow(schedule: $0, day: today) } } }
            Section {
                Button("New habit", systemImage: "plus") { editing = Habit(colour: "#4e8076", frequencyType: "daily", icon: "✅", widget: "habits") }
                Button("Set up a morning routine", systemImage: "sunrise") { makingRoutine = true }
            }
            let paused = store.rows(Habit.self).filter { !$0.isActive }
            if !paused.isEmpty { Section("Paused") { ForEach(paused) { h in NavigationLink("\(h.icon) \(h.name)", value: Route.habit(h.id)) } } }
        }
        .studyList().syncsOnPull(model)
        .sheet(item: $editing) { HabitEditor(habit: $0) }
        .sheet(isPresented: $makingRoutine) { RoutineSetup() }
    }
}

struct HabitRow: View {
    @Environment(AppModel.self) private var model
    let schedule: HabitLogic.Schedule, day: String
    @State private var logging = false
    @State private var amount = ""

    var body: some View {
        let store = model.store, habit = schedule.habit, all = store.rows(HabitCompletion.self)
        let status = HabitLogic.routineWeekStatus(habit, completions: all, todayKey: day, weekStartKey: LondonDay.monday(of: day))
        let logged = all.first { $0.habitId == habit.id && $0.completedOn == day }
        HStack(spacing: 0) {
            Tick("\(habit.name) today", done: schedule.completedToday) {
                if schedule.completedToday { store.setHabit(habit, on: day, done: false) } else if habit.isQuantifiable { amount = logged?.value.map { $0.formatted() } ?? ""; logging = true } else { store.setHabit(habit, on: day, done: true) }
            }
            NavigationLink(value: Route.habit(habit.id)) {
                RowText("\(habit.icon) \(habit.name)", [habit.isQuantifiable ? "\((logged?.value ?? 0).formatted()) of \((habit.targetValue ?? 0).formatted()) \(habit.unit ?? "")" : nil, "\(status.done) of \(status.target) this week"].compactMap { $0 }.joined(separator: " · "))
            }
        }
        .alert("\(habit.name) today", isPresented: $logging) {
            TextField(habit.unit ?? "Amount", text: $amount).keyboardType(.decimalPad)
            Button("Save") { if let value = Double(amount.replacingOccurrences(of: ",", with: ".")) { store.setHabit(habit, on: day, done: true, value: value) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("Target: \((habit.targetValue ?? 0).formatted()) \(habit.unit ?? "")") }
    }
}

struct HabitDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var editing = false
    @State private var deleting = false

    var body: some View {
        let store = model.store
        if let habit = store.row(Habit.self, id) {
            let today = LondonDay.key(), done = store.rows(HabitCompletion.self).filter { $0.habitId == id }
            let steps = store.rows(HabitStep.self).filter { $0.habitId == id }, checked = HabitLogic.checkedStepIds(store.rows(HabitStepCheck.self), dateKey: today)
            let status = HabitLogic.routineWeekStatus(habit, completions: done, todayKey: today, weekStartKey: LondonDay.monday(of: today))
            List {
                Section {
                    HabitRow(schedule: .init(habit: habit, scheduledToday: true, completedToday: HabitLogic.isCompletionMet(habit, done.first { $0.completedOn == today }), isExtraCompletion: false), day: today).environment(\.isEnabled, true)
                    Text(HabitLogic.weekStatusLabel(status)).font(.subheadline).foregroundStyle(Theme.secondary)
                    if HabitLogic.missedLastTwo(habit, completions: done, todayKey: today) { Label("Missed the last two. Today is the one to do.", systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(Theme.warning) }
                    if !habit.details.isEmpty { Text(habit.details).font(.subheadline) }
                }
                if !steps.isEmpty {
                    let split = HabitLogic.splitSteps(steps)
                    Section("Steps today") {
                        ForEach(split.core + split.bonus) { step in
                            HStack(spacing: 0) { Tick(step.title, done: checked.contains(step.id)) { store.setHabitStep(step, on: today, checked: !checked.contains(step.id)) }; RowText(step.title, split.bonus.contains(step) ? "Bonus" : nil) }
                        }
                    }
                }
                Section("Last 12 weeks") { Heatmap(habit: habit, done: done) }
                Button("Delete habit", role: .destructive) { deleting = true }
            }
            .studyList().navigationTitle(habit.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Edit") { editing = true } }
            .sheet(isPresented: $editing) { HabitEditor(habit: habit) }
            .confirmationDialog("Delete \(habit.name)?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete habit and its history", role: .destructive) { store.delete(Habit.self, id, summary: "Delete \(habit.name)"); dismiss() }
            } message: { Text("Pausing it in Edit keeps the history.") }
        } else { EmptyNote("This habit has gone", "repeat", "It may have been deleted on another device.") }
    }
}

/// Twelve weeks, one column a week, Monday at the top.
private struct Heatmap: View {
    let habit: Habit, done: [HabitCompletion]
    var body: some View {
        let monday = LondonDay.monday(of: LondonDay.key()), today = LondonDay.key()
        let days = Dictionary(done.map { ($0.completedOn, $0) }, uniquingKeysWith: { $1 }), met = done.count { $0.completedOn > LondonDay.shift(monday, -78) && HabitLogic.isCompletionMet(habit, $0) }
        HStack(spacing: 4) {
            ForEach(-11...0, id: \.self) { week in
                VStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { d in
                        let key = LondonDay.shift(monday, week * 7 + d), status = days[key].flatMap { HabitLogic.heatmapStatus(habit, $0) }
                        RoundedRectangle(cornerRadius: 4).fill(key > today ? .clear : status == .met ? Theme.hex(habit.colour) : status == .partial ? Theme.hex(habit.colour).opacity(0.4) : Theme.well).aspectRatio(1, contentMode: .fit)
                            .overlay { if status == .met { Circle().fill(.white).padding(4) } else if status == .partial { Circle().stroke(Theme.hex(habit.colour), lineWidth: 1.5).padding(4) } }
                    }
                }
            }
        }
        .accessibilityElement().accessibilityLabel("Done on \(met) days in the last 12 weeks").accessibilityValue("This week: " + (0..<7).map { LondonDay.shift(monday, $0) }.filter { $0 <= today }.map { "\(CaptureLogic.shortDayLabel($0)) \(days[$0].flatMap { HabitLogic.heatmapStatus(habit, $0) }.map { $0 == .met ? "done" : "partly done" } ?? "not done")" }.joined(separator: ", "))
    }
}

struct HabitEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var habit: Habit
    @State private var steps: [HabitStep] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $habit.name)
                    TextField("Icon", text: $habit.icon).onChange(of: habit.icon) { if let last = habit.icon.last { habit.icon = String(last) } }
                    TextField("Notes", text: $habit.details, axis: .vertical)
                }
                Section("How often") {
                    Picker("Repeats", selection: $habit.frequencyType) { Text("Every day").tag("daily"); Text("Certain days").tag("specific_days"); Text("Times a week").tag("times_per_week") }
                    if habit.frequencyType == "specific_days" {
                        ForEach(Array(["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"].enumerated()), id: \.offset) { i, name in
                            Toggle(name, isOn: Binding { habit.daysOfWeek?.contains(i + 1) ?? false } set: { on in habit.daysOfWeek = ((habit.daysOfWeek ?? []).filter { $0 != i + 1 } + (on ? [i + 1] : [])).sorted() })
                        }
                    }
                    if habit.frequencyType == "times_per_week" { Stepper("\(habit.weeklyTarget ?? 3) times a week", value: Binding { habit.weeklyTarget ?? 3 } set: { habit.weeklyTarget = $0 }, in: 1...7) }
                }
                Section("Amount") {
                    Toggle("Count an amount", isOn: $habit.isQuantifiable)
                    if habit.isQuantifiable {
                        LabeledContent("Target") { TextField("Not set", value: $habit.targetValue, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).accessibilityLabel("Target") }
                        TextField("Unit, such as pages", text: Binding { habit.unit ?? "" } set: { habit.unit = $0 })
                    }
                }
                Section {
                    ForEach($steps) { $step in
                        HStack { TextField("Step", text: $step.title); Toggle("Core", isOn: $step.isCore).fixedSize().font(.caption) }
                    }
                    .onDelete { steps.remove(atOffsets: $0) }.onMove { steps.move(fromOffsets: $0, toOffset: $1) }
                    Button("Add a step", systemImage: "plus") { steps.append(HabitStep(habitId: habit.id, isCore: true)) }
                } header: { Text("Steps") } footer: { Text("Ticking every core step finishes the day. The rest are a bonus.") }
                Toggle("Active", isOn: $habit.isActive)
            }
            .navigationTitle(model.store.row(Habit.self, habit.id) == nil ? "New habit" : "Edit habit").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(habit.name.trimmingCharacters(in: .whitespaces).isEmpty || (habit.frequencyType == "specific_days" && (habit.daysOfWeek ?? []).isEmpty) || (habit.isQuantifiable && (habit.targetValue ?? 0) <= 0)) }
            }
            .onAppear { steps = model.store.rows(HabitStep.self).filter { $0.habitId == habit.id }.sorted { $0.sortOrder < $1.sortOrder } }
        }
    }
    private func save() {
        if habit.frequencyType == "times_per_week" { habit.weeklyTarget = habit.weeklyTarget ?? 3 } else { habit.weeklyTarget = nil }
        if habit.frequencyType != "specific_days" { habit.daysOfWeek = nil }
        if !habit.isQuantifiable { habit.targetValue = nil; habit.unit = nil }
        model.store.saveHabit(habit, steps: steps); dismiss()
    }
}

private struct RoutineSetup: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var core = "Out of bed\nBreakfast"
    @State private var bonus = HabitLogic.suggestedBonusSteps.joined(separator: "\n")
    @State private var target = HabitLogic.defaultRoutineTarget

    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("One step a line", text: $core, axis: .vertical).lineLimit(3...8) } header: { Text("Core steps") } footer: { Text("Finishing these makes the day count. Two or three is plenty.") }
                Section("Bonus steps") { TextField("One step a line", text: $bonus, axis: .vertical).lineLimit(3...8) }
                Stepper("\(target) days a week", value: $target, in: 1...7)
            }
            .navigationTitle("Morning routine").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Create") { model.store.createMorningRoutine(weeklyTarget: target, core: core.components(separatedBy: .newlines), bonus: bonus.components(separatedBy: .newlines)); dismiss() }.disabled(core.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
            }
        }
    }
}

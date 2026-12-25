import SwiftUI
import StudyKit

/// What now? One list in the order Will needs it.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @State private var keep: Set<String> = []

    var body: some View {
        TimelineView(.everyMinute) { clock in list(TodayPlan(model.store, keep: keep, now: clock.date), clock.date) }
            .navigationTitle("Today")
    }

    private func list(_ plan: TodayPlan, _ now: Date) -> some View {
        let store = model.store, today = LondonDay.key(now)
        return List {
            SyncNote()
            Section {
                if let next = plan.next { NextSessionCard(session: next, isNow: plan.isNow, now: now) } else if store.timetableFetchedAt != nil { Text("No more sessions in your timetable.").foregroundStyle(Theme.secondary) }
                else { Text(model.siteProblem == nil ? "Loading your timetable…" : "Your timetable hasn't loaded yet. Pull down to try again.").foregroundStyle(Theme.secondary) }
                if let tip = plan.suggestion {
                    NavigationLink(value: tip.route) { Label { RowText(tip.title, tip.reason) } icon: { Image(systemName: tip.symbol).foregroundStyle(Theme.accent) } }.accessibilityHint("Suggested next")
                }
                TimerRow()
            }
            if let routine = plan.habits.first(where: { !steps($0.habit).isEmpty }), !HabitLogic.isPastCutoff(now), !routine.completedToday || keep.contains(routine.id) { MorningSection(habit: routine.habit, day: today) { keep.insert(routine.id) } }
            if !plan.todos.isEmpty || !plan.captured.isEmpty || !plan.work.isEmpty || !plan.followUps.isEmpty {
                Section("Due") {
                    ForEach(plan.work, id: \.key) { WorkRow(item: $0) }
                    ForEach(plan.todos) { item in TodoRow(todo: item.todo) { keep.insert($0) } }
                    ForEach(plan.captured) { task in
                        HStack(spacing: 0) {
                            Tick("Finish \(task.title)", done: task.completedAt != nil) { keep.insert(task.id); store.setEducationTaskDone(task, task.completedAt == nil) }
                            RowText(task.title, "Captured study task", struck: task.completedAt != nil)
                        }
                    }
                    ForEach(plan.followUps) { FollowUpRow(followUp: $0) }
                }
            } else { Section("Due") { Text(store.lastSynced == nil ? "Loading…" : "Nothing is due today.").foregroundStyle(Theme.secondary) } }
            let habits = plan.habits.filter { steps($0.habit).isEmpty || HabitLogic.isPastCutoff(now) }
            if !habits.isEmpty { Section("Habits") { ForEach(habits) { HabitRow(schedule: $0, day: today) } } }
            Section(plan.agendaDay == today ? "Rest of today" : "Tomorrow") {
                if store.calendarEvents(AppModel.agendaRange()) == nil { Text(model.siteProblem == nil ? "Loading your calendar…" : "Your calendar hasn't loaded yet, so this may be incomplete.").font(.subheadline).foregroundStyle(Theme.warning) }
                else if plan.agenda.isEmpty { Text("Nothing planned.").foregroundStyle(Theme.secondary) }
                ForEach(plan.agenda) { AgendaRow(item: $0) }
            }
            VStack(alignment: .leading, spacing: 2) { Age("Timetable", store.timetableFetchedAt); Age("Everything else", store.lastSynced) }.listRowBackground(Color.clear)
        }
        .studyList().syncsOnPull(model)
    }
    private func steps(_ habit: Habit) -> [HabitStep] { model.store.rows(HabitStep.self).filter { $0.habitId == habit.id } }
}

/// Where next, when, and whether prep is handed in.
struct NextSessionCard: View {
    let session: SessionWithPrep, isNow: Bool, now: Date

    var body: some View {
        NavigationLink(value: Route.session(session.uid)) {
            VStack(alignment: .leading, spacing: 8) {
                Text(isNow ? "Now" : when).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                Text(session.moduleName).font(.title2.bold())
                Text("\(session.type) · \(SessionLogic.formatTime(start: session.start, end: session.end))").foregroundStyle(Theme.secondary)
                if let room = session.location { Label(room, systemImage: "mappin.and.ellipse").font(.headline) }
                PrepTags(session: session)
            }
            .padding(.vertical, 6).accessibilityElement(children: .combine)
        }
    }
    private var when: String {
        guard let start = Instant.parse(session.start) else { return "Next" }
        let days = LondonDay.days(from: LondonDay.key(now), to: LondonDay.key(start)), minutes = Int(start.timeIntervalSince(now) / 60) + 1
        if days == 0 { return minutes < 60 ? "Next, in \(minutes) min" : "Next, in \(minutes / 60) h \(minutes % 60) min" }
        return days == 1 ? "Next, tomorrow" : "Next, \(SessionLogic.formatDay(session.start))"
    }
}

/// Prep and follow-up in words.
struct PrepTags: View {
    let session: SessionWithPrep
    var body: some View {
        FlowRow {
            switch session.status {
            case .green: Tag("Prep done", "checkmark", Theme.named("mint"))
            case .amber: Tag("Prep not handed in", "book", Theme.named("amber"))
            case .red: Tag("No prep added", "book.closed", Theme.secondary)
            }
            switch session.postStatus {
            case .amber, .red: Tag("Follow-up to do", "arrow.uturn.backward", Theme.named("amber"))
            case .green: Tag("Follow-up done", "checkmark", Theme.named("mint"))
            case .pending: EmptyView()
            }
        }
    }
}

private struct MorningSection: View {
    @Environment(AppModel.self) private var model
    let habit: Habit, day: String, onTick: () -> Void

    var body: some View {
        let store = model.store, split = HabitLogic.splitSteps(store.rows(HabitStep.self).filter { $0.habitId == habit.id })
        let checked = HabitLogic.checkedStepIds(store.rows(HabitStepCheck.self), dateKey: day)
        Section("\(habit.icon) \(habit.name)") {
            ForEach(split.core + split.bonus) { step in
                HStack(spacing: 0) {
                    Tick(step.title, done: checked.contains(step.id)) { onTick(); store.setHabitStep(step, on: day, checked: !checked.contains(step.id)) }
                    RowText(step.title, split.bonus.contains(step) ? "Bonus" : nil, struck: checked.contains(step.id))
                }
            }
        }
    }
}

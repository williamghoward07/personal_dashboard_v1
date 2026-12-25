import Foundation

extension StudyStore {
    /// Logs or clears a habit for a day. `value` is for habits with a target.
    public func setHabit(_ habit: Habit, on day: String, done: Bool, value: Double? = nil) {
        let existing = rows(HabitCompletion.self).first { $0.habitId == habit.id && $0.completedOn == day }
        if !done {
            guard let existing else { return }
            enqueue(PendingWrite(summary: "Undo \(habit.name)", write: .delete(table: HabitCompletion.table, match: ["habit_id": habit.id, "completed_on": day]),
                                 effects: [.remove(table: HabitCompletion.table, id: existing.id)]))
        } else if let existing {
            guard habit.isQuantifiable, existing.value != value else { return }
            update(HabitCompletion.self, existing.id, [.value: JSONValue(value)], summary: "Log \(habit.name)")
        } else {
            insert(HabitCompletion(completedOn: day, habitId: habit.id, value: value), onConflict: "habit_id,completed_on", merge: true, summary: "Log \(habit.name)")
        }
    }

    /// Ticks a step. Ticking every core step logs the day; unticking a core step clears it (RPC set_habit_step_check, mirrored here).
    public func setHabitStep(_ step: HabitStep, on day: String, checked: Bool) {
        let steps = rows(HabitStep.self).filter { $0.habitId == step.habitId }
        let checks = rows(HabitStepCheck.self).filter { $0.habitId == step.habitId && $0.checkedOn == day }
        let core = steps.contains(where: \.isCore) ? steps.filter(\.isCore) : steps
        var ticked = Set(checks.map(\.stepId)), effects: [LocalEffect] = []
        if checked, !ticked.contains(step.id) {
            let check = HabitStepCheck(checkedOn: day, habitId: step.habitId, stepId: step.id, createdAt: Instant.now())
            effects.append(.put(table: HabitStepCheck.table, id: check.id, row: (try? JSONValue(encoding: check)) ?? .null)); ticked.insert(step.id)
        } else if !checked {
            effects += checks.filter { $0.stepId == step.id }.map { .remove(table: HabitStepCheck.table, id: $0.id) }; ticked.remove(step.id)
        }
        let done = rows(HabitCompletion.self).filter { $0.habitId == step.habitId && $0.completedOn == day }
        if !core.isEmpty, core.allSatisfy({ ticked.contains($0.id) }) {
            if done.isEmpty {
                let completion = HabitCompletion(completedOn: day, habitId: step.habitId, createdAt: Instant.now())
                effects.append(.put(table: HabitCompletion.table, id: completion.id, row: (try? JSONValue(encoding: completion)) ?? .null))
            }
        } else if !checked, core.contains(where: { $0.id == step.id }) {
            effects += done.map { .remove(table: HabitCompletion.table, id: $0.id) }
        }
        enqueue(PendingWrite(summary: "\(checked ? "Tick" : "Untick") “\(step.title)”",
                             write: .rpc(name: "set_habit_step_check", arguments: ["p_step": .string(step.id), "p_day": .string(day), "p_checked": .bool(checked)]), effects: effects))
    }

    /// Adds or updates a habit and replaces its steps. Steps keep their ids, so past ticks survive an edit.
    @discardableResult
    public func saveHabit(_ habit: Habit, steps: [HabitStep]? = nil) -> Habit {
        var saved = habit
        if row(Habit.self, habit.id) == nil {
            saved.sortOrder = nextOrder(rows(Habit.self).map(\.sortOrder))
            saved = insert(saved, summary: "Add habit “\(habit.name)”")
        } else {
            update(Habit.self, habit.id, [
                .name: .string(habit.name), .icon: .string(habit.icon), .details: .string(habit.details), .colour: .string(habit.colour),
                .frequencyType: .string(habit.frequencyType), .daysOfWeek: JSONValue(habit.daysOfWeek), .weeklyTarget: JSONValue(habit.weeklyTarget),
                .isQuantifiable: .bool(habit.isQuantifiable), .targetValue: JSONValue(habit.targetValue), .unit: JSONValue(habit.unit), .isActive: .bool(habit.isActive),
            ], summary: "Edit habit “\(habit.name)”")
        }
        guard let steps else { return saved }
        let old = rows(HabitStep.self).filter { $0.habitId == saved.id }
        for gone in old where !steps.contains(where: { $0.id == gone.id }) { delete(HabitStep.self, gone.id, summary: "Remove step “\(gone.title)”") }
        for (i, step) in steps.filter({ !$0.title.trimmed.isEmpty }).enumerated() {
            let title = step.title.trimmed
            if let before = old.first(where: { $0.id == step.id }) {
                if before.title != title || before.isCore != step.isCore || before.sortOrder != i {
                    update(HabitStep.self, step.id, [.title: .string(title), .isCore: .bool(step.isCore), .sortOrder: .init(i)], summary: "Edit step “\(title)”")
                }
            } else { insert(HabitStep(id: step.id, habitId: saved.id, isCore: step.isCore, sortOrder: i, title: title), summary: "Add step “\(title)”") }
        }
        return saved
    }

    @discardableResult
    public func createMorningRoutine(name: String = "Morning routine", weeklyTarget: Int = 4, core: [String], bonus: [String]) -> Habit {
        let habit = Habit(colour: "#9085e9", details: "Core steps make the day count; bonus steps are extra.", frequencyType: "times_per_week", icon: "🌅",
                          isActive: true, name: name.trimmed.isEmpty ? "Morning routine" : name.trimmed, weeklyTarget: weeklyTarget, widget: "habits")
        return saveHabit(habit, steps: core.map { HabitStep(habitId: habit.id, isCore: true, title: $0) } + bonus.map { HabitStep(habitId: habit.id, isCore: false, title: $0) })
    }
}

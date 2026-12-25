import SwiftUI
import StudyKit

typealias WorkItem = WorkLogic.WorkItem

extension WorkItem {
    /// Where tapping it goes. Work with nothing of its own to show opens the work list.
    var route: Route { session.map { .session($0.uid) } ?? .work(key) }
}

/// One piece of work: what, which module, when, and how sure the date is.
struct WorkRow: View {
    @Environment(AppModel.self) private var model
    let item: WorkItem

    var body: some View {
        NavigationLink(value: item.route) {
            VStack(alignment: .leading, spacing: 5) {
                RowText(item.title, [item.moduleCode, item.source == .prep ? "Lecture prep" : item.category.label].compactMap { $0 }.joined(separator: " · "), struck: item.done)
                FlowRow {
                    if let due = TodoLogic.formatDue(dueDate: item.dueOn, dueTime: Instant.parse(item.dueAt).map(LondonDay.time), completedAt: item.done ? "" : nil, todayKey: LondonDay.key()) {
                        Tag(due.label, due.overdue ? "exclamationmark.circle" : "clock", due.overdue ? Theme.danger : Theme.secondary)
                    }
                    if item.ai?.status == "suggested" { Tag("Check this date", "questionmark.circle", Theme.named("amber")) }
                    if item.bbStatus == "submitted" { Tag("Submitted", "checkmark", Theme.named("mint")) }
                    if item.bbStatus == "graded" { Tag("Graded", "checkmark.seal", Theme.named("mint")) }
                }
            }
        }
        .swipeActions(edge: .leading) {
            if let done = item.setDone(in: model.store) { Button(item.done ? "Reopen" : "Finish", systemImage: "checkmark") { done(!item.done); if !item.done { model.say("Finished “\(item.title)”") { done(false) } } }.tint(Theme.accent) }
        }
    }
}

extension WorkItem {
    /// How to mark it done here, or nil when that isn't this app's to say.
    @MainActor func setDone(in store: StudyStore) -> ((Bool) -> Void)? {
        if let session, source == .prep { return { store.setPrepDone(session.ref, $0) } }
        if let id = assignmentId { return bbStatus == "submitted" || bbStatus == "graded" ? nil : { store.setAssignmentDone(id, $0) } }
        if let id = keyDateId { return { store.setKeyDateDone(id, $0) } }
        return nil
    }
}
extension SessionWithPrep {
    var ref: StudyStore.SessionRef { .init(uid: uid, moduleCode: moduleCode, title: title, start: start) }
}

/// One thing on a day.
struct AgendaRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var size
    let item: CalendarLogic.DayItem

    var body: some View {
        switch item {
        case .session(let s): NavigationLink(value: Route.session(s.uid)) { row(time(s.start, s.end), s.title, model.store.session(s.uid).map { [$0.type, $0.location].compactMap { $0 }.joined(separator: " · ") }, "graduationcap", "blue", model.store.session(s.uid)) }
        case .calendar(let e): NavigationLink(value: Route.event(e.id)) { row(e.start.map { time($0, e.end) } ?? "All day", e.title, nil, "calendar", "teal") }
        case .routine(let r): row(time(r.startAt, nil), r.routineName, "Routine · \(r.durationMinutes) min", "repeat", "purple")
        case .deadline(let d): NavigationLink(value: Route.work(d.id)) { row("Due", d.title, nil, "doc.text", "orange") }
        case .task(let t): NavigationLink(value: Route.courseworkTask(t.id)) { row("Due", t.title ?? "Coursework", nil, "doc.text", "orange") }
        case .activity(let a): row("", item.title, a.activityType, "figure.run", "crimson")
        }
    }
    private func time(_ start: String, _ end: String?) -> String { SessionLogic.formatTime(start: start, end: end) }
    private func row(_ when: String, _ title: String, _ detail: String?, _ symbol: String, _ color: String, _ session: SessionWithPrep? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            // At the largest text sizes the words need the width more than the icon does.
            if !size.isAccessibilitySize { Image(systemName: symbol).foregroundStyle(Theme.named(color)).frame(width: 28) }
            VStack(alignment: .leading, spacing: 3) {
                if !when.isEmpty { Text(when).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.secondary) }
                Text(title).font(.body.weight(.medium)).foregroundStyle(Theme.text)
                if let detail, !detail.isEmpty { Text(detail).font(.subheadline).foregroundStyle(Theme.secondary) }
                if let session { PrepTags(session: session) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct FollowUpRow: View {
    @Environment(AppModel.self) private var model
    let followUp: FollowUp

    var body: some View {
        let done = PeopleLogic.isDone(followUp), person = model.store.row(Person.self, followUp.personId)
        HStack(spacing: 0) {
            Tick("Finish: \(followUp.note)", done: done) {
                model.store.setFollowUpDone(followUp, !done)
                if !done { model.say("Finished follow-up") { model.store.setFollowUpDone(followUp, false) } }
            }
            NavigationLink(value: Route.person(followUp.personId)) {
                VStack(alignment: .leading, spacing: 4) {
                    RowText(followUp.note, person?.fullName, struck: done)
                    if let due = TodoLogic.formatDue(dueDate: followUp.dueDate, dueTime: nil, completedAt: done ? "" : nil, todayKey: LondonDay.key()) { Tag(due.label, "clock", due.overdue ? Theme.danger : Theme.secondary) }
                }
            }
        }
    }
}

/// The running focus timer, or nothing. It needs a connection because the server keeps the time.
struct TimerRow: View {
    @Environment(AppModel.self) private var model
    var workspaceId: String?
    @State private var stopping = false

    var body: some View {
        let store = model.store
        if let timer = store.openTimer, workspaceId == nil || timer.workspaceId == workspaceId {
            VStack(alignment: .leading, spacing: 10) {
                Label { RowText(timer.workspaceTitle ?? "Timer", timer.label) } icon: { Image(systemName: timer.state == "running" ? "timer" : "pause.circle").foregroundStyle(Theme.accent) }
                HStack(spacing: 10) {
                    Group {
                        if timer.state == "running", let at = store.timerFetchedAt { Text(at.addingTimeInterval(-Double(timer.runningSeconds)), style: .timer) }
                        else { Text(Duration.seconds(timer.runningSeconds).formatted(.time(pattern: .hourMinuteSecond))) }
                    }.font(.title3.monospacedDigit().weight(.semibold))
                    Spacer()
                    if timer.state == "running" { WorkButton("Pause") { try await store.pauseTimer() }.buttonStyle(.bordered) } else { WorkButton("Resume") { try await store.resumeTimer() }.buttonStyle(.bordered) }
                    Button("Stop") { stopping = true }.buttonStyle(.borderedProminent).tint(Theme.fill)
                }
                if timer.checkinDue { WorkButton("Still working") { try await store.acknowledgeTimer() } }
            }
            .padding(.vertical, 4)
            .sheet(isPresented: $stopping) { StopTimerView(timer: timer).presentationDetents([.medium, .large]) }
        } else if let id = workspaceId {
            WorkButton { let result = try await store.startTimer(id); if result.conflict { throw StudyError.server(status: 409, message: "A timer is already running for \(store.openTimer?.workspaceTitle ?? "another workspace"). Stop it first.") } }
                label: { Label("Start timer", systemImage: "timer") }
        }
    }
}

private struct StopTimerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let timer: TimerSession
    @State private var note = ""
    @State private var earlier = false
    @State private var end = Date()
    @State private var discarding = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("What did you do? (optional)", text: $note, axis: .vertical)
                Toggle("I stopped earlier", isOn: $earlier)
                if earlier { DatePicker("Stopped at", selection: $end, in: (Instant.parse(timer.startedAt) ?? .distantPast)...Date()) }
                WorkButton("Stop and save") { try await model.store.stopTimer(trimTo: earlier ? end : nil, note: note); dismiss() }
                Button("Discard this session", role: .destructive) { discarding = true }
            }
            .navigationTitle("Stop timer").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { dismiss() } }
            .confirmationDialog("Discard this session?", isPresented: $discarding, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { Task { try? await model.store.discardTimer(); dismiss() } }
            } message: { Text("Its time won't count.") }
        }
    }
}

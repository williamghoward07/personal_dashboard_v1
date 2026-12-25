import Foundation
import StudyKit
import WidgetKit

/// Joins the screens share. All of it comes from this phone, so it works offline.
extension StudyStore {
    var corpus: SearchCorpus {
        SearchCorpus(people: rows(Person.self), courseworkTasks: rows(CourseworkTask.self), todos: rows(Todo.self), transactions: rows(MoneyTransaction.self),
                     habits: rows(Habit.self), prompts: rows(Prompt.self), perplexityLinks: rows(PerplexityLink.self))
    }

    /// The timetable as last fetched, with prep worked out from local rows so a tick shows at once.
    func sessions(now: Date = Date()) -> [SessionWithPrep] {
        SessionLogic.withPrep(timetable, links: rows(WorkspaceLink.self), states: rows(LectureSession.self), tasks: rows(SessionTask.self), workspaces: rows(Workspace.self), now: now)
    }
    var timetable: [TimetableSession] { (try? reply("timetable")?.value["sessions"].decode([TimetableSession].self)) ?? [] }
    var timetableFetchedAt: Date? { reply("timetable")?.fetchedAt }

    /// Everything there is to hand in: Blackboard, dates found in it, tests and lecture prep.
    func work(now: Date = Date()) -> [WorkItem] {
        WorkLogic.items(courses: rows(BbCourse.self), assignments: rows(BbAssignment.self), keyDates: rows(BbKeyDate.self), contents: rows(BbContent.self), announcements: rows(BbAnnouncement.self),
                        sessions: timetable, links: rows(WorkspaceLink.self), states: rows(LectureSession.self), tasks: rows(SessionTask.self), workspaces: rows(Workspace.self), now: now)
    }

    /// A timetable session or a tracked Google event, by its uid.
    func session(_ uid: String, now: Date = Date()) -> SessionWithPrep? {
        if let found = sessions(now: now).first(where: { $0.uid == uid }) { return found }
        guard SessionLogic.isCalendarEventUid(uid) else { return nil }
        let states = rows(LectureSession.self), tasks = rows(SessionTask.self)
        if let event = knownEvents.first(where: { SessionLogic.calendarEventUid($0.id) == uid }) { return SessionLogic.calendarEventSession(event, states: states, tasks: tasks, now: now) }
        guard let row = states.first(where: { $0.uid == uid }), let start = row.startsAt else { return nil }
        return SessionLogic.calendarEventSession(CalendarEvent(id: String(uid.dropFirst(5)), title: row.title, allDay: false, start: start), states: states, tasks: tasks, now: now)
    }
    /// Events in this fortnight's kept calendar.
    var knownEvents: [CalendarEvent] { calendarEvents(AppModel.agendaRange())?.events ?? [] }

    /// Unarchived workspaces, last opened first.
    var recentWorkspaces: [Workspace] {
        let opened = Dictionary(rows(WorkspaceVisit.self).map { ($0.workspaceId, $0.startedAt) }, uniquingKeysWith: max)
        return rows(Workspace.self).filter { $0.archivedAt == nil }.sorted { (opened[$0.id] ?? "", $0.createdAt) > (opened[$1.id] ?? "", $1.createdAt) }
    }

    /// One day in order, untimed things first.
    func agenda(_ day: String, events: [CalendarEvent], now: Date = Date()) -> [CalendarLogic.DayItem] { agenda(days: [day], events: events, now: now)[day] ?? [] }
    func agenda(days: Set<String>, events: [CalendarEvent], now: Date = Date()) -> [String: [CalendarLogic.DayItem]] {
        let states = rows(LectureSession.self).filter(\.tracked)
        let grouped = CalendarLogic.groupItemsByDate(
            events: events, tasks: rows(CourseworkTask.self), routineInstances: rows(RoutineInstance.self),
            timetable: timetable.map { .init(uid: $0.uid, title: $0.moduleName, start: $0.start, end: $0.end) },
            tracked: { event in states.contains { $0.uid == SessionLogic.calendarEventUid(event.id) } ? .init(uid: SessionLogic.calendarEventUid(event.id), title: event.title, start: event.start, end: event.end) : nil },
            deadlines: work(now: now).filter { !$0.done }.map { .init(id: $0.key, title: $0.title, source: $0.source.rawValue, dueOn: $0.dueOn) })
        return grouped.filter { days.contains($0.key) }
    }
}

extension AppModel {
    /// Leaves the widget and the share sheet what they need.
    func writeSnapshot(now: Date = Date()) {
        guard mode == .live else { return }
        let today = LondonDay.key(now), start = LondonDay.start(today) ?? now
        TodaySnapshot(
            writtenAt: now,
            sessions: store.sessions(now: now).compactMap { s in
                guard let from = Instant.parse(s.start), from >= start, let to = Instant.parse(s.end ?? s.start) else { return nil }
                return .init(uid: s.uid, name: s.moduleName, type: s.type, room: s.location, start: from, end: to, prep: s.prepDone ? nil : SessionLogic.prepLabel(s.status))
            }.sorted { $0.start < $1.start }.prefix(20).map { $0 },
            todos: store.rows(Todo.self).filter { $0.completedAt == nil && $0.dueDate != nil && $0.parentId == nil }.sorted { ($0.dueDate!, $0.createdAt) < ($1.dueDate!, $1.createdAt) }.prefix(20).map { .init(title: $0.title, due: $0.dueDate!) },
            workspaces: store.recentWorkspaces.prefix(12).map { .init(id: $0.id, title: $0.title) }).save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

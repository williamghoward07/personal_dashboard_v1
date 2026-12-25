import SwiftUI
import StudyKit

/// What work is there? The work list first, with everything else in Study one tap away above it.
struct StudyView: View {
    @Environment(AppModel.self) private var model
    @State private var tab = WorkLogic.Tab.upcoming
    @AppStorage("studyModule") private var module = ""
    @State private var limit = 15

    var body: some View {
        let store = model.store, now = Date(), items = store.work(now: now)
        let modules = Set(items.compactMap(\.moduleCode)).sorted(), chosen = modules.contains(module) ? module : ""
        let lists = WorkLogic.lists(items.filter { chosen.isEmpty || $0.moduleCode == chosen }, now: now), shown = lists[tab]
        List {
            SyncNote()
            Places().listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
            Section {
                Picker("Show", selection: $tab) {
                    Text("Upcoming").tag(WorkLogic.Tab.upcoming)
                    Text(lists.pastDue.isEmpty ? "Past due" : "Past due (\(lists.pastDue.count))").tag(WorkLogic.Tab.pastDue)
                    Text("Done").tag(WorkLogic.Tab.completed)
                }
                .pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
            } header: {
                HStack {
                    Text("Work")
                    Spacer()
                    Menu {
                        Picker("Module", selection: $module) { Text("All modules").tag(""); ForEach(modules, id: \.self) { Text($0).tag($0) } }
                    } label: { HStack(spacing: 4) { Text(chosen.isEmpty ? "All modules" : chosen); Image(systemName: "chevron.up.chevron.down").imageScale(.small) }.font(.subheadline).frame(minHeight: 44) }
                }
                .textCase(nil)
            }
            Section {
                if shown.isEmpty { Text(empty).foregroundStyle(Theme.secondary) }
                ForEach(shown.prefix(limit)) { WorkRow(item: $0) }
                if shown.count > limit { Button("Show more (\(shown.count - limit))") { limit += 30 } }
            } footer: { BlackboardAge() }
        }
        .studyList().syncsOnPull(model).navigationTitle("Study")
        .onChange(of: tab) { limit = 15 }
    }
    private var empty: String {
        switch tab {
        case .upcoming: "Nothing coming up. New work appears after a Blackboard sync on your computer."
        case .pastDue: "Nothing is late."
        case .completed: "Finished work is listed here."
        }
    }
}

/// The rest of Study, each with the one number that matters.
private struct Places: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let store = model.store, now = Date(), sessions = store.sessions(now: now)
        let week = SessionLogic.splitByTime(sessions, now: now).upcoming.filter { $0.start < Instant.string(now.addingTimeInterval(7 * 86_400)) }
        let test = TestsLogic.splitTests(TestsLogic.collectTests(sessions, events: store.knownEvents), now: now).upcoming.first
        let unread = store.rows(BbAnnouncement.self).count { $0.readAt == nil && $0.removedAt == nil }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: size.isAccessibilitySize ? 1 : 2), spacing: 10) {
            place("Sessions", week.isEmpty ? "None in 7 days" : "\(week.count) in 7 days", "clock", "blue", .sessions)
            place("Workspaces", store.recentWorkspaces.first { $0.moduleCode == nil }?.title ?? "None yet", "folder", "teal", .workspaces)
            place("Announcements", unread == 0 ? "All read" : "\(unread) new", "megaphone", "orange", .announcements)
            place("Tests", test.map { TestsLogic.countdownLabel(TestsLogic.daysUntil($0, now: now)) } ?? "None coming up", "pencil.and.list.clipboard", "crimson", .tests)
            place("Coursework", "\(store.rows(CourseworkTask.self).count { !["Done", "Submitted"].contains($0.status) }) open", "doc.text", "purple", .coursework)
        }
    }
    private func place(_ title: String, _ detail: String, _ symbol: String, _ color: String, _ route: Route) -> some View {
        Button { model.paths[.study, default: []].append(route) } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).foregroundStyle(Theme.named(color)).frame(width: 24)
                VStack(alignment: .leading, spacing: 2) { Text(title).font(.subheadline.weight(.semibold)).minimumScaleFactor(0.8); Text(detail).font(.caption).foregroundStyle(Theme.secondary) }.lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(12).frame(maxWidth: .infinity, minHeight: 60).background(Theme.card, in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain).accessibilityElement(children: .combine)
    }
}

/// Blackboard only syncs from the browser extension on Will's computer, so its age matters.
struct BlackboardAge: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let status = WorkLogic.syncStatus(model.store.rows(BbSyncRun.self), now: Date())
        VStack(alignment: .leading, spacing: 2) {
            Age("Blackboard", Instant.parse(status.lastOkAt))
            if status.state == .stale { Text("Sync it from your computer to see newer work.") }
            if status.state == .failed { Text("The last sync failed. Try again from your computer.").foregroundStyle(Theme.warning) }
        }
        .font(.footnote).foregroundStyle(Theme.secondary)
    }
}

/// One assignment or dated piece of work, and how sure its date is.
struct WorkDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var changing = false

    var body: some View {
        let store = model.store
        if let item = store.work().first(where: { $0.key == id }) {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title).font(.title2.bold())
                        Text([item.moduleCode, item.courseName, item.category.label].compactMap { $0 }.joined(separator: " · ")).foregroundStyle(Theme.secondary)
                    }
                    if let due = TodoLogic.formatDue(dueDate: item.dueOn, dueTime: Instant.parse(item.dueAt).map(LondonDay.time), completedAt: item.done ? "" : nil, todayKey: LondonDay.key()) { LabeledContent("Due", value: due.label) } else { LabeledContent("Due", value: "No date given") }
                    if let id = item.assignmentId, let grade = store.rows(BbGrade.self).first(where: { $0.assignmentId == id && $0.displayGrade != nil }) { LabeledContent("Grade", value: grade.displayGrade ?? "") }
                    if let status = item.bbStatus, status != "not_submitted" { LabeledContent("Blackboard", value: status.capitalized) }
                }
                if let ai = item.ai {
                    Section {
                        Text("“\(ai.quote)”").italic()
                        if ai.status == "suggested", let date = item.keyDateId {
                            Button("Yes, this date is right", systemImage: "checkmark") { store.confirmKeyDate(date) }
                            Button("Change the date", systemImage: "calendar") { changing = true }
                            Button("Not a real deadline", systemImage: "xmark", role: .destructive) {
                                store.dismissKeyDate(date); dismiss()
                                model.say("Dismissed “\(item.title)”") { store.update(BbKeyDate.self, date, [.status: "suggested"], summary: "Undo dismiss") }
                            }
                        } else { Button("Change the date", systemImage: "calendar") { changing = true } }
                    } header: { Text(ai.status == "suggested" ? "Is this date right?" : "Where the date came from") } footer: { Text("Found by AI in your \(ai.from.rawValue). It is only a suggestion until you confirm it.") }
                }
                if !item.notes.isEmpty { Section("From announcements") { ForEach(item.notes, id: \.keyDateId) { RowText($0.title, "“\($0.quote)”") } } }
                Section {
                    if let set = item.setDone(in: store) { Button(item.done ? "Mark as not done" : "Mark as done", systemImage: item.done ? "arrow.uturn.backward" : "checkmark.circle") { set(!item.done) }.bold() }
                    if let url = item.url ?? item.ai?.sourceUrl { OutsideLink("Open in Blackboard", url) }
                } footer: { if item.assignmentId != nil { Text("This is your own mark. It doesn't submit anything to Blackboard.") } }
            }
            .studyList().navigationTitle("Work").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $changing) { if let date = item.keyDateId { DatePick(day: item.dueOn ?? LondonDay.key()) { store.editKeyDate(date, dueOn: $0) } } }
        } else { EmptyNote("This work has gone", "doc.text", "Blackboard may have removed it.") }
    }
}

struct DatePick: View {
    @Environment(\.dismiss) private var dismiss
    @State var day: String
    let onSave: (String) -> Void
    var body: some View {
        NavigationStack {
            DatePicker("Date", selection: Binding { LondonDay.start(day) ?? Date() } set: { day = LondonDay.key($0) }, displayedComponents: .date)
                .datePickerStyle(.graphical).environment(\.timeZone, LondonDay.zone).padding()
                .navigationTitle("Date").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { onSave(day); dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct SessionsView: View {
    @Environment(AppModel.self) private var model
    @State private var past = false

    var body: some View {
        let store = model.store, split = SessionLogic.splitByTime(store.sessions(), now: Date()), list = past ? Array(split.past.prefix(60)) : Array(split.upcoming.prefix(60))
        let days = Dictionary(grouping: list) { LondonDay.key(of: $0.start) ?? "" }
        List {
            SyncNote()
            Picker("Show", selection: $past) { Text("Coming up").tag(false); Text("Past").tag(true) }.pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            if list.isEmpty { EmptyNote(store.timetableFetchedAt == nil ? "Timetable not loaded" : "No sessions", "clock", store.timetableFetchedAt == nil ? "It comes through the dashboard website. Pull down to try again." : "Your timetable has nothing here.") }
            ForEach(days.keys.sorted { past ? $0 > $1 : $0 < $1 }, id: \.self) { day in
                Section(DayName.text(day)) { ForEach(days[day] ?? []) { SessionRow(session: $0) } }
            }
            Section { Age("Timetable", store.timetableFetchedAt).listRowBackground(Color.clear) }
        }
        .studyList().syncsOnPull(model).navigationTitle("Sessions").navigationBarTitleDisplayMode(.inline)
    }
}

enum DayName {
    static func text(_ day: String) -> String {
        switch LondonDay.days(from: LondonDay.key(), to: day) { case 0: "Today"; case 1: "Tomorrow"; case -1: "Yesterday"; default: CaptureLogic.shortDayLabel(day) }
    }
}

struct SessionRow: View {
    let session: SessionWithPrep
    var body: some View {
        NavigationLink(value: Route.session(session.uid)) {
            VStack(alignment: .leading, spacing: 5) {
                RowText(session.moduleName, [SessionLogic.formatTime(start: session.start, end: session.end), session.type, session.location].compactMap { $0 }.joined(separator: " · "))
                PrepTags(session: session)
            }
        }
    }
}

struct TestsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let store = model.store, now = Date(), split = TestsLogic.splitTests(TestsLogic.collectTests(store.sessions(now: now), events: store.knownEvents), now: now)
        List {
            if split.upcoming.isEmpty, split.past.isEmpty { EmptyNote("No tests found", "pencil.and.list.clipboard", "Tests come from your timetable, and from calendar events with “test” or “exam” in the title in the next two weeks.") }
            if !split.upcoming.isEmpty { Section("Coming up") { ForEach(split.upcoming) { row($0, TestsLogic.countdownLabel(TestsLogic.daysUntil($0, now: now))) } } }
            if !split.past.isEmpty { Section("Past") { ForEach(split.past) { row($0, nil) } } }
        }
        .studyList().syncsOnPull(model).navigationTitle("Tests").navigationBarTitleDisplayMode(.inline)
    }
    private func row(_ t: TestEntry, _ countdown: String?) -> some View {
        NavigationLink(value: Route.session(t.id)) {
            VStack(alignment: .leading, spacing: 5) {
                RowText(t.title, [t.moduleCode, t.allDay ? CaptureLogic.shortDayLabel(String(t.start.prefix(10))) : "\(SessionLogic.formatDay(t.start)), \(SessionLogic.formatTime(start: t.start, end: t.end))", t.location].compactMap { $0 }.joined(separator: " · "))
                if let countdown { Tag(countdown, "clock", Theme.named("crimson")) }
            }
        }
    }
}

struct AnnouncementsView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let store = model.store, courses = Dictionary(uniqueKeysWithValues: store.rows(BbCourse.self).map { ($0.id, $0) })
        let all = store.rows(BbAnnouncement.self).filter { $0.removedAt == nil }.sorted { ($0.postedAt ?? $0.firstSeenAt) > ($1.postedAt ?? $1.firstSeenAt) }
        List {
            if all.isEmpty { EmptyNote("No announcements", "megaphone", "They arrive with a Blackboard sync from your computer.") }
            ForEach(all) { a in
                NavigationLink(value: Route.announcement(a.id)) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Circle().fill(a.readAt == nil ? Theme.warning : .clear).frame(width: 8, height: 8).accessibilityLabel(a.readAt == nil ? "Unread" : "")
                        RowText(a.title, [courses[a.courseId]?.moduleCode ?? courses[a.courseId]?.name, a.postedAt.map(SessionLogic.formatDay)].compactMap { $0 }.joined(separator: " · ")).fontWeight(a.readAt == nil ? .semibold : .regular)
                    }
                }
            }
            Section { BlackboardAge().listRowBackground(Color.clear) }
        }
        .studyList().syncsOnPull(model).navigationTitle("Announcements").navigationBarTitleDisplayMode(.inline)
        .toolbar { if all.contains(where: { $0.readAt == nil }) { Button("Read all") { all.forEach { store.markAnnouncementRead($0.id) } } } }
    }
}

struct AnnouncementDetail: View {
    @Environment(AppModel.self) private var model
    let id: String
    var body: some View {
        if let a = model.store.row(BbAnnouncement.self, id) {
            List {
                Section {
                    Text(a.title).font(.title2.bold())
                    Text([model.store.row(BbCourse.self, a.courseId)?.name, a.postedAt.map(SessionLogic.formatDay)].compactMap { $0 }.joined(separator: " · ")).foregroundStyle(Theme.secondary)
                    Text(a.bodyText ?? "This announcement has no text.").textSelection(.enabled)
                }
                Section {
                    Button("Make a todo from this", systemImage: "checkmark.circle") { model.sheet = .capture(a.title) }
                    if let url = a.url { OutsideLink("Open in Blackboard", url) }
                }
            }
            .studyList().navigationTitle("Announcement").navigationBarTitleDisplayMode(.inline).onAppear { model.store.markAnnouncementRead(id) }
        } else { EmptyNote("This announcement has gone", "megaphone", "Blackboard may have removed it.") }
    }
}

import Foundation
import Testing
@testable import StudyKit

/// Every action runs against the Demo account. What the app shows at once must be what the server ends up with.
@MainActor struct ActionTests {
    let remote = DemoRemote()
    let store: StudyStore
    init() async { store = StudyStore(remote: remote, storageDirectory: nil); await store.refresh() }

    /// Sends everything, then compares each table with the pretend server's.
    func settle(_ location: SourceLocation = #_sourceLocation) async {
        await store.flush()
        #expect(store.pending.isEmpty && store.refused.isEmpty, "\(store.refused.map(\.summary)) \(store.refused.map(\.error))", sourceLocation: location)
        for type in allStudyRowTypes { await same(type, location) }
    }
    private func same<T: StudyRow>(_ type: T.Type, _ location: SourceLocation) async {
        let sent = ((try? await remote.rows(table: T.table, columns: "*", orderedBy: "")) ?? []).compactMap { try? $0.decode(T.self) }
        // Ids and creation times the server sets itself may differ for rows matched on another key.
        func shape(_ row: T) -> JSONValue {
            var f = ((try? JSONValue(encoding: row))?.object ?? [:]).filter { !$0.value.isNull }
            f["created_at"] = nil
            if [LectureSession.table, HabitStepCheck.table, HabitCompletion.table, UserSettingsRow.table].contains(T.table) { f["id"] = nil; f["user_id"] = nil }
            return .object(f)
        }
        let mine = Set(store.rows(type).map(shape)), theirs = Set(sent.map(shape))
        #expect(mine == theirs, "\(T.table): only here \(mine.subtracting(theirs)), only there \(theirs.subtracting(mine))", sourceLocation: location)
    }

    @Test func theDemoAccountFillsEveryTableAndReads() async throws {
        #expect(store.sync == .idle && store.lastSynced != nil)
        let empty = allStudyRowTypes.filter { store.count($0) == 0 }.map { $0.table }.sorted()
        #expect(empty == ["bb_content_ai", "routine_instances", "starling_hidden_spaces", "starling_space_snapshots", "time_sessions"])
        // Nothing real: every address is a reserved example domain.
        for link in store.rows(WorkspaceLink.self) { #expect(link.url.hasPrefix("https://example.com/")) }
    }

    @Test func todos() async throws {
        let todo = try #require(store.addTodo("  Post the parcel ", notes: " ", dueTime: "09:00"))
        #expect(todo.title == "Post the parcel" && todo.notes == nil && todo.dueTime == nil)
        #expect(store.addTodo("  ") == nil)
        store.setTodoDone(todo.id, true); #expect(store.row(Todo.self, todo.id)?.completedAt != nil)
        store.editTodo(todo.id, [.title: "Post both parcels", .starred: false])
        store.addTodoList("Errands", color: "blue")
        store.deleteTodo("demo-d4")   // takes its subtasks and source link with it
        #expect(!store.rows(Todo.self).contains { $0.parentId == "demo-d4" } && store.rows(WorkspaceLinkTodo.self).isEmpty)
        await settle()
    }

    @Test func todoChangesGoToMicrosoftToDoWithOnlyTheFieldsItHas() async throws {
        let fake = FakeRemote(); let store = StudyStore(remote: fake, storageDirectory: nil)
        let todo = try #require(store.addTodo("Call"))
        store.editTodo(todo.id, [.starred: true, .workspaceId: "w"])
        store.editTodo(todo.id, [.workspaceId: "v"])
        store.editTodo(todo.id, [.title: "Call"])   // no change, nothing to send
        let pushes = store.pending.compactMap { if case .site(StudyStore.todoPushPath, let body) = $0.write { body } else { nil } }
        #expect(pushes == [["todo_id": .string(todo.id), "action": "create"], ["todo_id": .string(todo.id), "action": "update", "changes": ["starred": true]]])
    }

    @Test func aPullWaitsWhileAChangeHasNotReachedToDo() async throws {
        let fake = FakeRemote(); let store = StudyStore(remote: fake, storageDirectory: nil)
        fake.siteDown = true
        store.addTodo("Call"); await store.flush()
        #expect(store.holdsTodoPull)
        let pull = await store.pullTodos()
        #expect(pull.state == "held")
    }

    /// The add may have reached the server even though its reply was lost, so the delete is always sent.
    @Test func aTodoAddedAndDeletedOfflineLeavesNothingBehind() async throws {
        await remote.setOffline(true)
        let todo = try #require(store.addTodo("Never mind")); store.addTodo("A step", parentId: todo.id); await store.flush()
        store.deleteTodo(todo.id)
        #expect(store.row(Todo.self, todo.id) == nil)
        await remote.setOffline(false); await store.refresh()
        #expect(store.pending.isEmpty && store.refused.isEmpty)
        #expect(store.row(Todo.self, todo.id) == nil && !store.rows(Todo.self).contains { $0.parentId == todo.id })
    }

    @Test func undoingADeleteBringsBackEverythingThatWentWithIt() async throws {
        let todo = try #require(store.addTodo("Read")), step = try #require(store.addTodo("Page 1", parentId: todo.id)), link = try #require(store.rows(WorkspaceLink.self).first)
        store.linkTodo(todo.id, toSource: link.id)
        store.restoreTodo(store.deleteTodo(todo.id))
        let place = try #require(store.rows(Place.self).first), talks = store.rows(Interaction.self).filter { $0.placeId == place.id }.map(\.id)
        #expect(!talks.isEmpty)
        store.restore(store.delete(Place.self, place.id, summary: "Delete"))
        await store.flush(); await store.refresh()
        #expect(store.refused.isEmpty, "\(store.refused.map(\.error))")
        #expect(store.row(Todo.self, step.id)?.parentId == todo.id)
        #expect(store.rows(WorkspaceLinkTodo.self).contains { $0.todoId == todo.id && $0.workspaceLinkId == link.id })
        #expect(store.rows(Interaction.self).filter { $0.placeId == place.id }.map(\.id).sorted() == talks.sorted())
    }

    @Test func habitsAndSteps() async throws {
        let today = LondonDay.key(), read = try #require(store.row(Habit.self, "demo-h2"))
        store.setHabit(read, on: today, done: true, value: 12); store.setHabit(read, on: today, done: true, value: 25)
        #expect(store.rows(HabitCompletion.self).filter { $0.habitId == read.id && $0.completedOn == today }.map(\.value) == [25])
        let steps = store.rows(HabitStep.self).sorted { $0.sortOrder < $1.sortOrder }
        func logged() -> Bool { store.rows(HabitCompletion.self).contains { $0.habitId == "demo-h1" && $0.completedOn == today } }
        store.setHabitStep(steps[1], on: today, checked: true); #expect(logged())        // both core steps
        store.setHabitStep(steps[2], on: today, checked: true); store.setHabitStep(steps[2], on: today, checked: false); #expect(logged())   // a bonus step changes nothing
        await settle()
        store.setHabitStep(steps[0], on: today, checked: false); #expect(!logged())
        store.setHabit(read, on: today, done: false)
        await settle()
        let morning = store.createMorningRoutine(core: ["Up", " "], bonus: ["Stretch"])
        #expect(store.rows(HabitStep.self).filter { $0.habitId == morning.id }.count == 2)
        store.delete(Habit.self, "demo-h1", summary: "Delete")
        #expect(!store.rows(HabitStep.self).contains { $0.habitId == "demo-h1" })
        await settle()
    }

    @Test func lecturePrep() async throws {
        let s = StudyStore.SessionRef(uid: "demo-s2", moduleCode: "GEOG1901", title: "T", start: "2026-01-01T10:00:00Z"), new = StudyStore.SessionRef(uid: "gcal:x", moduleCode: nil, title: "Tutor", start: nil)
        store.setPrepDone(s, true); #expect(store.rows(LectureSession.self).first { $0.uid == s.uid }?.prepDoneAt != nil)
        store.setPrepDone(s, false); store.setFollowUpDone(s, true); store.setSessionNote(s, " Hi ")
        store.setTracked(new, true); store.setPrepDone(new, true)
        #expect(store.rows(LectureSession.self).filter { $0.uid == "gcal:x" }.count == 1)
        let reading = try #require(store.addSessionTask("demo-s2", phase: "prep", title: "", url: "example.com/a"))
        #expect(reading.title == "example.com"); store.setSessionTaskDone(reading, true)
        let link = store.addSessionReading(.init(uid: "demo-s4", moduleCode: "GEOG1903", title: "P", start: nil), moduleName: "Methods", url: "https://example.com/r")
        #expect(link?.isReading == true && store.rows(Workspace.self).contains { $0.moduleCode == "GEOG1903" })
        await settle()
    }

    @Test func blackboardMarks() async throws {
        store.confirmKeyDate("nothing"); let date = try #require(store.rows(BbKeyDate.self).first { $0.status == "suggested" })
        store.editKeyDate(date.id, dueOn: "2027-01-05"); store.setKeyDateDone(date.id, true)
        #expect(store.row(BbKeyDate.self, date.id)?.status == "confirmed")
        store.setAssignmentDone("demo-a2", true)
        store.rows(BbAnnouncement.self).forEach { store.markAnnouncementRead($0.id) }
        store.setSessionOverride("demo-s2", content: "demo-b1", action: "hide"); store.setSessionOverride("demo-s2", content: "demo-b2", action: "attach")
        store.setSessionOverride("demo-s2", content: "demo-b1", action: nil)
        #expect(store.rows(BbSessionOverride.self).map(\.contentId) == ["demo-b2"])
        await settle()
    }

    @Test func workspacesFoldersAndLogs() async throws {
        let inner = try #require(store.addWorkspaceFolder("Drafts", parentId: "demo-f1")), w = try #require(store.addWorkspace("Plan", folderId: inner.id))
        store.deleteWorkspaceFolder(inner); #expect(store.row(Workspace.self, w.id)?.folderId == "demo-f1")
        let link = try #require(store.addLink("example.com/x.pdf", to: w.id)); store.setLinkDone(link, true); store.linkTodo("demo-d5", toSource: link.id)
        #expect(store.addLink("not a link", to: w.id) == nil && store.logStudyTime(0, to: w.id) == nil)
        store.addWorkspaceNote("Think #again", to: w.id); store.logStudyTime(30, to: w.id); store.noteWorkspaceOpened(w.id); store.setWorkspaceArchived(w, true)
        await settle()
        store.delete(Workspace.self, "demo-w3", summary: "Delete")
        #expect(store.row(Todo.self, "demo-d4")?.workspaceId == nil && !store.rows(WorkspaceNote.self).contains { $0.workspaceId == "demo-w3" })
        await settle()
    }

    @Test func theTimer() async throws {
        #expect(try await store.startTimer("demo-w3", label: "Outline").conflict == false)
        #expect(store.openTimer?.state == "running" && store.openTimer?.workspaceTitle == "River terraces report")
        #expect(try await store.startTimer("demo-w1").conflict && store.openTimer?.workspaceId == "demo-w3")
        try await store.pauseTimer(); #expect(store.openTimer?.state == "paused")
        try await store.resumeTimer(); try await store.switchTimer("demo-w1"); try await store.stopTimer(); #expect(store.openTimer == nil)
        await #expect(throws: StudyError.server(status: 400, message: "No timer is running.")) { try await store.pauseTimer() }
        #expect(try await store.timeTotals(from: LondonDay.key(), to: LondonDay.key(), workspaceId: "demo-w3").manual == 1500)
    }

    @Test func peopleAndConversations() async throws {
        var p = try #require(store.row(Person.self, "demo-p1")); p.phone = " 01234 "; store.savePerson(p); store.savePerson(Person(id: "new", fullName: " Sam Reed "))
        #expect(store.row(Person.self, "new")?.fullName == "Sam Reed")
        let chat = store.saveInteraction(Interaction(occurredAt: Instant.now(), summary: "Hello"), people: ["demo-p1", "new"], followUp: "Send notes")
        func notes() -> [FollowUp] { store.rows(FollowUp.self).filter { $0.interactionId == chat.id } }
        #expect(notes().count == 2); let first = notes()[0]
        store.setFollowUpDone(first, true); #expect(store.row(FollowUp.self, first.id).map(PeopleLogic.isDone) == true)
        store.saveInteraction(chat, people: [first.personId], followUp: "Send slides")
        #expect(notes().map(\.note) == ["Send slides"] && PeopleLogic.isDone(notes()[0]))
        await settle()
        store.delete(Person.self, "demo-p2", summary: "Delete"); #expect(store.rows(InstagramFollow.self).allSatisfy { $0.personId == nil })
        await settle()
    }

    @Test func bibleMoneyAppsAndSettings() async throws {
        let q = try #require(store.rows(BibleSessionQuestion.self).first { $0.answerText == nil }); store.answerQuestion(q, "Christ")
        store.setBibleSessionDone(try #require(store.row(BibleStudySession.self, "demo-ss2")))
        store.setStudyStatus(try #require(store.row(BibleStudy.self, "demo-bs1")), "completed"); await store.flush()
        try await store.importBibleStudy(["title": "Ruth", "sessions": [["title": "Loss", "passage": ["book": "Ruth", "chapter": 1], "questions": ["What is lost?"]]]])
        #expect(store.rows(BibleStudySession.self).count == 3 && store.rows(BibleSessionQuestion.self).contains { $0.questionText == "What is lost?" })
        let passage = try await store.passage(book: "Ruth", chapter: 1); store.addPassageNote("Look again", passage: try #require(passage).id)
        await #expect(throws: StudyError.server(status: 409, message: "You already have an active study. Complete or archive it before starting a new one.")) { try await store.importBibleStudy(["title": "Again"]) }
        store.setSpaceHidden(account: "demo-ac1", space: "s", true); store.setSpaceHidden(account: "demo-ac1", space: "s", false); store.setSpaceHidden(account: "demo-ac1", space: "t", true)
        let link = try #require(store.addQuickLink("example.com")); store.noteLinkOpened(link); store.setQuickLinkArchived(link, true)
        store.delete(LinkFolder.self, "demo-lf1", summary: "Delete")
        store.updateSettings([.weekOneStart: "2026-10-05"])
        #expect(store.settings?.weekOneStart == "2026-10-05")
        await settle()
    }

    @Test func calendarCaptureAndSearch() async throws {
        let week = LondonDay.week(); #expect(store.calendarEvents(week) == nil)   // never fetched is not the same as empty
        try await store.refreshCalendar(week); let before = try #require(store.calendarEvents(week)).events.count, version = store.calendarVersion
        try await store.createEvent(title: "Dentist", date: LondonDay.key(), time: "11:00", notes: nil); try await store.refreshCalendar(week)
        #expect(store.calendarEvents(week)?.events.count == before + 1 && store.calendarVersion == version + 1)
        try await store.scheduleRoutine("demo-r1", at: Date()); let placed = try #require(store.rows(RoutineInstance.self).first)
        try await store.removeRoutineInstance(placed.id); #expect(store.rows(RoutineInstance.self).isEmpty)
        let todos = store.count(Todo.self), drafts = try await store.extractDrafts("Buy glue\nReturn boots tomorrow")
        #expect(drafts.count == 2 && store.count(Todo.self) == todos)   // drafting writes nothing
        #expect(try await store.searchSite("terraces", ask: true).answer != nil)
        try await store.refreshTimetable(); #expect(store.reply("timetable") != nil)
        store.addEducationTask("Read chapter 2"); await settle()
    }
}

@Test func theCommandBankLoads() {
    #expect(GstackBank.shared.commands.count == 70 && GstackBank.shared.packs.count == 9)
}

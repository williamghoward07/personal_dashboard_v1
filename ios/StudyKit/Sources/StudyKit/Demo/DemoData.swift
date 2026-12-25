import Foundation

/// The pretend account. Every person, module, place and number here is invented.
struct DemoData {
    var tables: [String: [JSONValue]] = [:]
    var events: [CalendarEvent] = []
    var timetable: [JSONValue] = []
    private let today: String, now: Date

    private mutating func put<T: StudyRow>(_ rows: T...) { tables[T.table, default: []] += rows.compactMap { row in
        guard var fields = (try? JSONValue(encoding: row))?.object else { return nil }
        for (key, value) in fields where value == "" && key.hasSuffix("_at") { fields[key] = .string(Instant.string(now.addingTimeInterval(-20 * 86_400))) }
        return .object(fields)
    } }
    private func day(_ offset: Int) -> String { LondonDay.shift(today, offset) }
    private func at(_ offset: Int, _ time: String) -> String { Instant.string(LondonDay.date(day(offset), time) ?? now) }

    static let balances: JSONValue = ["accounts": [["externalId": "demo-current", "name": "Personal", "minorUnits": 41_236, "currency": "GBP", "spaces": [
        ["externalId": "demo-space-1", "name": "Field trip", "minorUnits": 12_000, "currency": "GBP", "spaceType": "savings_goal"],
        ["externalId": "demo-space-2", "name": "Rent", "minorUnits": 52_000, "currency": "GBP", "spaceType": "savings_goal"]]]]]

    init(now: Date) {
        self.now = now; today = LondonDay.key(now)
        study(); lists(); workspaces(); people(); money(); bible(); library()
    }

    // MARK: Study

    private mutating func study() {
        func session(_ id: String, _ code: String, _ name: String, _ type: String, _ d: Int, _ from: String, _ to: String, _ room: String?) -> JSONValue {
            ["uid": .string(id), "title": .string("\(code): \(name) - \(type)"), "moduleCode": .string(code), "moduleName": .string(name), "type": .string(type),
             "start": .string(at(d, from)), "end": .string(at(d, to)), "location": JSONValue(room), "source": "timetable", "tracked": true]
        }
        let landscapes = "Changing Landscapes", cities = "Cities and People", methods = "Research Methods"
        timetable = [
            session("demo-s0", "GEOG1901", landscapes, "Lecture", -3, "10:00", "11:00", "Hillside Theatre 1"),
            session("demo-s1", "GEOG1902", cities, "Seminar", -1, "14:00", "15:00", "Quarry Room 12"),
            session("demo-s2", "GEOG1901", landscapes, "Lecture", 0, "10:00", "11:00", "Hillside Theatre 1"),
            session("demo-s3", "GEOG1902", cities, "Lecture", 0, "15:00", "16:00", "Old Library 4"),
            session("demo-s4", "GEOG1903", methods, "Practical", 1, "09:00", "11:00", "Map Room"),
            session("demo-s5", "GEOG1901", landscapes, "Tutorial", 2, "12:00", "13:00", "Quarry Room 3"),
            session("demo-s6", "GEOG1902", cities, "Lecture", 4, "10:00", "11:00", "Old Library 4"),
            session("demo-s7", "GEOG1903", methods, "Test", 9, "13:00", "14:00", "Examination Hall B"),
            session("demo-s8", "GEOG1901", landscapes, "Lecture", 7, "10:00", "11:00", "Hillside Theatre 1"),
        ]
        put(LectureSession(moduleCode: "GEOG1901", notesDoneAt: at(-2, "18:00"), prepDoneAt: at(-4, "20:00"), startsAt: at(-3, "10:00"), title: "GEOG1901: \(landscapes) - Lecture", tracked: true, uid: "demo-s0"),
            LectureSession(moduleCode: "GEOG1902", prepDoneAt: at(-2, "19:00"), startsAt: at(-1, "14:00"), title: "GEOG1902: \(cities) - Seminar", tracked: true, uid: "demo-s1"),
            LectureSession(moduleCode: "GEOG1901", note: "Ask about dating the upper terrace.", startsAt: at(0, "10:00"), title: "GEOG1901: \(landscapes) - Lecture", tracked: true, uid: "demo-s2"))
        put(SessionTask(phase: "prep", position: 0, sessionUid: "demo-s2", title: "Skim the terrace diagram"),
            SessionTask(doneAt: at(-1, "17:00"), phase: "prep", position: 1, sessionUid: "demo-s2", title: "Print the field map"),
            SessionTask(phase: "prep", position: 0, sessionUid: "demo-s4", title: "Install the mapping plug-in"),
            SessionTask(phase: "post", position: 0, sessionUid: "demo-s1", title: "Review the zoning argument"))

        put(BbCourse(id: "demo-c1", bbId: "_1", courseCode: "GEOG1901", moduleCode: "GEOG1901", name: landscapes, workspaceId: "demo-w1"),
            BbCourse(id: "demo-c2", bbId: "_2", courseCode: "GEOG1902", moduleCode: "GEOG1902", name: cities, workspaceId: "demo-w2"),
            BbCourse(id: "demo-c3", bbId: "_3", courseCode: "GEOG1903", moduleCode: "GEOG1903", name: methods))
        put(BbAssignment(id: "demo-a1", bbId: "column:_11", courseId: "demo-c1", dueAt: at(5, "14:00"), isFormative: false, title: "River terraces report"),
            BbAssignment(id: "demo-a2", bbId: "column:_12", courseId: "demo-c2", dueAt: at(-2, "12:00"), isFormative: true, title: "Annotated bibliography"),
            BbAssignment(id: "demo-a3", bbId: "column:_13", courseId: "demo-c3", dueAt: at(-12, "12:00"), isFormative: false, status: "graded", title: "Sampling exercise"))
        put(BbGrade(assignmentId: "demo-a3", bbId: "column:_13", courseId: "demo-c3", displayGrade: "68", possible: 100, releasedAt: at(-3, "09:00"), score: 68))
        let slides: JSONValue = [["href": "https://example.com/slides", "label": "Slides", "kind": "slides"]]
        put(BbContent(id: "demo-b1", bbId: "_21", bodyText: "Slides for this week's lecture on river terraces.", courseId: "demo-c1", kind: "document", links: slides, path: ["Lectures"], title: "Lecture slides: river terraces", url: "https://example.com/slides"),
            BbContent(id: "demo-b2", bbId: "_22", bodyText: "Group presentation outlines are due at the end of next week.", courseId: "demo-c2", kind: "document", links: [], path: ["Assessment"], title: "Group presentation", url: "https://example.com/presentation"))
        put(BbSessionOverride(action: "attach", contentId: "demo-b1", sessionUid: "demo-s2"))
        put(BbKeyDate(category: "formative", contentId: "demo-b2", courseId: "demo-c2", dueOn: day(8), fingerprint: "demo-1", quote: "outlines are due at the end of next week", status: "suggested", title: "Presentation outline"),
            BbKeyDate(category: "summative", contentId: "demo-b2", courseId: "demo-c2", dueOn: day(20), fingerprint: "demo-2", quote: "presentations take place in the final week", status: "confirmed", title: "Group presentation"))
        put(BbAnnouncement(id: "demo-n1", bbId: "_31", bodyText: "Tomorrow's practical starts in the Map Room. Bring a laptop with the mapping plug-in installed.", courseId: "demo-c3", postedAt: at(-1, "16:20"), title: "Before the practical", url: "https://example.com/a1"),
            BbAnnouncement(id: "demo-n2", bbId: "_32", bodyText: "Reading for the next lecture has been added to the list.", courseId: "demo-c1", postedAt: at(-4, "09:10"), readAt: at(-3, "08:00"), title: "New reading", url: "https://example.com/a2"))
        put(BbSyncRun(counts: ["courses": 3], finishedAt: at(-1, "18:05"), ok: true, startedAt: at(-1, "18:02"), trigger: "manual"))

        put(AcademicYear(id: "demo-y1", name: "First year", startDate: day(-80)))
        put(EducationModule(id: "demo-m1", name: landscapes, onenoteSectionId: "demo-section", onenoteSectionName: landscapes, yearId: "demo-y1"), EducationModule(id: "demo-m2", name: cities, yearId: "demo-y1"))
        put(CourseworkTask(id: "demo-t1", creditWeight: 40, details: "2,000 words", dueDate: day(5), moduleId: "demo-m1", status: "In progress", title: "River terraces report", type: "assignment"),
            CourseworkTask(id: "demo-t2", creditWeight: 20, dueDate: day(20), moduleId: "demo-m2", status: "Not started", title: "Group presentation", type: "assignment"))
        put(TaskTimeLog(date: day(-1), minutesSpent: 45, taskId: "demo-t1"))
        put(EducationTask(dueDate: day(0), moduleId: "demo-m1", title: "Email the module lead about the field day"))
        put(Topic(confidence: 3, moduleId: "demo-m1", name: "Terrace formation"))

        events = [CalendarEvent(id: "demo-e1", title: "Lunch with Priya", allDay: false, start: at(0, "12:30"), end: at(0, "13:15")),
                  CalendarEvent(id: "demo-e2", title: "Climbing", allDay: false, start: at(1, "18:00"), end: at(1, "19:30")),
                  CalendarEvent(id: "demo-e3", title: "Reading week", allDay: true, start: day(3), end: day(8)),
                  CalendarEvent(id: "demo-e4", title: "Call home", allDay: false, start: at(2, "19:00"), end: at(2, "19:30"))]
        put(Routine(id: "demo-r1", colour: "#4e8076", name: "Evening wind-down"))
        put(RoutineStep(durationMinutes: 10, name: "Tidy desk", routineId: "demo-r1", sortOrder: 0), RoutineStep(durationMinutes: 20, name: "Read", routineId: "demo-r1", sortOrder: 1))
    }

    // MARK: Lists

    private mutating func lists() {
        put(TodoList(id: "demo-l1", color: "teal", name: "House", sortOrder: 0), TodoList(id: "demo-l2", color: "blue", name: "University", sortOrder: 1))
        put(Todo(id: "demo-d1", dueDate: day(0), dueTime: "17:00", listId: "demo-l2", starred: true, title: "Return the library book"),
            Todo(id: "demo-d2", dueDate: day(-1), listId: "demo-l1", title: "Pay the water bill"),
            Todo(id: "demo-d3", dueDate: day(1), listId: "demo-l1", notes: "Bread, eggs, coffee", title: "Food shop"),
            Todo(id: "demo-d4", dueDate: day(4), listId: "demo-l2", title: "Draft the report introduction", workspaceId: "demo-w3"),
            Todo(id: "demo-d5", title: "Find a second-hand bike"),
            Todo(id: "demo-d6", completedAt: at(-1, "15:00"), dueDate: day(-1), listId: "demo-l2", title: "Book a study room"),
            Todo(id: "demo-d7", parentId: "demo-d4", title: "List the three main sources"),
            Todo(id: "demo-d8", completedAt: at(-1, "12:00"), parentId: "demo-d4", title: "Choose a title"))
        put(Habit(id: "demo-h1", colour: "#9085e9", details: "Core steps make the day count; bonus steps are extra.", frequencyType: "times_per_week", icon: "🌅", name: "Morning routine", sortOrder: 0, weeklyTarget: 4, widget: "habits"),
            Habit(id: "demo-h2", colour: "#4e8076", frequencyType: "daily", icon: "📖", isQuantifiable: true, name: "Read", sortOrder: 1, targetValue: 20, unit: "pages", widget: "habits"),
            Habit(id: "demo-h3", colour: "#b34840", daysOfWeek: [1, 3, 5], frequencyType: "specific_days", icon: "🏃", name: "Run", sortOrder: 2, widget: "habits"))
        put(HabitStep(id: "demo-hs1", habitId: "demo-h1", isCore: true, sortOrder: 0, title: "Out of bed by 7:30"), HabitStep(id: "demo-hs2", habitId: "demo-h1", isCore: true, sortOrder: 1, title: "Breakfast"),
            HabitStep(id: "demo-hs3", habitId: "demo-h1", isCore: false, sortOrder: 2, title: "Ten-minute stretch"))
        put(HabitStepCheck(checkedOn: today, habitId: "demo-h1", stepId: "demo-hs1"))
        for back in 1...40 {
            if back % 3 != 0 { put(HabitCompletion(completedOn: day(-back), habitId: "demo-h1")) }
            if back % 4 != 1 { put(HabitCompletion(completedOn: day(-back), habitId: "demo-h2", value: back % 5 == 0 ? 8 : 24)) }
            if back % 7 == 2 || back % 7 == 5 { put(HabitCompletion(completedOn: day(-back), habitId: "demo-h3")) }
        }
    }

    // MARK: Workspaces

    private mutating func workspaces() {
        put(WorkspaceFolder(id: "demo-f1", color: "mint", name: "Essays", sortOrder: 0))
        put(Workspace(id: "demo-w1", hiddenSections: ["stats", "readings", "log", "time"], moduleCode: "GEOG1901", subtitle: "GEOG1901", title: "Changing Landscapes"),
            Workspace(id: "demo-w2", hiddenSections: ["stats", "readings", "log", "time"], moduleCode: "GEOG1902", subtitle: "GEOG1902", title: "Cities and People"),
            Workspace(id: "demo-w3", folderId: "demo-f1", hiddenSections: [], subtitle: "Due in five days", title: "River terraces report", weeklyMinutesTarget: 180),
            Workspace(id: "demo-w4", color: "blue", hiddenSections: ["readings", "time"], title: "Summer placement"))
        put(WorkspaceLink(id: "demo-k1", isReading: true, kind: "paper", metaLabel: "24 pages", position: 0, sessionUid: "demo-s2", title: "How rivers build terraces", url: "https://example.com/terraces", workspaceId: "demo-w1"),
            WorkspaceLink(id: "demo-k2", completedAt: at(-1, "16:00"), isReading: true, kind: "paper", position: 1, sessionUid: "demo-s2", title: "Field notes from a gravel pit", url: "https://example.com/gravel", workspaceId: "demo-w1"),
            WorkspaceLink(id: "demo-k3", kind: "doc", position: 0, title: "Report draft", url: "https://example.com/draft", workspaceId: "demo-w3"),
            WorkspaceLink(id: "demo-k4", kind: "data", position: 1, title: "Gauge readings", url: "https://example.com/gauge", workspaceId: "demo-w3"),
            WorkspaceLink(id: "demo-k5", kind: "paper", position: 2, title: "Dating river gravels", url: "https://example.com/dating", week: 9, workspaceId: "demo-w3"))
        put(WorkspaceNote(body: "The upper terrace may be older than the report says. #dating", kind: "realization", tags: ["dating"], workspaceId: "demo-w3", createdAt: at(-1, "11:30")),
            WorkspaceNote(body: "Compare both gauges before arguing that flow has changed.", kind: "argument", tags: ["method"], workspaceId: "demo-w3", createdAt: at(-4, "15:10")))
        put(WorkspaceTimeLog(day: day(0), minutes: 25, note: "Outline", workspaceId: "demo-w3"), WorkspaceTimeLog(day: day(-1), minutes: 50, workspaceId: "demo-w3"), WorkspaceTimeLog(day: day(-3), minutes: 35, workspaceId: "demo-w1"))
        put(WorkspaceVisit(startedAt: at(-1, "10:00"), workspaceId: "demo-w3"), WorkspaceVisit(startedAt: at(-2, "14:00"), workspaceId: "demo-w1"))
        put(WorkspaceLinkTodo(todoId: "demo-d4", workspaceLinkId: "demo-k3"))
    }

    // MARK: People

    private mutating func people() {
        put(Person(id: "demo-p1", company: "Northbank Mapping", email: "priya@example.com", fullName: "Priya Sandhu", howWeMet: "Careers fair", jobTitle: "Survey lead", notes: "Runs the summer placement scheme.", tags: ["careers"]),
            Person(id: "demo-p2", birthday: day(6), fullName: "Tom Ellery", howWeMet: "Climbing club", tags: ["friends", "climbing"]),
            Person(id: "demo-p3", fullName: "Dr Mina Okafor", jobTitle: "Lecturer", tags: ["university"]))
        put(Place(id: "demo-pl1", address: "1 Example Street", category: "cafe", name: "The Copper Kettle"))
        put(Interaction(id: "demo-i1", channel: "in_person", occurredAt: at(-5, "13:00"), placeId: "demo-pl1", summary: "Talked about the summer placement and what the team looks for.", title: "Coffee with Priya"))
        put(InteractionPerson(interactionId: "demo-i1", personId: "demo-p1"))
        put(FollowUp(dueDate: day(0), interactionId: "demo-i1", note: "Send the map portfolio", personId: "demo-p1"), FollowUp(note: "Ask how the marathon went", personId: "demo-p2"))
        put(InstagramFollow(category: "geography", displayName: "Maps of Nowhere", followedAt: at(-90, "12:00"), handle: "maps.of.nowhere"),
            InstagramFollow(displayName: "Tom Ellery", followedAt: at(-60, "12:00"), handle: "tom.ellery.demo", personId: "demo-p2"))
    }

    // MARK: Money

    private mutating func money() {
        put(Account(id: "demo-ac1", externalId: "demo-current", isPinned: true, name: "Personal", source: "starling"))
        let spent: [(Int, String, String, Int)] = [(0, "Corner Bakery", "Eating out", 420), (1, "Greenway Foods", "Groceries", 2315), (2, "City Buses", "Transport", 280), (4, "Greenway Foods", "Groceries", 1840), (6, "Summit Climbing", "Lifestyle", 950), (9, "Pagebound Books", "Shopping", 1299), (34, "Greenway Foods", "Groceries", 2600)]
        for (i, t) in spent.enumerated() {
            put(MoneyTransaction(accountId: "demo-ac1", amount: Double(t.3) / 100, amountMinorUnits: t.3, category: t.2, date: day(-t.0), externalId: "demo-tx\(i)", merchantName: t.1, source: "starling", type: "outgoing", starlingStatus: "SETTLED"))
        }
        put(MoneyTransaction(accountId: "demo-ac1", amount: 650, amountMinorUnits: 65_000, category: "Income", date: day(-3), externalId: "demo-tx-in", merchantName: "Student Finance", source: "starling", type: "income", starlingStatus: "SETTLED"))
        put(Integration(lastSyncedAt: Instant.string(Date().addingTimeInterval(-3600)), provider: "starling"), Integration(accountEmail: "demo@example.com", lastSyncedAt: Instant.string(Date().addingTimeInterval(-3600)), provider: "microsoft_onenote"), Integration(accountEmail: "demo@example.com", provider: "google"))
    }

    // MARK: Bible (references only)

    private mutating func bible() {
        put(BiblePassage(id: "demo-bp1", book: "Philippians", bookOrder: 50, chapter: 1, verseEnd: 11, verseStart: 1), BiblePassage(id: "demo-bp2", book: "Philippians", bookOrder: 50, chapter: 2, verseEnd: 11, verseStart: 1),
            BiblePassage(id: "demo-bp3", book: "Psalms", bookOrder: 19, chapter: 23))
        put(BibleStudy(id: "demo-bs1", details: "Four short sessions.", startedAt: at(-6, "20:00"), title: "Joy in Philippians"))
        put(BibleStudySession(id: "demo-ss1", completedAt: at(-3, "21:00"), passageId: "demo-bp1", sessionNumber: 1, studyId: "demo-bs1", title: "Partnership"), BibleStudySession(id: "demo-ss2", passageId: "demo-bp2", sessionNumber: 2, studyId: "demo-bs1", title: "Humility"))
        put(BibleSessionQuestion(answerText: "He is thankful for people first.", answeredAt: at(-3, "20:50"), position: 1, questionText: "What is Paul thankful for?", sessionId: "demo-ss1"),
            BibleSessionQuestion(position: 1, questionText: "Who does this passage point to as the example?", sessionId: "demo-ss2"), BibleSessionQuestion(position: 2, questionText: "What would this change this week?", sessionId: "demo-ss2"))
        put(BiblePassageNote(noteText: "Read again before exams.", passageId: "demo-bp3"))
        put(BibleTopic(id: "demo-bt1", label: "Anxiety", slug: "anxiety", sortOrder: 0)); put(BibleTopicPassage(passageId: "demo-bp3", reason: "A steady picture of being looked after.", sortOrder: 0, topicId: "demo-bt1"))
    }

    // MARK: Research, apps, AI usage

    private mutating func library() {
        put(Prompt(id: "demo-pr1", prompt: "Summarise this paper's argument in five sentences, then list what it doesn't prove.", title: "Paper summary"), Prompt(prompt: "Suggest three counter-arguments to the claim below, strongest first.", title: "Counter-arguments"))
        put(PerplexityLink(id: "demo-px1", folder: "Essays", title: "River terrace dating methods", url: "https://example.com/thread"))
        put(TaskResearchLink(perplexityLinkId: "demo-px1", taskId: "demo-t1"))
        put(LinkFolder(id: "demo-lf1", color: "blue", name: "University", sortOrder: 0), LinkFolder(id: "demo-lf2", color: "orange", name: "Everyday", sortOrder: 1))
        for (i, app) in [("Course site", "https://example.com/course", "demo-lf1"), ("Library search", "https://example.com/library", "demo-lf1"), ("Timetable", "https://example.com/timetable", "demo-lf1"), ("Bank", "https://example.com/bank", "demo-lf2"), ("Train times", "https://example.com/trains", "demo-lf2")].enumerated() {
            put(QuickLink(folderId: app.2, sortOrder: i, title: app.0, url: app.1))
        }
        put(AiUsageRow(id: 1, day: today, estCostUsd: 0.0004, feature: "search", inputTokens: 900, model: "demo", outputTokens: 120, tier: "flash", createdAt: at(0, "07:10")),
            AiUsageRow(id: 2, day: today, estCostUsd: 0.0002, feature: "brain_dump", inputTokens: 400, model: "demo", outputTokens: 80, tier: "flash", createdAt: at(0, "07:20")))
        put(UserSettingsRow(userId: "demo-user", weekOneStart: day(-60)))
    }
}

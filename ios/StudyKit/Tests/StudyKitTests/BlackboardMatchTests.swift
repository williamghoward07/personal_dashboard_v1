import Foundation
import Testing
@testable import StudyKit

// Ported from lib/blackboard/match.test.ts. Real course shapes with invented names.
// University week 1 starts Mon 20 Jul 2026, so week 12 (the first teaching week) is Mon 5 Oct 2026.

typealias BBM = BlackboardMatch
private let weekOne = "2026-07-20"

// MARK: - Fixtures

private func session(_ start: String, code: String? = "GEOG1081", type: String = "Lecture",
                     name: String = "Module", title: String? = nil) -> TimetableSession {
    TimetableSession(uid: "\(UUID().uuidString)@mytimetable.durham.ac.uk",
                     title: title ?? "\(code ?? "GEOG1081"): Module - \(type)",
                     moduleCode: code, moduleName: name, type: type, start: start, location: "ER201")
}

private func json(_ links: [BbLink]) -> JSONValue { try! JSONValue(encoding: links) }

private func content(_ id: String, _ title: String, kind: String = "file", week: Int? = nil, links: [BbLink] = [],
                     url: String? = nil) -> BbContent {
    BbContent(id: id, bbId: "_\(id)_1", courseId: "course", kind: kind, links: json(links), parentBbId: nil, path: [],
              title: title, url: url ?? "https://blackboard.durham.ac.uk/ultra/courses/_1_1/outline/edit/document/_\(id)_1",
              weekLabel: week)
}

private func weekOf(_ text: String) -> Int? {
    JSRegex(#"\b(?:weeks?|wks?)\.?\s*(\d{1,2})\b"#, "i").exec(text)?[1].flatMap { Int($0) }
}

/// A child of `parent`, with its path and week label filled in like normalise.ts does.
private func child(_ parent: BbContent, _ id: String, _ title: String, kind: String = "file", links: [BbLink] = [],
                   url: String? = nil, path: [String]? = nil) -> BbContent {
    var c = content(id, title, kind: kind, week: weekOf(title) ?? parent.weekLabel, links: links, url: url)
    c.parentBbId = parent.bbId
    c.path = path ?? (parent.path + [parent.title])
    c.courseId = parent.courseId
    return c
}

private func encoded(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s }
private func slides(_ label: String) -> BbLink {
    BbLink(href: "https://blackboard.durham.ac.uk/bbcswebdav/\(encoded(label))", label: label, kind: "slides",
           mime: "application/vnd.openxmlformats-officedocument.presentationml.presentation")
}
private func panopto(_ label: String) -> BbLink {
    BbLink(href: "https://durham.cloud.panopto.eu/\(encoded(label))", label: label, kind: "panopto")
}
private func file(_ label: String) -> BbLink {
    BbLink(href: "https://blackboard.durham.ac.uk/bbcswebdav/\(encoded(label))", label: label, kind: "file")
}

private func ai(_ c: BbContent, role: String = "other", uniWeek: Int? = nil, type: String? = nil, ordinal: Int? = nil,
                date: String? = nil) -> BbContentAi {
    BbContentAi(contentId: c.id, explicitDate: date, lectureOrdinal: ordinal, role: role, sessionType: type, uniWeek: uniWeek)
}
private func aiRow(role: String = "other", uniWeek: Int? = nil, type: String? = nil, date: String? = nil) -> BbContentAi {
    BbContentAi(contentId: "x", explicitDate: date, role: role, sessionType: type, uniWeek: uniWeek)
}

private func keyDate(_ id: String, _ dueOn: String, title: String = "Something due", week: Int? = nil,
                     status: String = "suggested", course: String = "course", type: String? = nil) -> BbKeyDate {
    BbKeyDate(id: id, aiDueOn: dueOn, announcementId: "a1", category: "session_task", courseId: course, dueOn: dueOn,
              fingerprint: id, forSessionType: type, forWeek: week, model: "gemini", quote: "quoted text",
              status: status, title: title)
}

private let course = BbCourse(id: "course", weekOffset: 0)

private func ctx(_ contents: [BbContent], course c: BbCourse = course, ai: [BbContentAi] = [],
                 overrides: [BbSessionOverride] = [], keyDates: [BbKeyDate] = [], ordinal: Int? = nil,
                 sessions: [TimetableSession] = [], index: BBM.CourseIndex? = nil) -> BBM.MatchContext {
    BBM.MatchContext(course: c, contents: contents, ai: ai, overrides: overrides, keyDates: keyDates, weekOneStart: weekOne,
                   ordinal: ordinal, sessions: sessions, index: index)
}

private func match(_ s: TimetableSession, _ c: BBM.MatchContext) -> BBM.SessionMatch { BBM.matchSession(s, c) }

private func titles(_ items: [BBM.MatchedContent]) -> [String] { items.map(\.content.title) }
private func all(_ m: BBM.SessionMatch) -> [BBM.MatchedContent] { m.slides + m.readings + m.recordings + m.other }
private func ids(_ m: BBM.SessionMatch) -> [String] { all(m).map(\.content.id) }

private func hide(_ s: TimetableSession, _ c: BbContent) -> BbSessionOverride {
    BbSessionOverride(action: "hide", contentId: c.id, sessionUid: s.uid)
}
private func attach(_ s: TimetableSession, _ c: BbContent) -> BbSessionOverride {
    BbSessionOverride(action: "attach", contentId: c.id, sessionUid: s.uid)
}

private func resolve(_ title: String, path: [String] = [], week: Int? = nil, ancestors: [String] = [],
                     ai: BbContentAi? = nil, offset: Int = 0) -> BBM.ContentTarget {
    BBM.resolveContentTarget(title: title, path: path, weekLabel: week, ancestors: ancestors.map { BBM.TargetAncestor(title: $0) },
                           ai: ai, yearStart: 2026, weekOffset: offset)
}

private func calibrate(_ rows: [(String, Int?)], days: [String] = []) -> Int {
    BBM.calibrateWeekOffset(rows.map { content("r", $0.0, week: $0.1) }, weekOneStart: weekOne, yearStart: 2026, sessionDays: days)
}

private func index(_ contents: [BbContent], course c: BbCourse = course, ai: [BbContentAi] = [],
                   overrides: [BbSessionOverride] = [], sessions: [TimetableSession] = []) -> BBM.CourseIndex {
    BBM.buildCourseIndex(course: c, contents: contents, ai: ai, overrides: overrides, weekOneStart: weekOne, sessions: sessions)
}

private func timetable(_ code: String, _ name: String, _ type: String, _ days: [String]) -> [TimetableSession] {
    days.map { d in
        let p = d.split(separator: "/")
        return session("2026-\(p[1])-\(p[0])T10:00:00Z", code: code, type: type, name: name)
    }
}

/// Match one session the way the hook does: module sessions, ordinals, and (optionally) a prebuilt index.
private func matchIn(_ sessions: [TimetableSession], _ contents: [BbContent], _ s: TimetableSession,
                     course c: BbCourse = course, ai: [BbContentAi] = [], overrides: [BbSessionOverride] = [],
                     index: BBM.CourseIndex? = nil) -> BBM.SessionMatch {
    match(s, ctx(contents, course: c, ai: ai, overrides: overrides, ordinal: BBM.sessionOrdinals(sessions)[s.uid],
                 sessions: sessions, index: index))
}

private func on(_ sessions: [TimetableSession], _ day: String, _ type: String = "Lecture") -> TimetableSession {
    let p = day.split(separator: "/")
    return sessions.first { $0.start.hasPrefix("2026-\(p[1])-\(p[0])") && $0.type == type }!
}

/// An Ultra page: a folder plus a document of the same title, which carries the links.
private func page(_ parent: BbContent, _ id: String, _ title: String, _ links: [BbLink] = []) -> [BbContent] {
    let folder = child(parent, id, title, kind: "folder")
    return [folder, child(folder, "\(id)doc", title, kind: "document", links: links)]
}

// MARK: - Weeks and targets

@Suite struct BbUniversityWeekTests {
    @Test func derivesWeekOneFromTheFirstModuleSession() {
        let sessions = [
            session("2026-09-27T10:00:00Z", code: nil, title: "Welcome Talks: Welcome Talks"),
            session("2026-10-07T09:00:00Z"),
            session("2026-10-05T09:00:00Z", code: "GEOG1222"),
            session("2027-05-07T09:00:00Z", type: "Test"),
        ]
        #expect(BBM.defaultWeekOneStart(sessions) == weekOne)
        #expect(BBM.defaultWeekOneStart([]) == nil)
    }

    @Test func numbersLondonDays() {
        for (day, week) in [("2026-07-20", 1), ("2026-10-05", 12), ("2026-10-11", 12), ("2026-10-12", 13), ("2026-11-09", 17)] {
            #expect(BBM.universityWeekOf(day, weekOneStart: weekOne) == week)
        }
    }
}

@Suite struct BbCalibrateWeekOffsetTests {
    @Test func teachingWeeksWithDatesGiveEleven() {
        #expect(calibrate([("BLOCK 1.1, DRB, Week 1 (5 October) - Conservation", 1), ("Week 2 (12 October)", 2),
                           ("BLOCK 1.2, DRB, Week 5 (2 November)", 5), ("Lecture slides", 2)]) == 11)
    }

    @Test func universityWeekLabelsGiveZero() {
        #expect(calibrate([("Week 12: Introduction Lecture", 12), ("Weeks 13-15: Geographic Research", 13),
                           ("Week 16: Quantitative Methods lect…", 16), ("Block 1: Climate", nil)]) == 0)
    }

    @Test func smallUndatedLabelsGiveEleven() {
        #expect(calibrate([1, 2, 3, 4].map { (w: Int) in ("Week \(w)", w) }) == 11)
    }

    @Test func noLabelsGiveZero() {
        #expect(calibrate([("Block 1: Climate", nil)]) == 0)
        #expect(calibrate([("Monday, 9 November: Borders and Migration (Prof Ada Example)", nil)]) == 0)
    }

    @Test func deadlineDateDoesNotCalibrate() {
        #expect(calibrate([("Week 14 essay due 24 November", 14)]) == 0)
    }

    @Test func storedOffsetWins() {
        let rows = [content("r", "Week 2 (12 October)", week: 2)]
        #expect(BBM.effectiveWeekOffset(BbCourse(weekOffset: 3), rows, weekOneStart: weekOne, yearStart: 2026) == 3)
        #expect(BBM.effectiveWeekOffset(BbCourse(weekOffset: 0), rows, weekOneStart: weekOne, yearStart: 2026) == 11)
    }
}

@Suite struct BbResolveContentTargetTests {
    @Test func trustsItsOwnTitleDateFirst() {
        let t = resolve("Lecture 1 - Mon 5th Oct 2026, 10am, ER201", path: ["Week 13"], week: 13, ancestors: ["Week 13"])
        #expect(t.date == "2026-10-05" && t.uniWeek == 13 && t.ordinal == 1)
        #expect(t.ordinalType == "lecture" && t.sessionType == "lecture" && t.via == .own)
    }

    @Test func takesTheNearestAncestorWithADate() {
        let t = resolve("Slides.pptx", path: ["Teaching", "2-6 November: Workshop I - Crisis of Democracy", "Materials"])
        #expect(t.date == "2026-11-02" && t.endDate == "2026-11-06" && t.sessionType == "workshop")
        #expect(t.ordinal == 1 && t.via == .ancestor)
    }

    @Test func fallsBackToAiThenNothing() {
        let path = ["Block 1: Climate"]
        let dated = resolve("Climate slides", path: path, ai: aiRow(date: "2026-10-07"))
        #expect(dated.date == "2026-10-07" && dated.via == .ai)
        let weeked = resolve("Climate slides", path: path, ai: aiRow(uniWeek: 2), offset: 11)
        #expect(weeked.uniWeek == 13 && weeked.via == .ai)
        #expect(resolve("Climate slides", path: path) == BBM.ContentTarget())
    }

    @Test func readsWeekRanges() {
        let t = resolve("Reading list", path: ["Weeks 13-15: Geographic Research"], week: 13)
        #expect(t.uniWeek == 13 && t.uniWeekEnd == 15 && t.via == .ancestor)
    }

    @Test func ignoresDeadlineDates() {
        #expect(resolve("Summative Essay due 16th February 2027 by 2pm (CMP002/ESFN41)").date == nil)
    }

    @Test func ambiguousTitleStopsTheTypeSearch() {
        #expect(resolve("Lecture and tutorial readings", path: ["Week 12: Introduction Lecture"], week: 12).sessionType == nil)
    }
}

@Suite struct BbSessionOrdinalsTests {
    @Test func countsPerModuleAndType() {
        let l2 = session("2026-10-12T09:00:00Z", code: "GEOG1222")
        let l1 = session("2026-10-05T09:00:00Z", code: "GEOG1222")
        let t1 = session("2026-10-08T09:00:00Z", code: "GEOG1222", type: "Tutorial")
        let w1 = session("2026-10-09T09:00:00Z", code: "GEOG1222", type: "Online Workshop")
        let w2 = session("2026-10-16T09:00:00Z", code: "GEOG1222", type: "Workshop")
        let other = session("2026-10-06T09:00:00Z")
        let uncoded = session("2026-10-01T09:00:00Z", code: nil)
        let ord = BBM.sessionOrdinals([l2, l1, t1, w1, w2, other, uncoded])
        #expect([l1, l2, t1, w1, w2, other].map { ord[$0.uid] } == [1, 2, 1, 1, 2, 1])
        #expect(ord[uncoded.uid] == nil)
    }

    @Test func normalisesSessionTypes() {
        #expect(BBM.normaliseSessionType("Online Workshop") == "workshop")
        #expect(BBM.normaliseSessionType("Lectures") == "lecture")
        #expect(BBM.normaliseSessionType("Field trip") == "fieldwork")
        #expect(BBM.normaliseSessionType("Additional Class") == "additional class")
        #expect(BBM.normaliseSessionType("") == nil)
    }
}

// MARK: - matchSession basics

@Suite struct BbMatchDatedTitlesTests {
    let lesson = content("l9", "Monday, 9 November: Borders and Migration (Prof Ada Example)", kind: "lesson",
                         links: [slides("Borders and Migration.pptx")])
    let workshop = content("w1", "2-6 November: Workshop I - Crisis of Democracy", kind: "folder")
    let crises = content("wc", "30 November-4 December: Workshop on Border Crises", kind: "folder")
    var rows: [BbContent] {
        [lesson, workshop, child(workshop, "w1b", "Workshop brief", kind: "document"),
         crises, child(crises, "wcs", "Border crises", links: [slides("Border crises.pptx")])]
    }
    func m(_ start: String, _ type: String = "Lecture") -> BBM.SessionMatch {
        match(session(start, code: "GEOG1241", type: type), ctx(rows))
    }

    @Test func datedLessonWithNoChildrenMatches() {
        let m = m("2026-11-09T10:00:00Z")
        #expect(titles(m.slides) == [lesson.title])
        #expect(m.slides.first?.confidence == .date && m.slides.first?.role == "slides")
        #expect(m.slides.first?.label == "Borders and Migration.pptx")
        #expect(m.other.isEmpty)
    }

    @Test func doesNotMatchTheFollowingWeek() {
        #expect(all(m("2026-11-16T10:00:00Z")).isEmpty)
    }

    @Test func datedLessonWithChildrenListsItsChildren() {
        let file = child(lesson, "l9s", "Lecture slides", links: [slides("Week 17.pptx")])
        let m = match(session("2026-11-09T10:00:00Z", code: "GEOG1241"), ctx([lesson, file]))
        #expect(titles(all(m)) == ["Lecture slides"])
        #expect(m.slides.first?.confidence == .date)
    }

    @Test func workshopRangeNeverMatchesALecture() {
        let ws = m("2026-11-04T14:00:00Z", "Workshop")
        #expect(titles(all(ws)) == ["Workshop brief"])
        #expect(ws.other.first?.confidence == .date)
        #expect(all(m("2026-11-04T10:00:00Z")).isEmpty)
    }

    @Test func crossMonthRangeCoversDecember() {
        #expect(titles(m("2026-12-02T14:00:00Z", "Workshop").slides) == ["Border crises"])
    }
}

@Suite struct BbMatchTeachingWeeksTests {
    let week1 = content("f1", "BLOCK 1.1, DRB, Week 1 (5 October) - Conservation", kind: "folder", week: 1)
    let week2 = content("f2", "Week 2 (12 October)", kind: "folder", week: 2)
    var pptx: BbContent { child(week2, "p2", "Lecture 2 slides", links: [slides("GEOG1061 Lecture 2.pptx")]) }
    var reading: BbContent {
        child(week2, "r2", "Readings for this week", kind: "document",
              links: [BbLink(href: "https://rl.talis.com/3/durham/lists/ABC.html", label: "Talis Aspire reading list", kind: "talis")])
    }
    var rows: [BbContent] { [week1, week2, pptx, reading] }
    func m(_ start: String) -> BBM.SessionMatch { match(session(start, code: "GEOG1061"), ctx(rows)) }

    @Test func calibratesElevenAndMatchesByDate() {
        let m = m("2026-10-12T09:00:00Z")
        #expect(m.weekOffset == 11 && m.uniWeek == 13)
        #expect(titles(m.slides) == ["Lecture 2 slides"])
        #expect(m.slides.first?.confidence == .date && m.slides.first?.href == BbLink.list(pptx.links).first?.href)
        #expect(titles(m.readings) == ["Readings for this week"])
        #expect(m.readings.first?.href == "https://rl.talis.com/3/durham/lists/ABC.html")
    }

    @Test func datedItemsNeverSpreadByWeek() {
        #expect(all(m("2026-10-14T13:00:00Z")).isEmpty)
    }

    @Test func nothingFromWeekTwoShowsOnWeekThree() {
        #expect(all(m("2026-10-19T09:00:00Z")).isEmpty)
    }

    @Test func folderWithChildrenIsNeverListedAnEmptyOneIs() {
        #expect(!ids(m("2026-10-12T09:00:00Z")).contains("f2"))
        let first = m("2026-10-05T09:00:00Z")
        #expect(first.other == [BBM.MatchedContent(content: week1, role: "other", href: week1.url, label: week1.title, confidence: .date)])
    }
}

@Suite struct BbMatchUniversityWeeksTests {
    let intro = content("i12", "Week 12: Introduction Lecture", kind: "lesson", week: 12)
    let research = content("g13", "Weeks 13-15: Geographic Research", kind: "folder", week: 13)
    var rows: [BbContent] {
        [intro, child(intro, "i12s", "Introduction", links: [slides("Intro.pptx")]),
         content("t12", "Week 12 tutorial worksheet", kind: "document", week: 12),
         research, child(research, "g13d", "Research design notes", kind: "document")]
    }
    func m(_ start: String, _ type: String = "Lecture") -> BBM.SessionMatch { match(session(start, type: type), ctx(rows)) }

    @Test func weekTwelveMatchesWithOffsetZero() {
        let m = m("2026-10-05T10:00:00Z")
        #expect(m.weekOffset == 0)
        #expect(titles(m.slides) == ["Introduction"])
        #expect(m.slides.first?.confidence == .week)
    }

    @Test func tutorialItemOnlyOnTheTutorial() {
        #expect(!titles(all(m("2026-10-05T10:00:00Z"))).contains("Week 12 tutorial worksheet"))
        #expect(titles(all(m("2026-10-08T10:00:00Z", "Tutorial"))) == ["Week 12 tutorial worksheet"])
    }

    @Test func weekRangeCoversThoseWeeksOnly() {
        #expect(titles(all(m("2026-10-12T10:00:00Z"))) == ["Research design notes"])
        #expect(titles(all(m("2026-10-26T11:00:00Z"))) == ["Research design notes"])
        #expect(titles(all(m("2026-11-02T11:00:00Z"))).isEmpty)
    }
}

@Suite struct BbMatchLectureNumberTests {
    let l1 = content("g1", "Lecture 1 - Mon 5th Oct 2026, 10am, ER201", links: [slides("L1.pptx")])
    func m(_ start: String, _ ordinal: Int, _ type: String = "Lecture") -> BBM.SessionMatch {
        match(session(start, code: "GEOG1222", type: type), ctx([l1], ordinal: ordinal))
    }

    @Test func matchesByDate() {
        #expect(m("2026-10-05T09:00:00Z", 1).slides.first?.confidence == .date)
    }

    @Test func findsByNumberWhenTheSessionMoved() {
        #expect(m("2026-10-06T09:00:00Z", 1).slides.first?.confidence == .ordinal)
        #expect(all(m("2026-10-12T09:00:00Z", 2)).isEmpty)
    }

    @Test func lectureNumberNeverMatchesATutorial() {
        #expect(all(m("2026-10-08T09:00:00Z", 1, "Tutorial")).isEmpty)
    }
}

@Suite struct BbMatchBlockFoldersTests {
    let block = content("b1", "Block 1: Climate", kind: "folder")
    var climate: BbContent { child(block, "b1s", "Climate systems", links: [slides("Climate systems.pptx")]) }
    var rows: [BbContent] { [block, climate] }
    func m(_ day: String, ai: [BbContentAi] = [], ordinal: Int? = nil) -> BBM.SessionMatch {
        match(session("\(day)T09:00:00Z", code: "GEOG1071"), ctx(rows, ai: ai, ordinal: ordinal))
    }

    @Test func matchesNothingWithoutAi() {
        for day in ["2026-10-05", "2026-10-12", "2026-10-19"] { #expect(all(m(day, ordinal: 1)).isEmpty) }
    }

    @Test func matchesByAiWeek() {
        let rows = [ai(climate, role: "slides", uniWeek: 13, type: "Lecture")]
        #expect(m("2026-10-12", ai: rows).slides.first?.confidence == .week)
        #expect(all(m("2026-10-05", ai: rows)).isEmpty)
    }

    @Test func matchesByAiLectureOrdinal() {
        let rows = [ai(climate, role: "slides", ordinal: 2)]
        #expect(m("2026-10-12", ai: rows, ordinal: 2).slides.first?.confidence == .ordinal)
        #expect(all(m("2026-10-05", ai: rows, ordinal: 1)).isEmpty)
    }

    @Test func classifiedFolderPassesItsWeekDown() {
        #expect(titles(all(m("2026-10-19", ai: [ai(block, uniWeek: 14)]))) == ["Climate systems"])
    }
}

@Suite struct BbMatchRolesTests {
    let week = content("wk", "Week 12: Introduction Lecture", kind: "folder", week: 12)
    var handout: BbContent { child(week, "hand", "Handout", kind: "document") }
    var rows: [BbContent] {
        [week, child(week, "pan", "Encore - Recordings Folder", kind: "tool",
                     links: [BbLink(href: "https://durham.cloud.panopto.eu/x", label: "Recording", kind: "panopto")]),
         child(week, "adm", "Room change notice", kind: "document"), handout,
         child(week, "air", "Chapter 2", kind: "link", url: "https://www.sciencedirect.com/x")]
    }
    var m: BBM.SessionMatch {
        match(session("2026-10-05T10:00:00Z"),
              ctx(rows, ai: [ai(rows[2], role: "admin"), ai(rows[4], role: "reading")]))
    }

    @Test func sortsByLinkThenAiRole() {
        #expect(titles(m.recordings) == ["Encore - Recordings Folder"])
        #expect(m.recordings.first?.href == "https://durham.cloud.panopto.eu/x")
        #expect(titles(m.readings) == ["Chapter 2"])
        #expect(m.readings.first?.href == "https://www.sciencedirect.com/x" && m.readings.first?.label == "Chapter 2")
        #expect(titles(m.other) == ["Handout"])
    }

    @Test func leavesAiAdminRowsOut() {
        #expect(!titles(all(m)).contains("Room change notice"))
    }

    @Test func ignoresRemovedRows() {
        var removed = handout
        removed.removedAt = "2026-11-11T00:00:00Z"
        let r = match(session("2026-10-05T10:00:00Z"), ctx([week, removed]))
        #expect(titles(all(r)) == ["Week 12: Introduction Lecture"])
    }

    @Test func labelsAnUltraBodyByItsParent() {
        #expect(BBM.displayTitle(title: "ultraDocumentBody", path: ["Week 12", "Reading list"]) == "Reading list")
        #expect(BBM.displayTitle(title: "ULTRADOCUMENTBODY", path: []) == "ULTRADOCUMENTBODY")
        #expect(BBM.displayTitle(title: "Handout", path: ["Week 12"]) == "Handout")
        let body = child(week, "ub", "ultraDocumentBody", kind: "document", path: ["Week 12: Introduction Lecture"])
        let r = match(session("2026-10-05T10:00:00Z"), ctx([week, body]))
        #expect(r.other.map(\.label) == ["Week 12: Introduction Lecture"])
    }

    @Test func deadlineTitleIsNotASessionDate() {
        let essay = content("ess", "Summative Essay due 16th February 2027 by 2pm (CMP002/ESFN41)", kind: "assignment")
        #expect(all(match(session("2027-02-16T10:00:00Z", code: "GEOG1061"), ctx([essay]))).isEmpty)
    }
}

@Suite struct BbMatchOverridesTests {
    let week = content("wk", "Week 12: Introduction Lecture", kind: "folder", week: 12)
    var intro: BbContent { child(week, "intro", "Introduction", links: [slides("Intro.pptx")]) }
    let unrelated = content("unrel", "Field course guide", kind: "document")
    var rows: [BbContent] { [week, intro, unrelated] }
    let lecture = session("2026-10-05T10:00:00Z")

    @Test func hideRemovesFromThatSessionOnly() {
        let overrides = [hide(lecture, intro)]
        #expect(all(match(lecture, ctx(rows, overrides: overrides))).isEmpty)
        let other = session("2026-10-07T10:00:00Z")
        #expect(titles(all(match(other, ctx(rows, overrides: overrides)))) == ["Introduction"])
    }

    @Test func attachAddsAnItem() {
        let m = match(lecture, ctx(rows, overrides: [attach(lecture, unrelated)]))
        #expect(m.other.count == 1 && m.other.first?.confidence == .attached && m.other.first?.label == "Field course guide")
        #expect(titles(m.slides) == ["Introduction"])
    }

    @Test func ignoresAnotherSessionsOverrides() {
        let overrides = [BbSessionOverride(action: "hide", contentId: intro.id, sessionUid: "someone-else")]
        #expect(titles(all(match(lecture, ctx(rows, overrides: overrides)))) == ["Introduction"])
    }
}

@Suite struct BbMatchKeyDatesTests {
    let talisTop = content("talis", "Link to Reading List in Talis Aspire", kind: "tool",
                           links: [BbLink(href: "https://blackboard.durham.ac.uk/ultra/x", label: "Link to Reading List in Talis Aspire", kind: "talis")])
    let week = content("wk", "Week 2 (12 October)", kind: "folder", week: 2)
    var nested: BbContent {
        child(week, "nt", "Week 2 readings", kind: "document",
              links: [BbLink(href: "https://rl.talis.com/3/durham/lists/W2.html", label: "Talis Aspire reading list", kind: "talis")])
    }

    @Test func findsTheTopLevelTalisListOnly() {
        #expect(BBM.moduleReadingList([week, nested, talisTop])
                == BBM.ReadingList(href: "https://blackboard.durham.ac.uk/ultra/x", label: "Link to Reading List in Talis Aspire"))
        #expect(BBM.moduleReadingList([week, nested]) == nil)
    }

    @Test func listsKeyDatesForTheDayOrWeek() {
        let lecture = session("2026-10-14T13:00:00Z", code: "GEOG1061")
        let dates = [
            keyDate("day", "2026-10-14", title: "Bring a printed map"),
            keyDate("week", "2026-10-16", title: "Read chapter 2", week: 2),
            keyDate("dismissed", "2026-10-14", status: "dismissed"),
            keyDate("other-course", "2026-10-14", course: "elsewhere"),
            keyDate("tutorial", "2026-10-14", type: "Tutorial"),
            keyDate("later", "2026-10-21"),
        ]
        let m = match(lecture, ctx([talisTop, week, nested], keyDates: dates))
        #expect(m.weekOffset == 11)
        #expect(m.keyDates.map(\.id) == ["day", "week"])
        #expect(m.moduleReadingList?.label == "Link to Reading List in Talis Aspire")
    }
}

@Suite struct BbMatchPrepStateTests {
    @Test func sameResultWhetherPrepIsDoneOrNot() {
        let week = content("wk", "Week 12: Introduction Lecture", kind: "folder", week: 12)
        let intro = child(week, "intro", "Introduction", links: [slides("Intro.pptx")])
        let base = session("2026-10-05T10:00:00Z")
        func withPrep(_ done: Bool) -> SessionWithPrep {
            SessionWithPrep(base, source: .timetable, tracked: true, readings: .init(done: 0, total: 0),
                            tasks: .init(prep: .init(done: 0, total: 0), post: .init(done: 0, total: 0)),
                            prepDone: done, prepDoneAt: done ? "2026-10-04T12:00:00Z" : nil, notesDone: false, note: nil,
                            status: done ? .green : .red, postStatus: .pending, workspaceId: nil)
        }
        let context = ctx([week, intro], ordinal: 1)
        #expect(BBM.matchSession(withPrep(false), context) == BBM.matchSession(withPrep(true), context))
    }
}

// MARK: - Real course layouts

@Suite struct BbLayoutDatedRecordingsTests {
    let lectures: [TimetableSession]
    let tutorials: [TimetableSession]
    let sessions: [TimetableSession]
    let rows: [BbContent]
    let c = BbCourse(id: "course", name: "Human Geography", weekOffset: 0)

    init() {
        lectures = timetable("GEOG1071", "Human Geography", "Lecture", [
            "06/10", "13/10", "15/10", "20/10", "22/10", "27/10", "29/10", "03/11", "05/11", "10/11", "12/11", "17/11", "19/11", "24/11"])
        tutorials = timetable("GEOG1071", "Human Geography", "Tutorial", ["12/11", "10/12"])
        sessions = lectures + tutorials

        let l1 = content("l1", "Lecture 1: Situating the Discipline (Dr Ivan Example)", kind: "lesson")
        let l1rec = child(l1, "l1rec", "06/10/2026 : Human Geography", kind: "tool", links: [panopto("Recording")])
        let l1slides = child(l1, "l1slides", "HG_1_SLIDES.pptx", links: [slides("HG_1_SLIDES.pptx")])
        let nature = content("nature", "Block 2: Nature (Dr Ivan Example)", kind: "folder")
        let natureDates = [(2, "13/10/2026"), (3, "15/10/2026"), (4, "20/10/2026"), (5, "22/10/2026"), (6, "27/10/2026"),
                           (7, "29/10/2026"), (8, "03/11/2026"), (9, "05/11/2026"), (10, "10/11/2026")]
        let natureRows = natureDates.flatMap { n, date -> [BbContent] in
            let folder = child(nature, "nl\(n)", "Lecture \(n): \(n == 2 ? "Nature" : "Nature topic \(n)")", kind: "folder")
            let rec = child(folder, "nl\(n)rec", "\(date) : Human Geography", kind: "tool", links: [panopto("Recording \(n)")])
            let name = n == 2 ? "HG_2_Nature_SLIDES.pptx" : "HG_\(n)_SLIDES.pptx"
            return [folder, rec, child(folder, "nl\(n)slides", name, links: [slides(name)])]
        }
        let lecture8 = natureRows.first { $0.id == "nl8" }!
        let chapter = child(lecture8, "chap4", "Chap. 4 - Changes in the land ….pdf", links: [file("Chap. 4 - Changes in the land.pdf")])
        let tutorial1 = child(nature, "t1", "Tutorial 1: Theory Goes Wild", kind: "folder")
        let casePack = child(tutorial1, "casepack", "2_Student_Case_Pack.pdf", links: [file("2_Student_Case_Pack.pdf")])
        let landscape = content("landscape", "Block 2: Landscape (Dr Marijn Example)", kind: "folder")
        let landscapeRows = [11, 12, 19].flatMap { n -> [BbContent] in
            let title = n == 11 ? "Lecture 11: Introducing Landscape" : n == 19 ? "Lecture 19: Writing new Landscapes" : "Lecture \(n): Landscape \(n)"
            let folder = child(landscape, "ll\(n)", title, kind: "folder")
            return [folder, child(folder, "ll\(n)doc", "ultraDocumentBody", kind: "document")]
        }
        let tutorial3 = child(landscape, "t3", "Tutorial Three: Cinematic Landscapes", kind: "folder")
        let tutorial3Doc = child(tutorial3, "t3doc", "ultraDocumentBody", kind: "document")
        rows = [l1, l1rec, l1slides, nature] + natureRows + [chapter, tutorial1, casePack, landscape] + landscapeRows
            + [tutorial3, tutorial3Doc]
    }

    func m(_ s: TimetableSession, index: BBM.CourseIndex? = nil) -> BBM.SessionMatch {
        matchIn(sessions, rows, s, course: c, index: index)
    }
    func built() -> BBM.CourseIndex { index(rows, course: c, sessions: sessions) }

    @Test func folderTakesTheDateOfItsRecording() {
        let r = m(on(lectures, "13/10"))
        #expect(titles(r.slides) == ["HG_2_Nature_SLIDES.pptx"])
        #expect(r.slides.first?.confidence == .date)
        #expect(titles(r.recordings) == ["13/10/2026 : Human Geography"])
    }

    @Test func lectureOneGetsItsRecordingAndSlides() {
        #expect(ids(m(on(lectures, "06/10"))).sorted() == ["l1rec", "l1slides"])
    }

    @Test func lectureEightPdfGoesToItsDay() {
        let r = m(on(lectures, "03/11"))
        #expect(ids(r).contains("chap4"))
        #expect(all(r).first { $0.content.id == "chap4" }?.confidence == .date)
    }

    @Test func lectureElevenGoesToTheEleventhFromTheDatedSeries() {
        let built = built()
        #expect(built.series["lecture|lecture"] == .init(offset: 0, source: .dated))
        let r = m(on(lectures, "12/11"), index: built)
        #expect(ids(r) == ["ll11doc"])
        #expect(all(r).first?.confidence == .ordinal && all(r).first?.inferred == false)
        #expect(ids(m(on(lectures, "17/11"))) == ["ll12doc"])
    }

    @Test func casePackGoesToTheFirstTutorialOnly() {
        #expect(ids(m(on(tutorials, "12/11", "Tutorial"))) == ["casepack"])
        for l in lectures { #expect(!ids(m(l)).contains("casepack")) }
    }

    @Test func numbersPastTheTimetableMatchNowhere() {
        for s in sessions { #expect(!ids(m(s)).contains("t3doc")) }
        for s in sessions { #expect(!ids(m(s)).contains("ll19doc")) }
    }

    @Test func prebuiltIndexGivesTheSameResult() {
        let built = built()
        for s in sessions { #expect(m(s, index: built) == m(s)) }
    }

    @Test func moduleNameRecordingNeedsTheName() {
        let bare = index(rows)
        #expect(bare.rows.first { $0.content.id == "nl2slides" }?.target.date == nil)
        let named = index(rows, course: c).rows.first { $0.content.id == "nl2slides" }?.target
        #expect(named?.date == "2026-10-13" && named?.via == .ancestor)
    }
}

@Suite struct BbLayoutBlockNumberingTests {
    let lectures: [TimetableSession]
    let rows: [BbContent]

    init() {
        lectures = timetable("GEOG1081", "Physical Geography", "Lecture", [
            "05/10", "07/10", "12/10", "14/10", "19/10", "21/10", "26/10", "02/11", "04/11", "09/11", "11/11", "16/11", "18/11", "23/11"])
        let intro = content("intro", "Week 12: Introduction Lecture", kind: "folder", week: 12)
        let introDoc = child(intro, "introDoc", "ultraDocumentBody", kind: "document")
        func block(_ parent: BbContent, _ prefix: String, _ word: String, _ topics: [String]) -> [BbContent] {
            topics.enumerated().flatMap { i, topic -> [BbContent] in
                let folder = child(parent, "\(prefix)\(i + 1)", "\(word) Lecture \(i + 1): \(topic)", kind: "folder")
                return [folder, child(folder, "\(prefix)\(i + 1)doc", "ultraDocumentBody", kind: "document")]
            }
        }
        let block1 = content("b1", "Block 1: Climate", kind: "folder")
        let climate = block(block1, "c", "Climate", ["The Climate System", "Radiation", "Atmospheric Circulation", "Oceans",
                                                     "Past Climates", "Future Climates", "Climate Interactive/Revision session"])
        let block2 = content("b2", "Block 2: Water and Water Resources", kind: "folder")
        let water = block(block2, "w", "Water", ["Hydrological Cycle", "Rivers", "Groundwater", "Water Resources",
                                                 "Solutes and Anthropogenic Sediment"])
        // Listed in an arbitrary order, as the database returns them: course order comes from the paths.
        rows = water + [block2, intro, introDoc, block1] + climate
    }

    func at(_ day: String) -> [String] { ids(matchIn(lectures, rows, on(lectures, day))) }

    @Test func countsEachBlockOnFromTheLast() {
        #expect(at("05/10") == ["introDoc"])
        #expect(at("07/10").contains("c1doc") && !at("07/10").contains("w1doc"))
        #expect(at("02/11") == ["c7doc"])
        #expect(at("04/11") == ["w1doc"])
        #expect(at("18/11") == ["w5doc"])
        #expect(at("23/11").isEmpty)
    }

    @Test func marksCountedOnMatchesAsAGuess() {
        let m = matchIn(lectures, rows, on(lectures, "04/11"))
        #expect(all(m).count == 1 && all(m).first?.confidence == .ordinal && all(m).first?.inferred == true)
        let built = index(rows, sessions: lectures)
        #expect(built.weekOffset == 0)
        #expect(built.series["lecture|climate lecture"] == .init(offset: 1, source: .cumulative))
        #expect(built.series["lecture|water lecture"] == .init(offset: 8, source: .cumulative))
    }

    @Test func matchesNothingPastTheLastLecture() {
        let block3 = content("b3", "Block 3: Landscapes", kind: "folder")
        let extra = [1, 2].flatMap { n -> [BbContent] in
            let folder = child(block3, "x\(n)", "Landscape Lecture \(n): Glaciers", kind: "folder")
            return [folder, child(folder, "x\(n)doc", "ultraDocumentBody", kind: "document")]
        }
        let more = rows + [block3] + extra
        #expect(ids(matchIn(lectures, more, on(lectures, "23/11"))) == ["x1doc"])
        for s in lectures { #expect(!ids(matchIn(lectures, more, s)).contains("x2doc")) }
    }

    @Test func attachedItemCalibratesItsSeries() {
        let w1 = rows.first { $0.id == "w1doc" }!
        let overrides = [attach(on(lectures, "09/11"), w1)]
        #expect(index(rows, overrides: overrides, sessions: lectures).series["lecture|water lecture"]
                == .init(offset: 9, source: .attached))
        let m = matchIn(lectures, rows, on(lectures, "11/11"), overrides: overrides)
        #expect(ids(m) == ["w2doc"])
        #expect(all(m).first?.confidence == .ordinal && all(m).first?.inferred == false)
    }
}

@Suite struct BbSeriesEvidenceTests {
    let lectures: [TimetableSession]
    let folders: [BbContent]
    let intro: [BbContent]

    init() {
        lectures = timetable("GEOG1222", "Geographic Research", "Lecture", ["05/10", "12/10", "19/10", "26/10", "02/11", "09/11"])
        folders = [1, 2, 3, 4].flatMap { n -> [BbContent] in
            let folder = content("f\(n)", "Lecture \(n): Topic \(n)", kind: "folder")
            return [folder, child(folder, "f\(n)doc", "ultraDocumentBody", kind: "document")]
        }
        let i = content("intro", "Week 12: Introduction Lecture", kind: "folder", week: 12)
        intro = [i, child(i, "introDoc", "ultraDocumentBody", kind: "document")]
    }

    var dated: BbContent { child(folders[2], "f2rec", "19/10/2026 : Geographic Research", kind: "tool", links: [panopto("rec")]) }

    @Test func singleSeriesWithNoEvidenceKeepsZero() {
        #expect(index(intro + folders, sessions: lectures).series["lecture|lecture"] == .init(offset: 0, source: .default))
        #expect(ids(matchIn(lectures, folders, on(lectures, "12/10"))) == ["f2doc"])
    }

    @Test func datedMembersShiftUndatedOnes() {
        let contents = folders + [dated]
        let m = matchIn(lectures, contents, on(lectures, "02/11"))
        #expect(ids(m) == ["f4doc"] && all(m).first?.confidence == .ordinal)
        #expect(ids(matchIn(lectures, contents, on(lectures, "26/10"))) == ["f3doc"])
    }

    @Test func attachmentOutranksDatedEvidence() {
        let overrides = [attach(on(lectures, "05/10"), folders[1]), attach(on(lectures, "12/10"), folders[3])]
        #expect(index(folders + [dated], overrides: overrides, sessions: lectures).series["lecture|lecture"]
                == .init(offset: 0, source: .attached))
    }

    @Test func withoutTheTimetableNumbersMatchPositions() {
        #expect(ids(match(on(lectures, "19/10"), ctx(folders, ordinal: 3))) == ["f3doc"])
    }
}

@Suite struct BbLayoutTeachingWeekOffByADayTests {
    let lectures: [TimetableSession]
    let rows: [BbContent]

    init() {
        lectures = timetable("GEOG1061", "Planet Under Pressure", "Lecture",
                             ["05/10", "12/10", "19/10", "26/10", "02/11", "09/11", "16/11", "23/11", "30/11", "07/12"])
        let block1 = content("b1", "Block 1 - – Environment and Conservation", kind: "folder")
        let week2 = child(block1, "w2", "BLOCK 1.2, DRB, Week 2 (12 October)", kind: "folder")
        let recording = child(week2, "w2rec", "Week 2 recording", kind: "folder")
        let recordingBody = child(recording, "w2body", "ultraDocumentBody", kind: "document")
        let block2 = content("b2", "Block 2 - Biodiversity Under Pressure", kind: "folder")
        let week6 = child(block2, "w6", "Week 6 (Nov 10) - Biodiversity: Threats & Challenges", kind: "folder")
        let session6 = child(week6, "s6", "Session 6_Biodiversity Under Pressure_Student_2627.pptx",
                             links: [slides("Session 6_Biodiversity Under Pressure_Student_2627.pptx")])
        let week7 = child(block2, "w7", "Week 7 (Nov 17) - Ecosystem Services", kind: "folder")
        let week7Doc = child(week7, "w7doc", "ultraDocumentBody", kind: "document")
        let week10 = child(block2, "w10", "Week 10 (Dec 8) - Conservation Futures", kind: "folder")
        let week10Doc = child(week10, "w10doc", "ultraDocumentBody", kind: "document")
        rows = [block1, week2, recording, recordingBody, block2, week6, session6, week7, week7Doc, week10, week10Doc]
    }

    func m(_ day: String) -> BBM.SessionMatch { matchIn(lectures, rows, on(lectures, day)) }

    @Test func calibratesElevenFromDatedWeekTitles() {
        #expect(m("09/11").weekOffset == 11)
    }

    @Test func tuesdayWeekGoesToTheMondayLectureByWeek() {
        #expect(titles(m("09/11").slides) == ["Session 6_Biodiversity Under Pressure_Student_2627.pptx"])
        #expect(m("09/11").slides.first?.confidence == .week)
        #expect(ids(m("02/11")).isEmpty)
        #expect(ids(m("16/11")) == ["w7doc"])
        #expect(ids(m("07/12")) == ["w10doc"])
    }

    @Test func weekTwoRecordingGoesByDate() {
        #expect(ids(m("12/10")) == ["w2body"])
        #expect(all(m("12/10")).first?.confidence == .date)
    }

    @Test func dateThatIsNoSessionDayFallsBackToItsWeek() {
        let lesson = content("tue", "Tuesday 10 November: Biodiversity", kind: "lesson", links: [slides("Bio.pptx")])
        let r = matchIn(lectures, [lesson], on(lectures, "09/11"))
        #expect(all(r).map(\.confidence) == [.week])
        #expect(ids(matchIn(lectures, [lesson], on(lectures, "16/11"))).isEmpty)
        #expect(all(match(on(lectures, "09/11"), ctx([lesson]))).isEmpty)
    }
}

@Suite struct BbLayoutDatedTitlesWithTimetableTests {
    let lectures: [TimetableSession]
    let workshops: [TimetableSession]
    let lesson = content("l9", "Monday, 9 November: Borders and Migration (Prof Ada Example)", kind: "lesson",
                         links: [slides("Borders and Migration.pptx")])
    let updated = content("upd", "Border Crises Lecture 1 Slides-Updated 9 Nov. 2026", links: [slides("Border Crises 1.pptx")])
    let rows: [BbContent]

    init() {
        lectures = timetable("GEOG1241", "Borders", "Lecture", ["05/10", "12/10", "19/10", "26/10", "02/11", "09/11", "11/11", "16/11"])
        workshops = timetable("GEOG1241", "Borders", "Workshop", ["04/11", "02/12"])
        let workshop = content("w1", "2-6 November: Workshop I - Crisis of Democracy", kind: "folder")
        rows = [lesson, workshop, child(workshop, "w1b", "Workshop brief", kind: "document"), updated]
    }

    var sessions: [TimetableSession] { lectures + workshops }
    func m(_ s: TimetableSession) -> BBM.SessionMatch { matchIn(sessions, rows, s) }

    @Test func lessonMatchesItsDayOnly() {
        #expect(m(on(lectures, "09/11")).slides.map(\.content.id) == ["l9"])
        #expect(m(on(lectures, "09/11")).slides.map(\.confidence) == [.date])
        #expect(ids(m(on(lectures, "11/11"))).isEmpty)
    }

    @Test func workshopRangeMatchesTheWorkshopOnly() {
        #expect(ids(m(on(workshops, "04/11", "Workshop"))) == ["w1b"])
        #expect(!ids(m(on(lectures, "02/11"))).contains("w1b"))
    }

    @Test func updatedDateIsNotASessionDate() {
        let first = m(on(lectures, "05/10"))
        #expect(first.slides.map(\.content.id) == ["upd"] && first.slides.first?.confidence == .ordinal)
        #expect(!ids(m(on(lectures, "09/11"))).contains("upd"))
    }

    @Test func lectureOneStillMatchesByDate() {
        let g = timetable("GEOG1222", "Geographic Research", "Lecture", ["05/10", "12/10"])
        let l1 = content("g1", "Lecture 1 - Mon 5th Oct 2026, 10am, ER201", links: [slides("L1.pptx")])
        #expect(matchIn(g, [l1], on(g, "05/10")).slides.first?.confidence == .date)
        #expect(ids(matchIn(g, [l1], on(g, "12/10"))).isEmpty)
    }
}

// MARK: - Title reading

@Suite struct BbUpdatedDateTests {
    @Test func dropsTheDateKeepsTheNumber() {
        let t = resolve("Border Crises Lecture 1 Slides-Updated 9 Nov. 2026")
        #expect(t.ordinal == 1 && t.ordinalType == "lecture" && t.ordinalSeries == "crises lecture")
        #expect(t.date == nil)
    }

    @Test(arguments: ["Lecture 3 slides (revised: 12/11/2026)", "Reading list as of 5 October", "Notes v2 12 October",
                      "Handout UPLOADED on Monday 9 November", "Slides - posted - 9 Nov", "Slides version 3 9 Nov"])
    func coversOtherMarkers(title: String) {
        #expect(resolve(title).date == nil)
    }

    @Test func leavesRealSessionDatesAlone() {
        #expect(resolve("Monday, 9 November: Borders and Migration (Prof Ada Example)").date == "2026-11-09")
        #expect(resolve("Week 2 (12 October) - updated slides").date == "2026-10-12")
    }

    @Test func doesNotCalibrateWeeks() {
        #expect(calibrate([("Week 2 slides - updated 9 Nov", 2)]) == 11)
    }
}

@Suite struct BbSeriesNameTests {
    @Test func readsTheWordsBeforeTheNumber() {
        for (title, n, series) in [("Climate Lecture 7: Climate Interactive/Revision session", 7, "climate lecture"),
                                   ("Water Lecture 1: Hydrological Cycle", 1, "water lecture"), ("Lecture 2: Nature", 2, "lecture"),
                                   ("Week 3 Lecture 2", 2, "lecture"), ("Online Lecture 2", 2, "lecture")] {
            #expect(resolve(title).ordinal == n && resolve(title).ordinalSeries == series, "\(title)")
        }
    }

    @Test func readsNumberWordsAndRomanNumerals() {
        let three = resolve("Tutorial Three: Cinematic Landscapes")
        #expect(three.ordinal == 3 && three.ordinalType == "tutorial" && three.ordinalSeries == "tutorial")
        let one = resolve("2-6 November: Workshop I - Crisis of Democracy")
        #expect(one.ordinal == 1 && one.ordinalSeries == "workshop")
        #expect(resolve("Lecture in the field").ordinal == nil)
    }
}

@Suite struct BbMixedScaleTests {
    // A module teaching in university weeks 12-21 (5 Oct - 7 Dec).
    let term = ["2026-10-05", "2026-10-12", "2026-10-19", "2026-10-26", "2026-11-02", "2026-11-09", "2026-11-16",
                "2026-11-23", "2026-11-30", "2026-12-07"]
    func rows(_ labels: [Int]) -> [(String, Int?)] { labels.map { ("Week \($0)", $0) } }

    @Test func zeroWinsWhenMoreItemsLandInTeachingWeeks() {
        #expect(calibrate(rows([2, 14, 14]), days: term) == 0)
    }

    @Test func tieOrNoTimetableGivesZero() {
        #expect(calibrate(rows([2, 14]), days: term) == 0)
        #expect(calibrate(rows([2, 14])) == 0)
    }

    @Test func mostlyTeachingWeeksGivesEleven() {
        #expect(calibrate(rows([2, 3, 13]), days: term) == 11)
    }

    @Test func clearScalesAndDatedEvidence() {
        #expect(calibrate(rows([1, 11]), days: term) == 11)
        #expect(calibrate(rows([12, 20]), days: term) == 0)
        #expect(calibrate(rows([14, 14]) + [("Week 2 (12 October)", 2)], days: term) == 11)
    }
}

// MARK: - Matcher rules

@Suite struct BbRuleResolvedSessionTests {
    let lectures: [TimetableSession]
    let rows: [BbContent]

    init() {
        lectures = timetable("GEOG1222", "Introduction to Geographical Research", "Lecture", ["05/10", "12/10", "19/10", "26/10", "02/11"])
        let week12 = content("w12", "Week 12: Introduction (first week of classes): What is geography and how is it done? (Ada Example)",
                             kind: "folder", week: 12)
        let l1 = child(week12, "l1", "Lecture 1 - Mon 5th Oct 2026, 10am, ER201", kind: "folder")
        let l1doc = child(l1, "l1doc", "ultraDocumentBody", kind: "document")
        let fm = content("fm", "Weeks 13-15: Geographic Research (Francis Example)", kind: "folder", week: 13)
        let fm1 = child(fm, "fm1", "FM Lecture 1: What is Research?.pptx")
        let fm2 = child(fm, "fm2", "FM Lecture 2: Designing Research.pptx")
        let fm3 = child(fm, "fm3", "FM Lecture 3: Ethics & Power in Research.pptx")
        let rec12 = child(fm, "rec12", "12/10/2026 : GEOG1222/LECT/002, GEOG1232/LECT/002", kind: "tool")
        let rec19 = child(fm, "rec19", "19/10/2026 : GEOG1222/LECT/002, GEOG1232/LECT/002", kind: "tool")
        let video = child(fm, "video", "Video Recording", kind: "folder")
        let videoDoc = child(video, "videoDoc", "ultraDocumentBody", kind: "document")
        rows = [week12, l1, l1doc, fm, fm1, fm2, fm3, rec12, rec19, video, videoDoc]
    }

    func at(_ day: String) -> BBM.SessionMatch { matchIn(lectures, rows, on(lectures, day)) }

    @Test func eachDeckAndRecordingLandsOnOneLecture() {
        #expect(ids(at("05/10")) == ["l1doc"])
        #expect(ids(at("12/10")).sorted() == ["fm1", "rec12", "videoDoc"])
        #expect(ids(at("19/10")).sorted() == ["fm2", "rec19", "videoDoc"])
        #expect(ids(at("26/10")).sorted() == ["fm3", "videoDoc"])
        #expect(ids(at("02/11")).isEmpty)
    }

    @Test func confidences() {
        let by = Dictionary(uniqueKeysWithValues: all(at("12/10")).map { ($0.content.id, "\($0.confidence) \($0.inferred)") })
        #expect(by == ["rec12": "date false", "fm1": "ordinal true", "videoDoc": "week false"])
    }

    @Test func prefixNamesItsOwnSeries() {
        let built = index(rows, sessions: lectures)
        #expect(built.series["lecture|lecture"] == .init(offset: 0, source: .dated))
        #expect(built.series["lecture|fm lecture"] == .init(offset: 1, source: .cumulative))
        let row = { (id: String) in built.rows.first { $0.content.id == id }! }
        #expect(row("rec12").pinned == .date && !row("rec12").byWeek)
        #expect(row("fm1").pinned == .ordinal && !row("fm1").byWeek)
        #expect(row("videoDoc").byWeek && row("videoDoc").pinned == nil)
    }

    @Test func dateWinsOverANumber() {
        let odd = content("odd", "Lecture 3 - Mon 5th Oct 2026", links: [slides("L3.pptx")])
        #expect(ids(matchIn(lectures, [odd], on(lectures, "05/10"))) == ["odd"])
        #expect(ids(matchIn(lectures, [odd], on(lectures, "19/10"))).isEmpty)
    }
}

@Suite struct BbRuleCourseworkTests {
    @Test func essayStaysOffTheTutorialActivitiesStayOn() {
        let tutorials = timetable("GEOG1061", "Planet Under Pressure", "Tutorial", ["13/11", "27/11"])
        let area = content("area", "Assignments and Feedback (including info about Tutorials 1 & 2 and Summative Essay)", kind: "lesson")
        let essay = child(area, "essay", "Summative Essay due 16th February 2027 by 2pm (CMP002/ESFN41)", kind: "tool")
        let t1 = child(area, "t1", "Tutorial 1 activities", kind: "folder")
        let t1doc = child(t1, "t1doc", "ultraDocumentBody", kind: "document")
        let reading = child(area, "rd", "Reading for Term 1 Tutorials", kind: "folder")
        let readingDoc = child(reading, "rddoc", "ultraDocumentBody", kind: "document")
        let rows = [area, essay, t1, t1doc, reading, readingDoc]
        let aiRows = [ai(essay, role: "task", date: "2027-02-16"), ai(t1doc, role: "task", type: "tutorial"),
                      ai(readingDoc, role: "reading", type: "tutorial")]
        let first = matchIn(tutorials, rows, on(tutorials, "13/11", "Tutorial"), ai: aiRows)
        #expect(ids(first) == ["rddoc", "t1doc"])
        #expect(first.other.first?.confidence == .ordinal)
        #expect(ids(matchIn(tutorials, rows, on(tutorials, "27/11", "Tutorial"), ai: aiRows)) == ["rddoc"])
        let built = index(rows, ai: aiRows, sessions: tutorials)
        let row = { (id: String) in built.rows.first { $0.content.id == id }! }
        #expect(row("essay").coursework && !row("t1doc").coursework && !row("rddoc").coursework)
    }

    @Test func formativeEssayIsNotOnTheDayBefore() {
        let lectures = timetable("GEOG1081", "Physical Geography", "Lecture", ["16/11", "18/11", "23/11", "25/11"])
        let area = content("af", "Assignments and Feedback", kind: "lesson")
        let essay = child(area, "fe", "Formative Essay due 24th November 2026 by 2pm", kind: "tool")
        let aiRows = [ai(essay, role: "task", date: "2026-11-24")]
        for s in lectures { #expect(ids(matchIn(lectures, [area, essay], s, ai: aiRows)).isEmpty) }
    }

    @Test func postsAndSubmissionPointsStayOff() {
        let lectures = timetable("GEOG1241", "Geographies of Crisis", "Lecture", ["02/11", "09/11", "16/11"])
        let monday = content("mon", "Monday, 9 November: Borders and Migration (Prof Ada Example)", kind: "lesson")
        let prep = child(monday, "prep", "Preparation Task for Monday", kind: "folder")
        let prepDoc = child(prep, "prepDoc", "ultraDocumentBody", kind: "document")
        let post = content("post", "Formative Discussion Post I, due 13 November", kind: "lesson")
        let testing = child(post, "testing", "Formative 1: Testing a Response to the Crisis of Democracy", kind: "folder")
        let testingDoc = child(testing, "testingDoc", "ultraDocumentBody", kind: "document")
        let point = child(post, "point", "Formative Discussion Post I - Submission Point", kind: "other")
        let posts10 = content("p10", "Formative Discussion Posts Due 10 November", kind: "lesson")
        let instr = child(posts10, "instr", "FORMATIVE 1 INSTRUCTIONS", kind: "folder")
        let instrDoc = child(instr, "instrDoc", "ultraDocumentBody", kind: "document")
        let submit = content("submit", "Pollution Crisis Formative Discussion--Submit Group Responses Here", kind: "other")
        let rows = [monday, prep, prepDoc, post, testing, testingDoc, point, posts10, instr, instrDoc, submit]
        let aiRows = [ai(testingDoc, role: "task", date: "2026-11-13"), ai(point, role: "task", date: "2026-11-13"),
                      ai(instrDoc, role: "task", date: "2026-11-10")]
        #expect(ids(matchIn(lectures, rows, on(lectures, "09/11"), ai: aiRows)) == ["prepDoc"])
        for s in lectures {
            let found = ids(matchIn(lectures, rows, s, ai: aiRows))
            for id in ["testingDoc", "point", "instrDoc", "submit"] { #expect(!found.contains(id)) }
        }
    }

    @Test func assignmentShowsOnItsUnitsDayNeverByAi() {
        let workshops = timetable("GEOG1241", "Geographies of Crisis", "Workshop", ["02/11", "30/11"])
        let unit = content("ws", "2-6 November: Workshop I - Crisis of Democracy", kind: "lesson")
        let task = child(unit, "task", "Workshop I group task", kind: "assignment")
        let loose = content("loose", "Workshop discussion", kind: "discussion", week: 21)
        let aiRows = [ai(loose, role: "task", date: "2026-11-30")]
        #expect(ids(matchIn(workshops, [unit, task, loose], on(workshops, "02/11", "Workshop"), ai: aiRows)) == ["task"])
        #expect(ids(matchIn(workshops, [unit, task, loose], on(workshops, "30/11", "Workshop"), ai: aiRows)).isEmpty)
    }
}

@Suite struct BbRuleHeadingNumberTests {
    @Test func readsHeadings() {
        for (title, n, series) in [("Lecture 11: Introducing Landscape", 11, "lecture"),
                                   ("Climate Lecture 3: Water in the Atmosphere", 3, "climate lecture"),
                                   ("FM Lecture 2: Designing Research.pptx", 2, "fm lecture"),
                                   ("Border Crises Lecture 1 Slides-Updated 9 Nov. 2026", 1, "crises lecture"),
                                   ("1. Lecture 4: Rivers", 4, "lecture")] {
            #expect(resolve(title).ordinal == n && resolve(title).ordinalSeries == series, "\(title)")
        }
        for (title, n, type) in [("Tutorial 1: Theory Goes Wild", 1, "tutorial"), ("Tutorial Three: Cinematic Landscapes", 3, "tutorial"),
                                 ("Workshop I - Crisis of Democracy", 1, "workshop"), ("L3 slides", 3, "lecture")] {
            #expect(resolve(title).ordinal == n && resolve(title).ordinalType == type, "\(title)")
        }
    }

    @Test func fileNameTakesTheUnitsNumber() {
        let t = resolve("HG_2_Nature_SLIDES.pptx", path: ["Block 2: Nature (Dr Ivan Example)", "Lecture 2: Nature"])
        #expect(t.ordinal == 2 && t.ordinalType == "lecture" && t.via == .ancestor)
    }

    @Test func neverFromPluralsBracketsOrMidSentence() {
        for title in ["Assignments and Feedback (including info about Tutorials 1 & 2 and Summative Essay)", "Reading list (Tutorial 2)",
                      "Week 16: Quantitative Methods lecture and Practical 1 (Nick Example)",
                      "Notes we discussed after the lecture 3 weeks ago", "Lectures 1-3 readings"] {
            #expect(resolve(title).ordinal == nil, "\(title)")
        }
        #expect(resolve("ultraDocumentBody", path: ["Assignments and Feedback (including info about Tutorials 1 & 2 and Summative Essay)",
                                                    "Reading for Term 1 Tutorials"]).ordinal == nil)
    }

    @Test func ownAiOrdinalPlacesASessionFile() {
        let lectures = timetable("GEOG1061", "Planet Under Pressure", "Lecture",
                                 ["05/10", "12/10", "19/10", "26/10", "02/11", "09/11", "16/11"])
        let block2 = content("b2", "Block 2 - Biodiversity Under Pressure", kind: "lesson")
        let week6 = child(block2, "w6", "Week 6 (Nov 10) - Biodiversity: Threats & Challenges", kind: "folder")
        let s6 = child(week6, "s6", "Session 6_Biodiversity Under Pressure_Student_2627.pptx")
        let rows = [block2, week6, s6]
        let aiRows = [ai(s6, role: "slides", type: "lecture", ordinal: 6)]
        let m = matchIn(lectures, rows, on(lectures, "09/11"), ai: aiRows)
        #expect(m.slides.map(\.content) == [s6] && m.slides.first?.confidence == .ordinal)
        for s in lectures where s != on(lectures, "09/11") { #expect(ids(matchIn(lectures, rows, s, ai: aiRows)).isEmpty) }
    }
}

@Suite struct BbRuleAiAdminTests {
    @Test func pageInsideALectureShowsUnderOther() {
        let lectures = timetable("GEOG1071", "Human Geography", "Lecture", [
            "06/10", "13/10", "15/10", "20/10", "22/10", "27/10", "29/10", "03/11", "05/11", "10/11", "12/11", "17/11"])
        let block = content("land", "Block 2: Landscape (Dr Marijn Example)", kind: "lesson")
        let l11 = child(block, "l11", "Lecture 11: Introducing Landscape", kind: "folder")
        let inner = child(l11, "l11in", "Lecture 11: Introducing Landscape", kind: "folder")
        let doc = child(inner, "l11doc", "ultraDocumentBody", kind: "document")
        let qa = child(block, "qa", "Landscape Q&A", kind: "other")
        let rows = [block, l11, inner, doc, qa]
        let aiRows = rows.map {
            ai($0, role: "admin", type: $0.id == "land" || $0.id == "qa" ? nil : "lecture", ordinal: $0.id.hasPrefix("l11") ? 11 : nil)
        }
        let m = matchIn(lectures, rows, on(lectures, "12/11"), ai: aiRows)
        #expect(m.other.map(\.content) == [doc])
        #expect(m.other.first?.role == "admin" && m.other.first?.confidence == .ordinal)
        #expect(m.other.first?.label == "Lecture 11: Introducing Landscape")
        #expect(all(m).count == 1)
    }

    @Test func adminBodyShowsByDate() {
        let lectures = timetable("GEOG1241", "Geographies of Crisis", "Lecture", ["12/10", "19/10", "26/10"])
        let unit = content("u19", "Monday 19 October: Understanding the Crisis of Democracy (Prof. Noam Example)", kind: "folder")
        let body = child(unit, "u19doc", "ultraDocumentBody", kind: "document")
        let aiRows = [ai(unit, role: "admin", date: "2026-10-19"), ai(body, role: "admin")]
        let m = matchIn(lectures, [unit, body], on(lectures, "19/10"), ai: aiRows)
        #expect(m.other.map(\.content) == [body])
        #expect(m.other.first?.confidence == .date && m.other.first?.label == unit.title)
        #expect(ids(matchIn(lectures, [unit, body], on(lectures, "26/10"), ai: aiRows)).isEmpty)
    }

    @Test func adminPagesNeverMatch() {
        let lectures = timetable("GEOG1071", "Human Geography", "Lecture", ["12/10", "13/10"])
        let unit = content("n2", "Lecture 2: Nature", kind: "folder")
        let notice = content("notice", "Room change notice", kind: "document", week: 13)
        let qa = child(unit, "nqa", "Nature Block Q&A", kind: "other")
        let board = child(unit, "board", "Discussion Board: Assessment Queries", kind: "other")
        let help = child(unit, "help", "Help (Default information)", kind: "folder")
        let helpDoc = child(help, "helpDoc", "ultraDocumentBody", kind: "document")
        let staff = child(unit, "staff", "Staff contacts", kind: "folder")
        let staffDoc = child(staff, "staffDoc", "ultraDocumentBody", kind: "document")
        let deck = child(unit, "deck", "HG_2_Nature_SLIDES.pptx", links: [slides("HG_2_Nature_SLIDES.pptx")])
        let rows = [unit, notice, qa, board, help, helpDoc, staff, staffDoc, deck]
        let aiRows = [ai(notice, role: "admin")]
        #expect(ids(matchIn(lectures, rows, on(lectures, "13/10"), ai: aiRows)) == ["deck"])
        #expect(ids(matchIn(lectures, rows, on(lectures, "12/10"), ai: aiRows)).isEmpty)
    }
}

@Suite struct BbRuleEmptyUnitTests {
    @Test func emptyFolderStandsForItself() {
        let lectures = timetable("GEOG1071", "Human Geography", "Lecture", [
            "06/10", "13/10", "15/10", "20/10", "22/10", "27/10", "29/10", "03/11", "05/11", "10/11", "12/11", "17/11"])
        let block = content("land", "Block 2: Landscape (Dr Marijn Example)", kind: "lesson")
        let l12 = child(block, "l12", "Lecture 12: Ways of Seeing", kind: "folder")
        let m = matchIn(lectures, [block, l12], on(lectures, "17/11"), ai: [ai(l12, role: "admin", type: "lecture", ordinal: 12)])
        #expect(m.other == [BBM.MatchedContent(content: l12, role: "other", href: l12.url, label: "Lecture 12: Ways of Seeing", confidence: .ordinal)])
        #expect(m.slides.isEmpty)
    }

    @Test func emptyLessonCalledSlidesIsOther() {
        let lectures = timetable("GEOG1241", "Geographies of Crisis", "Lecture", ["09/11", "16/11"])
        let unit = content("u16", "Monday, 16 November: Understanding Border Crises (Prof Ada Example)", kind: "lesson")
        let m = matchIn(lectures, [unit], on(lectures, "16/11"), ai: [ai(unit, role: "slides", type: "lecture", date: "2026-11-16")])
        #expect(m.slides.isEmpty)
        #expect(m.other.map(\.content) == [unit])
        #expect(m.other.first?.confidence == .date && m.other.first?.href == unit.url)
    }
}

@Suite struct BbRuleHiddenTests {
    let lectures: [TimetableSession]
    let deck: BbContent
    let rows: [BbContent]

    init() {
        lectures = timetable("GEOG1241", "Geographies of Crisis", "Lecture", ["09/11", "16/11"])
        let unit = content("mon", "Monday, 9 November: Borders and Migration (Prof Ada Example)", kind: "lesson")
        deck = child(unit, "deck", "Border Crises Lecture 1 Slides-Updated 9 Nov. 2026", links: [slides("BC1.pptx")])
        rows = [unit, deck, child(unit, "read", "Linking Democracy and Borders", kind: "other")]
    }
    var nine: TimetableSession { on(lectures, "09/11") }

    @Test func hiddenItemMovesToHidden() {
        let m = matchIn(lectures, rows, nine, overrides: [hide(nine, deck)])
        #expect(ids(m) == ["read"])
        #expect(m.hidden.map(\.content) == [deck])
        #expect(m.hidden.first?.confidence == .date && m.hidden.first?.role == "slides")
    }

    @Test func hideForANonMatchListsNothing() {
        let sixteen = on(lectures, "16/11")
        #expect(matchIn(lectures, rows, sixteen, overrides: [hide(sixteen, deck)]).hidden.isEmpty)
        #expect(matchIn(lectures, rows, nine).hidden.isEmpty)
    }

    @Test func hiddenAttachmentKeepsAttached() {
        let extra = content("extra", "Field course guide", kind: "document")
        let m = matchIn(lectures, rows + [extra], nine, overrides: [attach(nine, extra), hide(nine, extra)])
        #expect(!ids(m).contains("extra"))
        #expect(m.hidden.map(\.content) == [extra] && m.hidden.first?.confidence == .attached)
    }
}

@Suite struct BbGenericSessionTests {
    @Test func dropInShowsOnTheOnlineSessionOnly() {
        let sessions = timetable("GEOG1241", "Geographies of Crisis", "Lecture", ["19/10", "26/10"])
            + timetable("GEOG1241", "Geographies of Crisis", "Online Session", ["20/10"])
        let dropIn = content("drop", "Tuesday, 20 October: Democratic Crises drop-in session with Prof. Example", kind: "folder")
        let body = child(dropIn, "dropDoc", "ultraDocumentBody", kind: "document")
        let aiRows = [ai(dropIn, role: "admin", type: "tutorial", date: "2026-10-20"), ai(body, role: "admin")]
        #expect(ids(matchIn(sessions, [dropIn, body], on(sessions, "20/10", "Online Session"), ai: aiRows)) == ["dropDoc"])
        #expect(ids(matchIn(sessions, [dropIn, body], on(sessions, "19/10"), ai: aiRows)).isEmpty)
        #expect(ids(matchIn(sessions, [dropIn, body], on(sessions, "26/10"), ai: aiRows)).isEmpty)
    }
}

// MARK: - Matching gaps

@Suite struct BbRuleRecordingDateTests {
    let lectures: [TimetableSession]
    let week12: BbContent
    let rows: [BbContent]

    init() {
        lectures = timetable("GEOG1081", "Physical Geography", "Lecture", [
            "05/10", "07/10", "12/10", "14/10", "19/10", "21/10", "26/10", "02/11", "04/11", "09/11", "11/11", "16/11", "18/11"])
        let w12 = content("wk12", "Week 12: Introduction Lecture", kind: "folder", week: 12)
        week12 = w12
        let intro = page(w12, "intro", "Introduction Lecture: Introduction to Physical Geography", [
            slides("GEOG1081_PG_Intro.pptx"), file("GEOG1081_PG_Intro.pdf"), panopto("05/10/2026 : Physical Geography")])
        let block1 = content("b1", "Block 1: Climate", kind: "folder")
        let climate = ["The Climate System", "Global Energy Cascade", "Water in the Atmosphere", "Atmospheric Circulation",
                       "Oceans and Climate", "Climate Variability", "Revision session"].enumerated().flatMap { i, topic in
            page(block1, "c\(i + 1)", "Climate Lecture \(i + 1): \(topic)", [slides("Climate Lecture \(i + 1).pptx")])
        }
        let block2 = content("b2", "Block 2: Water and Water Resources", kind: "folder")
        let recorded = ["04/11/2026", "09/11/2026", "11/11/2026"]
        let water = ["Hydrological Cycle", "How water structures the British landscape", "Causes and consequences of flooding",
                     "River Flow and Sediment Transport", "Solutes and Anthropogenic Sediment"].enumerated().flatMap { i, topic in
            page(block2, "w\(i + 1)", "Water Lecture \(i + 1): \(topic)",
                 [slides("Water_\(i + 1)_RJH_26.pptx")] + (i < recorded.count ? [panopto("\(recorded[i]) : Physical Geography")] : []))
        }
        rows = [w12] + intro + [block1] + climate + [block2] + water
    }

    func at(_ day: String) -> BBM.SessionMatch { matchIn(lectures, rows, on(lectures, day)) }
    func days(_ links: [BbLink]) -> [String] {
        let item = child(week12, "loose", "Introductory material", kind: "document", links: links)
        return lectures.filter { ids(matchIn(lectures, [week12, item], $0)).contains("loose") }.map { $0.start.jsSlice(5, 10) }
    }

    @Test func introductionLectureIsOnItsRecordingDayOnly() {
        #expect(ids(at("05/10")) == ["introdoc"])
        #expect(all(at("05/10")).first?.confidence == .date)
        #expect(ids(at("07/10")) == ["c1doc"])
    }

    @Test func recordingsDateTheirSeries() {
        let built = index(rows, sessions: lectures)
        #expect(built.series["lecture|water lecture"] == .init(offset: 8, source: .dated))
        #expect(built.series["lecture|climate lecture"] == .init(offset: 1, source: .cumulative))
        #expect(ids(at("04/11")) == ["w1doc"] && all(at("04/11")).first?.confidence == .date)
        let fifth = all(at("18/11"))
        #expect(fifth.map(\.content.id) == ["w5doc"] && fifth.first?.confidence == .ordinal && fifth.first?.inferred == false)
    }

    @Test func reusedRecordingIsIgnored() {
        #expect(days([panopto("07/10/2026 : Physical Geography"), panopto("08/10/2025 : Physical Geography")]) == ["10-07"])
        #expect(days([panopto("08/10/2025 : Physical Geography")]) == ["10-05", "10-07"])
    }

    @Test func recordingsOfTwoSessionsLeaveItOnItsWeek() {
        #expect(days([panopto("05/10/2026 : Physical Geography"), panopto("07/10/2026 : Physical Geography")]) == ["10-05", "10-07"])
    }

    @Test func onlyAPanoptoLinkNamedAfterItsDateCounts() {
        #expect(days([file("07/10/2026 notes.pdf")]) == ["10-05", "10-07"])
        #expect(days([panopto("Welcome video (recorded 07/10/2026)")]) == ["10-05", "10-07"])
    }

    @Test func courseworkIsNeverDatedByARecording() {
        let area = content("af", "Assignments and Feedback", kind: "lesson")
        let guidance = page(area, "guide", "Formative Essay", [panopto("07/10/2026 : Physical Geography")])
        for s in lectures { #expect(ids(matchIn(lectures, [area] + guidance, s)).isEmpty) }
    }
}

@Suite struct BbRuleTwoKindsTests {
    let sessions: [TimetableSession]
    let rows: [BbContent]
    let aiRows: [BbContentAi]
    static let week16Title = "Week 16: Quantitative Methods lecture and Practical 1 (Nick Example)"

    init() {
        sessions = timetable("GEOG1222", "Introduction to Geographical Research", "Lecture", ["02/11", "16/11"])
            + timetable("GEOG1222", "Introduction to Geographical Research", "Practical", ["05/11", "12/11", "19/11"])
        let week16 = content("w16", Self.week16Title, kind: "lesson", week: 16)
        let handout = child(week16, "handout", "igr_stats_1_NJC.doc", links: [file("igr_stats_1_NJC.doc")])
        let deck = child(week16, "deck", "Lecture slides", links: [slides("igr_descriptive.pptx")])
        let rivers = child(week16, "rivers", "riversdata.xlsx", links: [file("riversdata.xlsx")])
        let video = page(week16, "video", "Video of lecture", [panopto("02/11/2026 : GEOG1222/LECT/003, GEOG1232/LECT/003")])
        let week17 = content("w17", "Week 17 Quantitative Practical II (Nick Example)", kind: "lesson", week: 17)
        let derwent = child(week17, "derwent", "derwent.xlsx", links: [file("derwent.xlsx")])
        let stats2 = child(week17, "stats2", "igr_stats_2_2026.doc", links: [file("igr_stats_2_2026.doc")])
        rows = [week16, handout, deck, rivers] + video + [week17, derwent, stats2]
        // As classified live: the AI called everything in the week 16 unit a lecture item.
        aiRows = [ai(week16, role: "admin", uniWeek: 16, type: "lecture"), ai(handout, role: "handout", uniWeek: 16, type: "lecture"),
                  ai(deck, role: "slides", uniWeek: 16, type: "lecture"), ai(rivers, role: "handout", uniWeek: 16, type: "lecture")]
            + video.map { ai($0, role: "recording", uniWeek: 16, type: "lecture") }
            + [ai(week17, role: "admin", uniWeek: 17, type: "practical"), ai(derwent, role: "handout", uniWeek: 17, type: "practical"),
               ai(stats2, role: "handout", uniWeek: 17, type: "practical")]
    }

    func at(_ day: String, _ type: String = "Lecture") -> [String] {
        ids(matchIn(sessions, rows, on(sessions, day, type), ai: aiRows)).sorted()
    }

    @Test func practicalOneGetsHandoutAndData() {
        #expect(at("05/11", "Practical") == ["handout", "rivers"])
        #expect(at("02/11") == ["deck", "handout", "rivers", "videodoc"])
    }

    @Test func unitNamingOneKindKeepsIt() {
        #expect(at("12/11", "Practical") == ["derwent", "stats2"])
        #expect(at("16/11").isEmpty)
        #expect(at("19/11", "Practical").isEmpty)
    }

    @Test func aiTypeNeverPicksBetweenTwo() {
        let lecture = aiRow(type: "lecture")
        #expect(resolve("igr_stats_1_NJC.doc", path: [Self.week16Title], week: 16, ai: lecture).sessionType == nil)
        #expect(resolve("igr_stats_1_NJC.doc", path: ["Week 16: Quantitative Methods"], week: 16, ai: lecture).sessionType == "lecture")
    }
}

@Suite struct BbRuleTermTests {
    let tutorial1: TimetableSession
    let tutorial2: TimetableSession
    let lectures: [TimetableSession]
    let sessions: [TimetableSession]
    let rows: [BbContent]
    let aiRows: [BbContentAi]

    init() {
        func at(_ type: String, _ start: String) -> TimetableSession {
            session(start, code: "GEOG1061", type: type, name: "Planet Under Pressure")
        }
        let t1 = at("Tutorial", "2026-11-13T10:00:00Z"), t2 = at("Tutorial", "2027-01-29T10:00:00Z")
        tutorial1 = t1
        tutorial2 = t2
        lectures = [at("Lecture", "2026-10-12T10:00:00Z"), at("Lecture", "2026-11-09T10:00:00Z"), at("Lecture", "2027-01-25T10:00:00Z")]
        sessions = (lectures + [t1, t2]).sorted { $0.start < $1.start }
        let area = content("area", "Assignments and Feedback (including info about Tutorials 1 & 2 and Summative Essay)", kind: "lesson")
        let reading = page(area, "rd", "Reading for Term 1 Tutorials")
        let activities = page(area, "t1", "Tutorial 1 activities")
        let essay = child(area, "essay", "Summative Essay due 16th February 2027 by 2pm (CMP002/ESFN41)", kind: "assignment")
        // The course labels teaching weeks (offset 11): a term is never shifted by it.
        let block = content("b12", "BLOCK 1.2, DRB, Week 2 (12 October)", kind: "folder", week: 2)
        rows = [area] + reading + activities + [essay, block]
        aiRows = reading.map { ai($0, role: "reading", type: "tutorial") }
    }

    func m(_ s: TimetableSession) -> BBM.SessionMatch { matchIn(sessions, rows, s, ai: aiRows) }

    @Test func readingIsOnTheTermOneTutorial() {
        let first = m(tutorial1)
        #expect(first.readings.map(\.label) == ["Reading for Term 1 Tutorials"])
        #expect(first.readings.first?.confidence == .week)
        #expect(ids(first) == ["rddoc", "t1doc"])
        #expect(ids(m(tutorial2)).isEmpty)
        for s in lectures { #expect(!ids(m(s)).contains("rddoc")) }
    }

    @Test func termIsReadInUniversityWeeks() {
        let built = index(rows, ai: aiRows, sessions: sessions)
        #expect(built.weekOffset == 11)
        let t = built.rows.first { $0.content.id == "rddoc" }?.target
        #expect(t?.sessionType == "tutorial" && t?.uniWeek == 12 && t?.uniWeekEnd == 23 && t?.via == .own)
    }

    @Test func readsLaterTermsAndPassesThemDown() {
        let two = resolve("Term 2 seminar readings", offset: 11)
        #expect(two.sessionType == "seminar" && two.uniWeek == 24 && two.uniWeekEnd == 38)
        let epiphany = resolve("Epiphany Tutorials", offset: 11)
        #expect(epiphany.sessionType == "tutorial" && epiphany.uniWeek == 24 && epiphany.uniWeekEnd == 38)
        let easter = resolve("Easter term workshops", offset: 11)
        #expect(easter.sessionType == "workshop" && easter.uniWeek == 39 && easter.uniWeekEnd == 52)
        let down = resolve("Chapter 3.pdf", path: ["Term 1 Tutorials"], offset: 11)
        #expect(down.sessionType == "tutorial" && down.uniWeek == 12 && down.uniWeekEnd == 23 && down.via == .ancestor)
    }

    @Test func termWithNoKindPlacesNothing() {
        #expect(resolve("IGR - Term 1 Handbook - 26/27 (includes module schedule for Term 1)", offset: 11).uniWeek == nil)
        #expect(resolve("Discussion Board: Term 1 Group Summative Assessment queries", offset: 11).uniWeek == nil)
        #expect(resolve("Easter vacation reading for tutorials", offset: 11).uniWeek == nil)
        #expect(resolve("Lecture notes", path: ["Term 1 Tutorials"], offset: 11).uniWeek == nil)
    }

    @Test func weekDateOrNumberBeatsTheTerm() {
        let narrow = resolve("Week 6 reading for Term 1 Tutorials", offset: 11)
        #expect(narrow.sessionType == "tutorial" && narrow.uniWeek == 17 && narrow.uniWeekEnd == nil)
        let dated = resolve("Term 1 tutorial reading for 13 November", offset: 11)
        #expect(dated.date == "2026-11-13" && dated.uniWeek == nil)
        let numbered = resolve("Tutorial 2 reading (Term 1)", offset: 11)
        #expect(numbered.ordinal == 2 && numbered.ordinalType == "tutorial" && numbered.uniWeek == nil)
    }
}

// MARK: - Table rows

@Suite struct BbSessionRowsTests {
    let lecture = session("2026-10-05T10:00:00Z")
    let row = content("wk", "Week 12: Introduction Lecture", kind: "lesson", week: 12)
    func run(_ courses: [BbCourse], weekOne setting: String? = nil) -> BBM.SessionBlackboard {
        BBM.session(lecture, timetable: [lecture], courses: courses, contents: [row], ai: [], keyDates: [], overrides: [],
                  weekOneStart: setting)
    }

    @Test func picksTheMostRecentLiveCourseAndDerivesWeekOne() {
        let old = BbCourse(id: "old", lastSeenAt: "2025-01-01", moduleCode: "GEOG1081")
        let now = BbCourse(id: "course", lastSeenAt: "2026-10-01", moduleCode: "GEOG1081")
        let gone = BbCourse(id: "gone", lastSeenAt: "2026-11-01", moduleCode: "GEOG1081", removedAt: "2026-11-02")
        let r = run([old, gone, now])
        #expect(r.course?.id == "course" && r.error == nil)
        #expect(r.match.map(ids) == ["wk"] && r.match?.uniWeek == 12)
    }

    @Test func noCourseForTheModule() {
        #expect(run([BbCourse(id: "course", moduleCode: "GEOG1222")]) == BBM.SessionBlackboard())
    }
}

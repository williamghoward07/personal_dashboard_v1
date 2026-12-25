import Foundation
import Testing
@testable import StudyKit

private func course(_ id: String, _ code: String?, _ name: String? = nil) -> BbCourse {
    BbCourse(id: id, moduleCode: code, name: name ?? "Course \(id)")
}
private func row(_ id: String, course: String = "c1", posted: String? = "2026-11-10T09:00:00Z", body: String? = "Body",
                 read: String? = nil) -> BbAnnouncement {
    BbAnnouncement(id: id, bodyText: body, courseId: course, firstSeenAt: "2026-11-11T09:00:00Z", postedAt: posted,
                   readAt: read, title: "Title", url: "https://bb/x")
}
private let courses = [course("c1", "GEOG1081"), course("c2", nil, "Careers"), course("c3", "GEOG1091")]

struct WorkAnnouncementsTests {
    @Test func collapsesWhitespace() { #expect(WorkLogic.excerpt("  Hello\n\n  there   world ") == "Hello there world") }
    @Test func emptyForNoBody() {
        #expect(WorkLogic.excerpt(nil) == "")
        #expect(WorkLogic.excerpt("   ") == "")
    }
    @Test func cutsAtAWord() {
        let out = WorkLogic.excerpt("The quick brown fox jumps over the lazy dog and keeps running", max: 30)
        #expect(out == "The quick brown fox jumps over…")
        #expect(out.utf16.count <= 31)
    }
    @Test func hardCutsAndDropsPunctuation() {
        #expect(WorkLogic.excerpt("abcdefghijklmnopqrstuvwxyz", max: 10) == "abcdefghij…")
        #expect(WorkLogic.excerpt("One, two, three, four, five, six", max: 15) == "One, two, three…")
    }
    @Test func joinsAndSorts() {
        let views = WorkLogic.announcementViews(
            [row("a", posted: "2026-11-01T09:00:00Z"), row("b", course: "c2", posted: "2026-11-12T09:00:00Z"),
             row("c", course: "c3", posted: "2026-11-05T09:00:00Z", read: "2026-11-06T00:00:00Z")], courses: courses)
        #expect(views.map(\.id) == ["b", "c", "a"])
        #expect(views[0].moduleCode == nil && views[0].courseName == "Careers" && !views[0].read)
        #expect(views[1].moduleCode == "GEOG1091" && views[1].read)
    }
    @Test func fallsBackToFirstSeen() {
        let views = WorkLogic.announcementViews([row("a", posted: nil), row("z", course: "gone")], courses: courses)
        #expect(views.count == 1)
        #expect(views[0].postedAt == "2026-11-11T09:00:00Z")
    }
    @Test func nullBody() { #expect(WorkLogic.announcementViews([row("a", body: nil)], courses: courses)[0].bodyText == "") }

    private func view(_ id: String, _ code: String? = nil, read: Bool = false, posted: String? = nil) -> WorkLogic.AnnouncementView {
        .init(id: id, courseId: "c", moduleCode: code, courseName: "Careers", title: "t", postedAt: posted, read: read)
    }
    @Test func missingDaysLast() {
        let list = [view("b"), view("a", posted: "2026-11-01T00:00:00Z"), view("c", posted: "2026-11-01T00:00:00Z")]
        #expect(WorkLogic.newestFirst(list).map(\.id) == ["a", "c", "b"])
    }
    @Test func unreadModuleAndSource() {
        let list = [view("a", "GEOG1081"), view("b", "GEOG1081", read: true), view("c")]
        #expect(WorkLogic.unreadCount(list) == 2)
        #expect(WorkLogic.unreadCount([]) == 0)
        #expect(WorkLogic.forModule(list, "GEOG1081").map(\.id) == ["a", "b"])
        #expect(WorkLogic.forModule(list, "GEOG9999") == [])
        #expect(WorkLogic.announcementSource(list[0]) == "GEOG1081")
        #expect(WorkLogic.announcementSource(list[2]) == "Careers")
    }
    @Test func postedDay() {
        let now = at("2026-11-13T12:00:00Z")
        #expect(WorkLogic.postedDayLabel("2026-11-13T00:30:00Z", now: now) == "Today")
        #expect(WorkLogic.postedDayLabel("2026-11-12T23:59:00Z", now: now) == "Yesterday")
        #expect(WorkLogic.postedDayLabel("2026-11-02T09:00:00Z", now: now) == "2 Nov")
        #expect(WorkLogic.postedDayLabel("2025-12-24T09:00:00Z", now: now) == "24 Dec 2025")
        #expect(WorkLogic.postedDayLabel(nil, now: now) == "")
        #expect(WorkLogic.postedDayLabel("nope", now: now) == "")
    }
    @Test func text() {
        #expect(WorkLogic.stripNul("a\0b\0") == "ab")
        #expect(WorkLogic.safeClip("abc", 5) == "abc")
        #expect(WorkLogic.safeClip("ab😀", 3) == "ab")
        #expect(WorkLogic.safeClip("ab😀", 4) == "ab😀")
        #expect(WorkLogic.safeClip(String(repeating: "x", count: 19_999) + "😀", 20_000).utf16.count == 19_999)
        #expect(WorkLogic.cleanText("a\0bc") == "abc")
        #expect(WorkLogic.cleanText("ab😀", max: 3) == "ab")
    }
}

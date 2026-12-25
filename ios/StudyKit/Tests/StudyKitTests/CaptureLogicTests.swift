import Foundation
import Testing
@testable import StudyKit

private func act(_ title: String = "Do it", _ date: JSONValue = nil, _ time: JSONValue = nil) -> JSONValue {
    ["title": .string(title), "due_date": date, "due_time": time, "notes": nil]
}
private func todo(_ title: String = "Do it", _ date: JSONValue = nil, _ time: JSONValue = nil) -> JSONValue {
    ["kind": "todo", "act": act(title, date, time)]
}
private func run(_ drafts: [JSONValue]) -> [CaptureDraft] {
    CaptureLogic.normaliseDrafts(["drafts": .array(drafts)], candidateIds: ["p1"]).drafts
}
private func log(_ summary: String, _ extra: [String: JSONValue] = [:], match: JSONValue = nil) -> JSONValue {
    var i: [String: JSONValue] = ["summary": .string(summary)]
    i.merge(extra) { $1 }
    return ["kind": "log_interaction", "interaction": .object(i), "person_match": match]
}
private func draft(_ title: String) -> CaptureDraft { CaptureDraft(kind: .todo, act: .init(title: title)) }

struct CaptureNormaliseTests {
    @Test func junk() {
        for input: JSONValue in [nil, "x", [:], ["drafts": "no"]] {
            #expect(CaptureLogic.normaliseDrafts(input, candidateIds: []).drafts.isEmpty)
        }
    }
    @Test func dropsUnknownAndEmpty() {
        #expect(run([["kind": "reminder", "act": act()]]).isEmpty)
        #expect(run([todo("   "), ["kind": "education_task"], ["kind": "calendar_event", "act": nil],
                     ["kind": "new_person", "person": ["full_name": " "]], ["kind": "update_person"], log("")]).isEmpty)
    }
    @Test func trims() {
        let out = run([todo("  Buy milk "), log(" Chatted ")])
        #expect(out[0].act?.title == "Buy milk")
        #expect(out[1].interaction?.summary == "Chatted")
    }
    @Test func datesAndTimes() {
        let out = run([todo("a", "2026-02-30", "25:00"), todo("b", "friday", "5pm"), todo("c", "2026-02-27", "17:00")])
        #expect(out[0].act?.dueDate == nil && out[0].act?.dueTime == nil)
        #expect(out[1].act?.dueDate == nil && out[1].act?.dueTime == nil)
        #expect(out[2].act?.dueDate == "2026-02-27" && out[2].act?.dueTime == "17:00")
    }
    @Test func timeOnlyForTodoAndEvent() {
        let out = run([["kind": "education_task", "act": act("e", nil, "10:00")],
                       ["kind": "calendar_event", "act": act("c", nil, "10:00")]])
        #expect(out[0].act?.dueTime == nil && out[1].act?.dueTime == "10:00")
    }
    @Test func occurredAt() {
        let out = run([log("a", ["occurred_at": "yesterday-ish"]), log("b", ["occurred_at": "2026-11-15T10:00:00Z"])])
        #expect(out[0].interaction?.occurredAt == nil)
        #expect(out[1].interaction?.occurredAt == "2026-11-15T10:00:00Z")
    }
    @Test func personMatch() {
        let out = run([log("a", match: ["id": "zzz", "confidence": 0.9]), log("b", match: ["id": "p1", "confidence": "high"]),
                       log("c", match: ["id": "p1", "confidence": 4]),
                       ["kind": "update_person", "person": ["notes": "n"], "person_match": ["id": "p1", "confidence": -1]]])
        #expect(out[0].personMatch == nil && out[1].personMatch == nil)
        #expect(out[2].personMatch == .init(id: "p1", confidence: 1))
        #expect(out[3].personMatch == .init(id: "p1", confidence: 0))
    }
    @Test func onlyTheKindsOwnFields() throws {
        let extra: JSONValue = ["id": "p1", "confidence": 1]
        let out = run([["kind": "todo", "act": act(), "person": ["full_name": "X"], "interaction": ["summary": "s"], "person_match": extra],
                       ["kind": "new_person", "person": ["full_name": "Priya"], "act": act(), "person_match": extra]])
        #expect(out[0].person == nil && out[0].interaction == nil && out[0].personMatch == nil)
        #expect(out[1].act == nil && out[1].interaction == nil && out[1].personMatch == nil)
        let keys = try JSONValue(encoding: out[1]).object?.keys.sorted()
        #expect(keys == ["act", "interaction", "kind", "person", "person_match"])
    }
    @Test func dedupesAndCaps() {
        #expect(run([todo("Call Mum", "2026-11-17"), todo(" call mum ", "2026-11-17"), todo("Call Mum")]).count == 2)
        #expect(run((0..<45).map { todo("t\($0)") }).count == 30)
    }
}

struct CaptureReviewTests {
    @Test func addsNewestFirst() {
        let first = CaptureLogic.adding(.init(drafts: [draft("first")]), to: [])
        let both = CaptureLogic.adding(.init(drafts: [draft("second")]), to: first)
        #expect(both.map { $0.draft.act?.title } == ["second", "first"])
        #expect(both.allSatisfy { $0.status == .pending })
        #expect(Set(both.map(\.clientId)).count == 2)
    }
    @Test func submitRules() {
        #expect(!CaptureLogic.canSubmit("   ", loading: false, lastExtractedText: nil))
        #expect(!CaptureLogic.canSubmit("a", loading: true, lastExtractedText: nil))
        #expect(!CaptureLogic.canSubmit(" a ", loading: false, lastExtractedText: "a"))
        #expect(CaptureLogic.canSubmit("a", loading: false, lastExtractedText: nil))
    }
    @Test func editsResolvesAndClears() {
        var list = CaptureLogic.adding(.init(drafts: [draft("a"), draft("b")]), to: [])
        let a = list[0].clientId, b = list[1].clientId
        list = CaptureLogic.updatingAct(of: a, in: list) { $0.title = "A!"; $0.dueDate = "2026-09-20" }
        list = CaptureLogic.setting(.rejected, of: b, in: list)
        #expect(list[0].draft.act == .init(title: "A!", dueDate: "2026-09-20"))
        #expect(CaptureLogic.clearingFinished(list).map(\.clientId) == [a])
    }
    @Test func problems() {
        #expect(CaptureLogic.draftProblem(draft(" ")) == "Needs a title.")
        let event = CaptureDraft(kind: .calendarEvent, act: .init(title: "Party"))
        #expect(CaptureLogic.draftProblem(event) == "A calendar event needs a date.")
        #expect(!CaptureLogic.canConfirm(.init(draft: event)))
        #expect(CaptureLogic.canConfirm(.init(draft: draft("x"))))
        #expect(!CaptureLogic.canConfirm(.init(status: .accepted, draft: draft("x"))))
        let person = CaptureDraft(kind: .newPerson, person: .init(fullName: "A"))
        #expect(CaptureLogic.draftProblem(person) == nil && !CaptureLogic.canConfirm(.init(draft: person)))
    }
    @Test func confirmBody() throws {
        let body = CaptureConfirmRequest(draft: CaptureLogic.actDraft(draft(" Milk "))!)
        let json = try JSONValue(encoding: body)
        #expect(json["draft"] == ["entity": "todo", "title": "Milk", "due_date": nil, "due_time": nil, "notes": nil])
    }
    @Test func matching() {
        let people = [Person(id: "p1", company: "Old", fullName: "Sam", tags: ["a"])]
        var d = CaptureDraft(kind: .updatePerson, personMatch: .init(id: "p1", confidence: 0.6), person: .init(company: "New"))
        #expect(CaptureLogic.matchedPerson(d, in: people)?.id == "p1")
        let merged = CaptureLogic.merged(people[0], with: d.person)
        #expect(merged.company == "New" && merged.fullName == "Sam" && merged.tags == ["a"])
        #expect(CaptureLogic.summaryText(d, matchedPersonName: "Sam") == "Update Sam")
        d.personMatch?.confidence = 0.5
        #expect(CaptureLogic.matchedPerson(d, in: people) == nil)
    }
    @Test func decodesTheApiShapes() throws {
        let json = #"{"drafts":[{"kind":"log_interaction","act":null,"person_match":{"id":"p1","confidence":0.8},"person":null,"interaction":{"summary":"Coffee","occurred_at":null,"channel":"in_person","follow_up":"Ask about job"}}]}"#
        let r = try JSONDecoder().decode(CaptureExtractResult.self, from: Data(json.utf8))
        #expect(r.drafts[0].interaction?.followUp == "Ask about job")
        let nl = #"{"intent":"add_follow_up","person_match":null,"person":null,"interaction":null,"follow_up":{"note":"n","due_date":"2026-01-01"}}"#
        #expect(try JSONDecoder().decode(PeopleExtract.self, from: Data(nl.utf8)).followUp?.dueDate == "2026-01-01")
    }
}

struct CaptureDateTests {
    private func rows(_ iso: String) -> [String] {
        CaptureLogic.buildDateContext(now: at(iso)).split(separator: "\n").map(String.init).filter { $0.hasPrefix("- ") }
    }
    @Test func context() {
        let bst = CaptureLogic.buildDateContext(now: at("2026-07-14T23:30:00Z"))
        #expect(bst.contains("Today: Wednesday 15 July 2026 (2026-07-15), 00:30 Europe/London time."))
        #expect(bst.contains("- today, Wed 15 Jul = 2026-07-15"))
        #expect(bst.contains("- tomorrow, Thu 16 Jul = 2026-07-16"))
        let gmt = CaptureLogic.buildDateContext(now: at("2026-11-16T14:32:00Z"))
        #expect(gmt.contains("Today: Monday 16 November 2026 (2026-11-16), 14:32 Europe/London time."))
        #expect(gmt.contains("- Wed 18 Nov = 2026-11-18"))
        #expect(rows("2026-11-16T12:00:00Z").count == 14)
        #expect(rows("2026-11-16T12:00:00Z")[13] == "- Sun 29 Nov = 2026-11-29")
        let year = CaptureLogic.buildDateContext(now: at("2026-12-28T12:00:00Z"))
        #expect(year.contains("- Thu 31 Dec = 2026-12-31") && year.contains("- Fri 1 Jan = 2027-01-01"))
        #expect(year.contains("- Sun 10 Jan = 2027-01-10"))
        #expect(rows("2026-02-20T12:00:00Z").contains { $0.contains("Sat 28 Feb = 2026-02-28") })
        #expect(rows("2026-02-20T12:00:00Z").contains { $0.contains("Sun 1 Mar = 2026-03-01") })
    }
    @Test func labels() {
        #expect(CaptureLogic.shortDayLabel("2026-11-20") == "Fri 20 Nov")
        #expect(CaptureLogic.shortDayLabel("2026-09-07") == "Mon 7 Sept")
        #expect(CaptureLogic.formatDraftDate("2026-11-20", currentYear: 2026) == "Fri 20 Nov")
        #expect(CaptureLogic.formatDraftDate("2027-01-01", currentYear: 2026) == "Fri 1 Jan 2027")
        #expect(CaptureLogic.formatDraftDate("soon", currentYear: 2026) == "soon")
        #expect(CaptureLogic.formatDraftDate("2026-02-30", currentYear: 2026) == "2026-02-30")
    }
}

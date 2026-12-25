import Foundation
import Testing
@testable import StudyKit

private func follow(_ id: String, _ handle: String, name: String? = nil, note: String? = nil, category: String? = nil,
                    followed: String = "2026-01-01T00:00:00Z", person: String? = nil) -> InstagramFollow {
    InstagramFollow(id: id, category: category, displayName: name, followedAt: followed, handle: handle, note: note, personId: person)
}
private func person(_ id: String, _ name: String, archived: Bool = false) -> Person {
    Person(id: id, archived: archived, fullName: name)
}

struct InstagramImportTests {
    private func parse(_ entries: String) -> InstagramLogic.ParseResult {
        InstagramLogic.parseFollowingExport("{\"relationships_following\":[\(entries)]}")
    }
    private func error(_ r: InstagramLogic.ParseResult) -> String {
        if case .failure(let e) = r { e } else { "" }
    }
    @Test func valueShape() {
        #expect(parse(#"{"string_list_data":[{"value":"@Sam.K","timestamp":1737000000}]}"#)
                == .follows([.init(handle: "sam.k", followedAt: "2025-01-16T04:00:00.000Z")]))
    }
    @Test func titleShapeAndDuplicates() {
        let entry = #"{"title":"durhamcollegerunning","string_list_data":[{"href":"x","timestamp":1789579867}]}"#
        guard case .follows(let f) = parse("\(entry),\(entry)") else { Issue.record("failed"); return }
        #expect(f.map(\.handle) == ["durhamcollegerunning"])
    }
    @Test func rejections() {
        #expect(error(InstagramLogic.parseFollowingExport("not json")) == "That isn't valid JSON.")
        #expect(error(InstagramLogic.parseFollowingExport(#"{"following":[]}"#)).contains("relationships_following"))
        #expect(error(parse("{}")).contains("string_list_data"))
        #expect(error(parse(#"{"string_list_data":[{"value":"sam.k"}]}"#)).contains("timestamp"))
        #expect(error(parse(#"{"string_list_data":[{"value":"bad handle!","timestamp":1}]}"#)).contains("valid Instagram handle"))
        #expect(error(parse("")).contains("No follows"))
    }
}

struct InstagramListTests {
    let follows = [follow("1", "sam_kim", name: "Sam Kim", category: "friend", person: "p1"),
                   follow("2", "bbcnews", note: "news account"), follow("3", "jo_b", category: "uni")]
    private func ids(query: String = "", status: InstagramLogic.Status = .all, category: String? = nil) -> [String] {
        InstagramLogic.filter(follows, query: query, status: status, category: category).map(\.id)
    }
    @Test func filtering() {
        #expect(ids(query: "SAM") == ["1"])
        #expect(ids(query: "news") == ["2"])
        #expect(ids(query: "uni") == ["3"])
        #expect(ids(status: .linked) == ["1"])
        #expect(ids(status: .unlinked) == ["2", "3"])
        #expect(ids(category: "uni") == ["3"])
        #expect(ids(category: "") == ["2"])
        #expect(ids().count == 3)
        #expect(InstagramLogic.counts(follows) == .init(all: 3, linked: 1))
        #expect(InstagramLogic.categories(follows) == ["friend", "uni"])
    }
    @Test func sorting() {
        let f = [follow("1", "charlie", followed: "2026-01-02T00:00:00Z"),
                 follow("2", "alpha", name: "Zeta", followed: "2026-01-03T00:00:00Z"),
                 follow("3", "bravo", followed: "2026-01-01T00:00:00Z")]
        func ids(_ s: InstagramLogic.Sort) -> [String] { InstagramLogic.sort(f, by: s).map(\.id) }
        #expect(ids(.followedDesc) == ["2", "1", "3"])
        #expect(ids(.followedAsc) == ["3", "1", "2"])
        #expect(ids(.handleAsc) == ["2", "3", "1"])
        #expect(ids(.displayNameAsc) == ["3", "1", "2"])
    }
    @Test func csv() {
        let header = "handle,display_name,followed_at,category,note,linked_person"
        #expect(InstagramLogic.buildCsv([]) == header)
        let at = "2026-01-15T12:30:00.000Z"
        #expect(InstagramLogic.buildCsv([.init(handle: "sam_kim", displayName: "Sam Kim", followedAt: at, category: "friend",
                                               note: "met at uni", personFullName: "Sam Kim")])
                == "\(header)\nsam_kim,Sam Kim,2026-01-15,friend,met at uni,Sam Kim")
        #expect(InstagramLogic.buildCsv([.init(handle: "bbcnews", followedAt: at)]) == "\(header)\nbbcnews,,2026-01-15,,,")
        #expect(InstagramLogic.buildCsv([.init(handle: "s", followedAt: at, note: "uni, said \"hi\"\nsoon")])
            .contains("\"uni, said \"\"hi\"\"\nsoon\""))
        #expect(InstagramLogic.exportFilename(now: Instant.parse(at)!) == "instagram-follows-2026-01-15.csv")
    }
}

struct InstagramMatchTests {
    let people = [person("p1", "Jess Dudley"), person("p2", "Sam Kim"), person("p3", "Archived Person", archived: true)]

    @Test func scores() {
        #expect(InstagramLogic.normalizeForMatch("Jess_Dudley_") == "jess dudley")
        #expect(InstagramLogic.normalizeForMatch("Émile-Dùpont") == "emile dupont")
        #expect(InstagramLogic.similarityScore("Sam Kim", "Sam Kim") == 1)
        #expect(InstagramLogic.similarityScore("jess_dudley_", "Jess Dudley") > 0.9)
        #expect(InstagramLogic.similarityScore("durhamcollegerunning", "Durham College Running") > 0.9)
        #expect(InstagramLogic.similarityScore("sam.kimm", "Sam Kim") > 0.7)
        #expect(InstagramLogic.similarityScore("bbcnews", "Sam Kim") < 0.4)
    }
    @Test func suggestions() {
        let a = InstagramLogic.suggestMatch(handle: "jess_dudley_", displayName: nil, in: people)
        #expect(a?.person.id == "p1" && (a?.score ?? 0) > 0.72)
        #expect(InstagramLogic.suggestMatch(handle: "xyz123", displayName: "Sam Kim", in: people)?.person.id == "p2")
        #expect(InstagramLogic.suggestMatch(follow("f", "bbcnews"), in: people) == nil)
        #expect(InstagramLogic.suggestMatch(follow("f", "archived_person"), in: people) == nil)
        #expect(InstagramLogic.suggestMatch(follow("f", "jess_dudley_"), in: []) == nil)
    }
    @Test func batchSummary() {
        let one = InstagramLogic.Match(follow: follow("f", "jess_dudley_"), person: people[0], score: 0.92)
        #expect(InstagramLogic.describeMatchBatch([one]) == "@jess_dudley_ → Jess Dudley (92% match)")
        let lines = InstagramLogic.describeMatchBatch(Array(repeating: one, count: 20)).split(separator: "\n")
        #expect(lines.count == 16 && lines[15] == "…and 5 more")
        #expect(InstagramLogic.describeMatchBatch([]) == "")
    }
}

struct PeopleLogicTests {
    @Test func followUpOrder() {
        let all = [FollowUp(id: "none", personId: "a"), FollowUp(id: "late", dueDate: "2026-09-01", personId: "a"),
                   FollowUp(id: "flag", done: true, personId: "a", createdAt: "2026-01-02"),
                   FollowUp(id: "soon", dueDate: "2026-08-01", personId: "b"),
                   FollowUp(id: "stamp", personId: "a", createdAt: "2026-01-01", completedAt: "2026-03-01T00:00:00Z")]
        #expect(PeopleLogic.openFollowUps(all).map(\.id) == ["soon", "late", "none"])
        #expect(PeopleLogic.openFollowUps(all, personId: "a").map(\.id) == ["none", "late"])
        #expect(PeopleLogic.recentlyDone(all).map(\.id) == ["flag", "stamp"])
        #expect(PeopleLogic.closedFollowUps(all, personId: "a").map(\.id) == ["stamp", "flag"])
    }
    @Test func directory() {
        var a = person("1", "Alice Smith"), b = person("2", "Bob"), c = person("3", "Carl", archived: true)
        a.tags = ["uni"]; b.tags = ["church"]; c.tags = ["uni"]; b.company = "Acme"
        #expect(PeopleLogic.directory([a, b, c]).map(\.id) == ["1", "2"])
        #expect(PeopleLogic.directory([a, b, c], query: " acme ").map(\.id) == ["2"])
        #expect(PeopleLogic.directory([a, b, c], tag: "uni").map(\.id) == ["1"])
        #expect(PeopleLogic.allTags([a, b, c]) == ["church", "uni"])
        #expect(PeopleLogic.initials("alice van smith") == "AS")
        #expect(PeopleLogic.initials("bob") == "BO")
        #expect(PeopleLogic.initials("  ") == "?")
        #expect(PeopleLogic.formatDate("2026-03-12") == "12 Mar 2026")
    }
    @Test func interactionLinks() {
        let people = [person("1", "Alice"), person("2", "Bob")]
        let links = [InteractionPerson(interactionId: "i", personId: "2"), InteractionPerson(interactionId: "i", personId: "1"),
                     InteractionPerson(interactionId: "j", personId: "1")]
        let interactions = [Interaction(id: "i", placeId: "x"), Interaction(id: "j", placeId: "x")]
        #expect(PeopleLogic.attendeeNames("i", links: links, people: people) == "Alice, Bob")
        #expect(PeopleLogic.interactions(for: "2", links: links, interactions: interactions).map(\.id) == ["i"])
        #expect(PeopleLogic.peopleMet(at: "x", interactions: interactions, links: links, people: people).count == 2)
        #expect(PeopleLogic.channelLabel("in_person") == "In person" && PeopleLogic.channelLabel("?") == "Other")
    }
    @Test func places() {
        #expect(PeopleLogic.placeCategoryLabel("pub") == "Pub" && PeopleLogic.placeCategoryLabel("zoo") == "Other")
        #expect(PeopleLogic.mapURL(Place(latitude: 54.5, longitude: -1, name: "N"))
                == "https://www.google.com/maps/search/?api=1&query=54.5%2C-1")
        #expect(PeopleLogic.mapURL(Place(address: "1 High St", name: "N"))?.hasSuffix("query=1%20High%20St") == true)
        #expect(PeopleLogic.mapURL(Place(name: "")) == nil)
    }
}

import Foundation
import Testing
@testable import StudyKit

private typealias W = WorkspaceLogic

private func folder(_ id: String, _ parent: String?, color: String? = nil, order: Int = 0) -> WorkspaceFolder {
    WorkspaceFolder(id: id, color: color, name: id.uppercased(), parentId: parent, sortOrder: order)
}
// uni (orange) > year2 (no colour) > essays (no colour);  side (pink)
private let folders = [folder("uni", nil, color: "orange"), folder("year2", "uni"), folder("essays", "year2"),
                       folder("side", nil, color: "pink", order: 1)]
private func space(_ id: String = newID(), folder: String? = nil, color: String? = nil, archived: String? = nil,
                   created: String = "", title: String = "T", subtitle: String? = nil) -> Workspace {
    Workspace(id: id, archivedAt: archived, color: color, folderId: folder, subtitle: subtitle, title: title, createdAt: created)
}
private func link(_ id: String = newID(), week: Int? = nil, position: Int = 0, done: String? = nil, kind: String = "other") -> WorkspaceLink {
    WorkspaceLink(id: id, completedAt: done, kind: kind, position: position, title: id, url: "https://example.com/\(id)",
                  week: week, workspaceId: "ws-1")
}

struct WorkspaceFolderTests {
    @Test func rootFirstChain() { #expect(W.folderPath(folders, "essays").map(\.id) == ["uni", "year2", "essays"]) }
    @Test func emptyForTopLevelOrUnknown() {
        #expect(W.folderPath(folders, nil).isEmpty)
        #expect(W.folderPath(folders, "nope").isEmpty)
    }
    @Test func stopsOnACycle() { #expect(W.folderPath([folder("a", "b"), folder("b", "a")], "a").map(\.id) == ["b", "a"]) }
    @Test func descendants() {
        #expect(W.descendantIds(folders, "uni") == ["essays", "uni", "year2"])
        #expect(W.descendantIds(folders, "side") == ["side"])
    }
    @Test func children() {
        #expect(W.childFolders(folders, nil).map(\.id) == ["uni", "side"])
        #expect(W.childFolders(folders, "uni").map(\.id) == ["year2"])
    }
    @Test func counts() {
        let spaces = [space(folder: "essays"), space(folder: "uni"), space(folder: "uni", archived: "2026-09-01"),
                      space(folder: "side"), space()]
        #expect(W.folderCounts(folders, workspaces: spaces, folderId: "uni") == .init(workspaces: 2, subfolders: 1))
    }
    @Test func accent() {
        #expect(W.resolveAccent(space(folder: "essays", color: "blue"), folders: folders) == "blue")
        #expect(W.resolveAccent(space(folder: "essays"), folders: folders) == "orange")
        #expect(W.resolveFolderAccent(folders, "year2") == "orange")
        #expect(W.resolveAccent(space(), folders: folders) == "teal")
        #expect(W.resolveAccent(space(color: "rainbow"), folders: folders) == "teal")
    }
    @Test func moveTargets() {
        #expect(W.moveTargets(folders).map(\.id) == [nil, "uni", "year2", "essays", "side"])
        #expect(W.moveTargets(folders).map(\.depth) == [0, 1, 2, 3, 1])
        #expect(W.moveTargets(folders, moving: "year2").map(\.id) == [nil, "uni", "side"])
    }
}

struct WorkspaceSectionTests {
    @Test func statCards() {
        #expect(W.visibleStatCards([]) == ["time", "tasks", "footprint", "coupling", "log"])
        #expect(W.visibleStatCards(["readings", "time"]) == ["tasks", "footprint", "coupling", "log"])
        #expect(W.visibleStatCards(["actions", "time"]) == ["footprint", "log"])
        #expect(W.visibleStatCards(["sources", "time"]) == ["tasks", "log"])
        #expect(W.visibleStatCards(["log", "time"]) == ["tasks", "footprint", "coupling"])
        #expect(W.visibleStatCards(["stats"]) == [])
    }
    @Test func columns() {
        #expect(W.columnLayout(hidden: ["actions", "readings"], collapsed: ["log"]) == .init(expanded: ["sources"], collapsed: ["log"]))
        #expect(W.columnLayout(hidden: [], collapsed: []) == .init(expanded: ["sources", "readings", "actions", "log"], collapsed: []))
        #expect(W.columnLayout(hidden: ["log", "readings"], collapsed: ["log"]) == .init(expanded: ["sources", "actions"], collapsed: []))
        #expect(W.columnLayout(hidden: ["readings"], collapsed: ["stats", "time"]) == .init(expanded: ["sources", "actions", "log"], collapsed: []))
    }
    @Test func toggles() {
        #expect(W.toggleSection(["log"], "stats") == ["stats", "log"])
        #expect(W.toggleSection(["stats", "log"], "stats") == ["log"])
        #expect(W.toggleSection(["readings", "time"], "readings") == ["time"])
        #expect(!W.isShown(["log"], "log"))
        #expect(W.isShown(["log"], "sources"))
    }
}

struct WorkspaceTagTests {
    @Test func normalises() {
        #expect(W.normalizeTag("#Pricing") == "pricing")
        #expect(W.normalizeTag("  Supplier Ideas ") == "supplier-ideas")
        #expect(W.normalizeTag("##café") == "café")
        #expect(W.normalizeTag("drop.shipping!") == "dropshipping")
    }
    @Test func rejects() {
        #expect(W.normalizeTag("#") == nil)
        #expect(W.normalizeTag("   ") == nil)
        #expect(W.normalizeTag("#2024") == nil)
    }
    @Test func capsLength() { #expect(W.normalizeTag(String(repeating: "a", count: 60))?.count == 40) }
    @Test func inlineTags() {
        #expect(W.extractHashtags("#Pricing idea for the #drop — see #pricing again") == ["pricing", "drop"])
        #expect(W.extractHashtags("see https://example.com/page#section and c#sharp") == [])
        #expect(W.extractHashtags("point #1 about #logo") == ["logo"])
        #expect(W.extractHashtags("first line\n#second") == ["second"])
    }
    @Test func mergesAndSuggests() {
        #expect(W.mergeTags(["a", "b"], ["b", "c"]) == ["a", "b", "c"])
        let notes = [["logo", "pricing"], ["pricing"], ["ads"]].map { WorkspaceNote(body: "", tags: $0, workspaceId: "w") }
        #expect(W.tagSuggestions(notes) == ["pricing", "ads", "logo"])
    }
}

struct WorkspaceRankAndStatTests {
    private let spaces = [space("essay", created: "2026-09-01T00:00:00Z"), space("brand", created: "2026-09-10T00:00:00Z"),
                          space("old", archived: "2026-08-20T00:00:00Z", created: "2026-08-01T00:00:00Z"),
                          space("fresh", created: "2026-09-15T00:00:00Z")]
    private let visits = [("essay", "2026-09-16T09:00:00Z"), ("essay", "2026-09-12T09:00:00Z"), ("brand", "2026-09-11T09:00:00Z"),
                          ("old", "2026-09-16T10:00:00Z")].map { WorkspaceVisit(startedAt: $0.1, workspaceId: $0.0) }

    @Test func ordersByLastOpened() {
        let rows = W.rankForGlance(spaces, visits: visits, openTodoWorkspaceIds: [], limit: 10)
        #expect(rows.map(\.id) == ["essay", "fresh", "brand"])
        #expect(rows[0].lastOpenedAt == "2026-09-16T09:00:00Z" && rows[1].lastOpenedAt == nil)
    }
    @Test func countsOpenActionsAndLimits() {
        let rows = W.rankForGlance(spaces, visits: visits, openTodoWorkspaceIds: ["essay", "essay", nil, "brand"], limit: 10)
        #expect(Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.openActions) }) == ["essay": 2, "fresh": 0, "brand": 1])
        #expect(W.rankForGlance(spaces, visits: visits, openTodoWorkspaceIds: [], limit: 2).count == 2)
    }

    private func todo(_ id: String = newID(), done: String? = nil) -> Todo { Todo(id: id, completedAt: done) }
    @Test func taskProgress() {
        #expect(W.taskProgress([]) == .init(completed: 0, percent: 0))
        #expect(W.taskProgress([todo(done: "2026-08-02"), todo(), todo()]) == .init(completed: 1, percent: 33))
        #expect(W.taskProgress([todo(done: "x"), todo(done: "y")]).percent == 100)
    }
    @Test func footprint() {
        #expect(W.sourceFootprint([]) == .init(breakdown: "", percent: 0))
        #expect(W.sourceFootprint([link(kind: "paper"), link(kind: "paper"), link(kind: "data")]).breakdown == "2 papers · 1 data")
        #expect(W.sourceFootprint([link(kind: "paper"), link()]).percent == 50)
        #expect(W.sourceFootprint([link()]).percent == 0)
        #expect(W.sourceFootprint([link(kind: "paper"), link(done: "2026-09-01", kind: "paper")]).breakdown == "1 paper")
    }
    @Test func coupling() {
        let junction = [WorkspaceLinkTodo(todoId: "todo-1", workspaceLinkId: "link-1")]
        #expect(W.sourceCoupling([], []) == .init(coupled: 0, percent: 0))
        #expect(W.sourceCoupling([todo("todo-1"), todo()], junction + [WorkspaceLinkTodo(todoId: "todo-1", workspaceLinkId: "link-2")])
                == .init(coupled: 1, percent: 50))
        #expect(W.sourceCoupling([todo("todo-1")], [WorkspaceLinkTodo(todoId: "elsewhere", workspaceLinkId: "l")]).coupled == 0)
    }
    @Test func recentShare() {
        let now = at("2026-09-16T12:00:00.000Z")
        func notes(_ days: [String]) -> [WorkspaceNote] { days.map { WorkspaceNote(body: "E", workspaceId: "w", createdAt: $0) } }
        #expect(W.recentLogShare([], now: now) == 0)
        #expect(W.recentLogShare(notes(["2026-09-15T12:00:00Z", "2026-09-14T12:00:00Z", "2026-08-01T12:00:00Z", "2026-07-01T12:00:00Z"]), now: now) == 50)
        #expect(W.recentLogShare(notes(["2026-09-16T09:00:00Z"]), now: now) == 100)
    }
    @Test func launchSkipsFinished() {
        #expect(W.launchURLs([link("a"), link("b", done: "x"), link("c")]) == ["https://example.com/a", "https://example.com/c"])
        #expect(W.launchURLs([]) == [])
    }
    @Test func partitions() {
        let done = "2026-09-01T00:00:00.000Z"
        let p = W.partitionLinks([link("a"), link("b", done: done), link("c"), link("d", done: done)])
        #expect(p.open.map(\.id) == ["a", "c"] && p.completed.map(\.id) == ["b", "d"])
        let links = [link("a"), link("b", done: done)]
        #expect(W.partitionLinks(links, recent: ["b"]).open.map(\.id) == ["a", "b"])
        #expect(W.partitionLinks(links).completed.map(\.id) == ["b"])
        #expect(W.partitionLinks([link("a")]).completed.isEmpty)
    }
    @Test func linkKinds() {
        #expect(W.detectLinkKind("https://www.nature.com/articles/x.pdf") == "paper")
        #expect(W.detectLinkKind("https://example.com/notes.PDF") == "doc")
        #expect(W.detectLinkKind("https://data.gov.uk/dataset") == "data")
        #expect(W.detectLinkKind("https://docs.google.com/document/d/1") == "doc")
        #expect(W.detectLinkKind("not a url") == "other")
    }
}

struct WorkspaceReadingAndTimeTests {
    @Test func splitsAndCounts() {
        let s = W.splitReadings([link("a"), link("b", week: 2), link("c")])
        #expect(s.sources.map(\.id) == ["a", "c"] && s.readings.map(\.id) == ["b"])
        #expect(W.readingProgress([link(week: 1, done: "x"), link(week: 1), link(week: 2, done: "y")]) == .init(done: 2, total: 3, percent: 67))
        #expect(W.readingProgress([]) == .init())
    }
    @Test func groupsByWeek() {
        let g = W.groupByWeek([link("w3", week: 3), link("w1b", week: 1, position: 2, done: "x"), link("w1a", week: 1, position: 1), link("src")])
        #expect(g.map(\.week) == [1, 3])
        #expect(g[0].links.map(\.id) == ["w1a", "w1b"])
        #expect(g[0].progress == .init(done: 1, total: 2, percent: 50))
    }
    @Test func weeks() {
        #expect(W.defaultWeek([]) == 1)
        #expect(W.defaultWeek([link(week: 4), link(week: 2)]) == 4)
        #expect(W.weekOptions([]).count == 12)
        #expect(W.weekOptions([link(week: 14)]).count == 15)
        #expect(W.weekOptions([link(week: 52)]).count == 52)
    }

    // Friday 9 Oct 2026, midday in London: the week is Mon 5 – Sun 11 Oct.
    private let now = at("2026-10-09T11:00:00Z")
    private func log(_ day: String, _ minutes: Int, _ created: String? = nil, ws: String = "w") -> WorkspaceTimeLog {
        WorkspaceTimeLog(day: day, minutes: minutes, workspaceId: ws, createdAt: created ?? "\(day)T10:00:00Z")
    }
    @Test func formats() { #expect([0, 45, 60, 105].map(W.formatMinutes) == ["0m", "45m", "1h", "1h 45m"]) }
    @Test func parses() {
        #expect(["50", "50m", "1:35", "1h35", "1h 35m", "1.5h", "2h"].map(W.parseMinutesInput) == [50, 50, 95, 95, 95, 90, 120])
        #expect(["", "0", "1441", "1:75", "abc"].allSatisfy { W.parseMinutesInput($0) == nil })
    }
    @Test func summary() {
        let logs = [log("2026-10-05", 30), log("2026-10-09", 45), log("2026-10-09", 15), log("2026-10-01", 60), log("2026-09-20", 20)]
        #expect(W.timeSummary(logs, now: now) == .init(thisWeek: 90, lastWeek: 60, total: 170, daysThisWeek: 2))
    }
    @Test func ring() {
        var s = W.TimeSummary(thisWeek: 90, lastWeek: 60, total: 0, daysThisWeek: 0)
        #expect(W.weekRingPercent(s, target: 180) == 50)
        #expect(W.weekRingPercent(s, target: nil) == 100)
        s.thisWeek = 0; s.lastWeek = 0
        #expect(W.weekRingPercent(s, target: nil) == 0)
    }
    @Test func thisWeekNewestFirst() {
        let rows = W.entriesThisWeek([log("2026-10-05", 30), log("2026-10-09", 45, "2026-10-09T08:00:00Z"),
                                      log("2026-10-09", 15, "2026-10-09T09:00:00Z"), log("2026-10-01", 60)], now: now)
        #expect(rows.map(\.minutes) == [15, 45, 30])
    }
    @Test func studyProgress() {
        let readings = [WorkspaceLink(completedAt: "x", title: "", url: "", workspaceId: "a"), WorkspaceLink(title: "", url: "", workspaceId: "a")]
        let map = W.studyProgressByWorkspace(readings: readings, logsThisWeek: [log("2026-10-05", 30, ws: "a"),
                                             log("2026-10-05", 45, ws: "b"), log("2026-10-06", 15, ws: "b")])
        #expect(map["a"] == .init(readings: .init(done: 1, total: 2, percent: 50), minutesThisWeek: 30))
        #expect(map["b"] == .init(readings: .init(), minutesThisWeek: 60))
        #expect(map["c"] == nil)
    }
}

struct WorkspaceExportTests {
    private var essay: Workspace {
        space("ws-1", created: "2026-08-01T00:00:00.000Z", title: "Coastal Erosion Essay", subtitle: "AQA Geography Module 4")
    }
    private func source(_ title: String = "data.gov.uk", id: String = newID(), week: Int? = nil, done: String? = nil,
                        citation: String? = nil, doi: String? = nil, meta: String? = nil) -> WorkspaceLink {
        WorkspaceLink(id: id, citation: citation, completedAt: done, doi: doi, kind: "data", metaLabel: meta, title: title,
                      url: "https://data.gov.uk/dataset/holderness.csv", week: week, workspaceId: "ws-1", createdAt: "2026-08-02T00:00:00.000Z")
    }
    private func todo(_ title: String = "Extract recession rate", id: String = newID(), done: String? = nil, due: String? = nil,
                      time: String? = nil, synced: String? = nil) -> Todo {
        Todo(id: id, completedAt: done, dueDate: due, dueTime: time, mstodoTaskId: synced, title: title, workspaceId: "ws-1")
    }
    private func note(_ body: String = "Key realization.", kind: String = "realization", footnote: String? = nil, tags: [String] = []) -> WorkspaceNote {
        WorkspaceNote(body: body, footnote: footnote, kind: kind, tags: tags, workspaceId: "ws-1", createdAt: "2026-08-04T14:15:00.000Z")
    }
    private func md(_ w: Workspace? = nil, links: [WorkspaceLink] = [], todos: [Todo] = [], notes: [WorkspaceNote] = [],
                    linkTodos: [WorkspaceLinkTodo] = [], timeLogs: [WorkspaceTimeLog] = []) -> String {
        W.buildMarkdown(workspace: w ?? essay, links: links, todos: todos, notes: notes, linkTodos: linkTodos, timeLogs: timeLogs)
    }
    private func index(_ s: String, _ part: String) -> Int { s.range(of: part).map { s.distance(from: s.startIndex, to: $0.lowerBound) } ?? -1 }

    @Test func titleAndSubtitle() {
        #expect(md().hasPrefix("# Coastal Erosion Essay\n*AQA Geography Module 4*"))
        var w = essay
        w.subtitle = nil
        #expect(!md(w).contains("**\n*"))
        #expect(md(w).contains("# Coastal Erosion Essay"))
    }
    @Test func archived() {
        #expect(md().contains("Active"))
        var w = essay
        w.archivedAt = "2026-09-01T00:00:00.000Z"
        #expect(md(w).contains("Archived 1 Sept 2026"))
    }
    @Test func wholeEmptyDocument() {
        #expect(md() == """
        # Coastal Erosion Essay
        *AQA Geography Module 4*

        Created 1 Aug 2026 · Active

        ## Sources (0)

        _No sources._

        ## Scoped actions (0)

        _No scoped actions._

        ## Thinking log (0)

        _No log entries._
        """)
    }
    @Test func sourceDetails() {
        let out = md(links: [source("Holderness Data", citation: "Defra (2024)", doi: "10.1038/x", meta: "4.2 MB")])
        #expect(out.contains("- **Holderness Data** — <https://data.gov.uk/dataset/holderness.csv>"))
        #expect(out.contains("Data · 4.2 MB"))
        #expect(out.contains("Citation: Defra (2024)"))
        #expect(out.contains("DOI: 10.1038/x"))
    }
    @Test func completedSources() {
        let out = md(links: [source("Done Paper", done: "2026-09-01T00:00:00.000Z"), source("Open Paper")])
        #expect(out.contains("## Sources (2)") && out.contains("### Completed (1)"))
        #expect(index(out, "Open Paper") < index(out, "### Completed"))
        #expect(index(out, "### Completed") < index(out, "Done Paper"))
    }
    @Test func omitsUnsetLines() {
        let out = md(links: [source()])
        #expect(!out.contains("### Completed") && !out.contains("Citation:") && !out.contains("DOI:"))
    }
    @Test func linkedTodos() {
        let out = md(links: [source(id: "link-1")], todos: [todo("Review methodology", id: "todo-1")],
                     linkTodos: [WorkspaceLinkTodo(todoId: "todo-1", workspaceLinkId: "link-1")])
        #expect(out.contains("Linked todos: Review methodology"))
    }
    @Test func todoLines() {
        let out = md(todos: [todo("Done thing", done: "2026-08-06"), todo("Due thing", due: "2026-10-24", time: "09:00"),
                             todo("Synced thing", synced: "abc")])
        #expect(out.contains("- [x] Done thing"))
        #expect(out.contains("- [ ] Due thing _(due 2026-10-24 09:00)_"))
        #expect(out.contains("- [ ] Synced thing _(from To Do)_"))
    }
    @Test func logEntries() {
        let out = md(notes: [note("Longshore drift shifts.", kind: "argument", footnote: "Corroborates the wave model"),
                             note("Plain entry.", kind: "note")])
        #expect(out.contains("### Argument Angle — 4 Aug 2026, 15:15"))
        #expect(out.contains("Longshore drift shifts.") && out.contains("_Corroborates the wave model_"))
        #expect(out.contains("### Note") && out.contains("Plain entry.") && !out.contains("Tags:"))
    }
    @Test func customTags() { #expect(md(notes: [note(tags: ["pricing", "logo"])]).contains("Tags: #pricing #logo")) }
    @Test func readingsByWeek() {
        let out = md(links: [source("Source A"), source("Reading 2", week: 2, done: "2026-10-01T00:00:00.000Z"), source("Reading 1", week: 1)])
        #expect(out.contains("## Sources (1)") && out.contains("## Readings (1/2 read)"))
        #expect(index(out, "### Week 1 (0/1)") < index(out, "### Week 2 (1/1)"))
        #expect(out.contains("- [x] **Reading 2**") && out.contains("- [ ] **Reading 1**"))
    }
    @Test func studyTime() {
        let out = md(timeLogs: [WorkspaceTimeLog(day: "2026-10-06", minutes: 45, note: "Opal", workspaceId: "ws-1"),
                                WorkspaceTimeLog(day: "2026-10-05", minutes: 30, workspaceId: "ws-1")])
        #expect(out.contains("## Study time (1h 15m total)"))
        #expect(index(out, "2026-10-05 — 30m") < index(out, "2026-10-06 — 45m · Opal"))
    }
    @Test func filenames() {
        #expect(W.exportFilename(essay) == "coastal-erosion-essay.md")
        #expect(W.exportFilename(space(title: "  Essay #2: Rivers & Coasts!  ")) == "essay-2-rivers-coasts.md")
        #expect(W.exportFilename(space(title: "!!!")) == "workspace.md")
    }
}

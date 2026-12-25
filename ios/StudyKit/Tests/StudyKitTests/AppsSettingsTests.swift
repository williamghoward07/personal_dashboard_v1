import Testing
@testable import StudyKit

private func link(_ id: String, _ folder: String? = nil, _ order: Int = 0, pinned: Bool = false, archived: String? = nil) -> QuickLink {
    QuickLink(id: id, archivedAt: archived, folderId: folder, isPinned: pinned, sortOrder: order, title: id)
}
private func ids(_ links: [QuickLink]) -> [String] { links.map(\.id) }

struct AppsOrderTests {
    private let grouped = [link("u1", nil, 0), link("a1", "A", 1), link("b1", "B", 2), link("a2", "A", 3)]
    private let links = [link("a1", "A", 0), link("a2", "A", 1), link("a3", "A", 2), link("b1", "B", 3)]
    private func move(_ id: String, _ folder: String?, _ over: String?) -> [QuickLink] {
        AppsLogic.moveLink(links, activeId: id, targetFolderId: folder, overId: over)
    }

    @Test func groupsAndFlattens() {
        let g = AppsLogic.groupLinks(grouped)
        #expect(ids(g["A"]!) == ["a1", "a2"] && ids(g["unfiled"]!) == ["u1"])
        #expect(ids(AppsLogic.displayOrder(grouped, folderIds: ["B", "A"])) == ["b1", "a1", "a2", "u1"])
        #expect(ids(AppsLogic.displayOrder([link("x", "gone")], folderIds: ["A"])) == ["x"])
    }
    @Test func movesWithinAFolder() {
        #expect(ids(move("a1", "A", "a3")) == ["a2", "a3", "a1", "b1"])
        #expect(ids(move("a3", "A", "a1")) == ["a3", "a1", "a2", "b1"])
    }
    @Test func movesBetweenFolders() {
        let m = move("a2", "B", "b1")
        #expect(ids(m) == ["a1", "a3", "a2", "b1"] && m.first { $0.id == "a2" }?.folderId == "B")
        let onFolder = move("a1", "B", nil)
        #expect(ids(onFolder) == ["a2", "a3", "b1", "a1"] && onFolder.last?.folderId == "B")
        let unfiled = move("a1", nil, nil)
        #expect(ids(unfiled) == ["a2", "a3", "b1", "a1"] && unfiled.last?.folderId == nil)
        #expect(move("nope", "A", nil) == links)
    }
    @Test func patches() {
        let previous = [link("a1", "A", 0), link("a2", "A", 1), link("b1", "B", 2)]
        #expect(AppsLogic.linkOrderPatches([previous[1], previous[0], previous[2]], previous: previous)
                == [.init(id: "a2", sortOrder: 0), .init(id: "a1", sortOrder: 1)])
        let two = [link("a1", "A", 0), link("b1", "B", 1)]
        #expect(AppsLogic.linkOrderPatches([link("b1", "B", 1), link("a1", "B", 0)], previous: two)
                == [.init(id: "b1", sortOrder: 0), .init(id: "a1", sortOrder: 1, folderId: "B")])
        let ties = [link("a1", "A", 0), link("b1", "B", 0)]
        #expect(AppsLogic.linkOrderPatches(ties, previous: ties) == [.init(id: "b1", sortOrder: 1)])
    }
    @Test func foldersAndApply() {
        let folders = [LinkFolder(id: "B", sortOrder: 1), LinkFolder(id: "A", sortOrder: 0), LinkFolder(id: "C", sortOrder: 2)]
        #expect(AppsLogic.folderOrderPatches(folders) == [.init(id: "B", sortOrder: 0), .init(id: "A", sortOrder: 1)])
        let patch = AppsLogic.RowPatch(id: "a1", sortOrder: 0, folderId: .some(nil))
        #expect(AppsLogic.apply([patch], to: [link("a1", "A", 5)]) == [link("a1", nil, 0)])
        #expect(patch.fields == ["sort_order": 0, "folder_id": .null])
    }
}

struct AppsLauncherTests {
    @Test func resolves() {
        #expect(AppsLogic.resolveLauncherIds(["a", "gone", "b"], available: ["a", "b"]) == ["a", "b"])
        #expect(AppsLogic.resolveLauncherIds(["a", "b", "a"], available: ["a", "b"]) == ["a", "b"])
        #expect(AppsLogic.resolveLauncherIds(["b", "a"], available: ["a", "b"]) == ["b", "a"])
        #expect(AppsLogic.resolveLauncherIds(["a", "x"], available: Set(["a"])) == ["a"])
        #expect(AppsLogic.resolveLauncherIds([], available: ["a"]).isEmpty)
        #expect(AppsLogic.resolveLauncherIds(["gone"], available: ["a"]).isEmpty)
    }
    @Test func seeds() {
        #expect(AppsLogic.seedLauncherIds([link("c", nil, 2, pinned: true), link("a", nil, 0, pinned: true), link("b", nil, 1)]) == ["a", "c"])
        #expect(AppsLogic.seedLauncherIds([link("a")]).isEmpty)
        #expect(AppsLogic.seedLauncherIds([]).isEmpty)
    }
    @Test func togglesAndReorders() {
        #expect(AppsLogic.toggleLauncherLink(["a", "b"], "c") == ["a", "b", "c"])
        #expect(AppsLogic.toggleLauncherLink(["a", "b", "c"], "b") == ["a", "c"])
        func move(_ l: [String], _ a: String, _ o: String) -> [String] { AppsLogic.reorderLauncherIds(l, activeId: a, overId: o) }
        #expect(move(["a", "b", "c", "d"], "a", "c") == ["b", "c", "a", "d"])
        #expect(move(["a", "b", "c", "d"], "d", "b") == ["a", "d", "b", "c"])
        #expect(move(["a", "b"], "a", "a") == ["a", "b"])
        #expect(move(["a", "b"], "nope", "a") == ["a", "b"])
        #expect(move(["a", "b"], "a", "nope") == ["a", "b"])
    }
    @Test func groupsAtTheFirstPosition() {
        let folder = LinkFolder(id: "f", name: "A very long folder name")
        let result = AppsLogic.groupLauncherLinks([link("first"), link("one", "f"), link("second"), link("two", "f")], folders: [folder])
        #expect(result == [.link(link("first")), .folder(folder, [link("one", "f"), link("two", "f")]), .link(link("second"))])
    }
    @Test func excludesArchived() {
        #expect(AppsLogic.groupLauncherLinks([], folders: []).isEmpty)
        let result = AppsLogic.groupLauncherLinks(
            [link("archived", archived: "today"), link("hidden", "f"), link("orphan", "missing")],
            folders: [LinkFolder(id: "f", archivedAt: "today")])
        #expect(result == [.link(link("orphan", "missing"))])
    }
    @Test func launcherFromIds() {
        #expect(AppsLogic.launcher(ids: ["b", "gone", "a"], links: [link("a"), link("b")], folders: []).map(\.id) == ["b", "a"])
    }
}

struct SettingsLogicTests {
    @Test func defaults() {
        let s = SettingsLogic.parse(nil)
        #expect(s == .init())
        #expect(s.calendarView == .week && s.workFilter.tab == .upcoming && s.workFilter.filter == .init())
    }
    @Test func wellFormedRow() {
        let row = UserSettingsRow(userId: "u", calendarView: "day", hiddenNavItems: ["/todos"], launcherLinkIds: ["x"],
                                  weekOneStart: "2026-07-20",
                                  workFilter: ["tab": "pastDue", "categories": ["summative", "lecture_prep"], "modules": ["GEOG1081"]])
        let s = SettingsLogic.parse(row)
        #expect(s.hiddenNavItems == ["/todos"] && s.launcherLinkIds == ["x"] && s.calendarView == .day && s.weekOneStart == "2026-07-20")
        #expect(s.workFilter == .init(tab: .pastDue, filter: .init(categories: [.summative, .lecturePrep], modules: ["GEOG1081"])))
    }
    @Test func malformedFields() {
        let s = SettingsLogic.parse(UserSettingsRow(userId: "u", calendarView: "bogus", weekOneStart: "soon", workFilter: "nope"))
        #expect(s == .init())
    }
    @Test func rowWithoutWorkColumns() {
        let s = SettingsLogic.parse(UserSettingsRow(userId: "u", calendarView: "month"))
        #expect(s.calendarView == .month && s.workFilter == .init() && s.weekOneStart == nil)
    }
    @Test func keepsAllAndValidLists() {
        #expect(SettingsLogic.parseWorkFilter(["tab": "completed", "categories": "all", "modules": "all"])
                == .init(tab: .completed, filter: .init()))
    }
    @Test func roundTrips() {
        let f = SettingsLogic.WorkFilterSetting(tab: .completed, filter: .init(modules: ["GEOG1061", "GEOG1222"]))
        #expect(SettingsLogic.parseWorkFilter(f.json) == f)
    }
    @Test func workFilterDefaults() {
        for raw: JSONValue? in [nil, [:], [], .null] { #expect(SettingsLogic.parseWorkFilter(raw) == .init()) }
        #expect(SettingsLogic.parseWorkFilter(["categories": [], "modules": []]).filter == .init(categories: [], modules: []))
    }
    @Test func unknownCategories() {
        #expect(SettingsLogic.parseWorkFilter(["categories": ["formative", "essay", "formative", 3]]).filter.categories == [.formative])
        #expect(SettingsLogic.parseWorkFilter(["categories": ["essay", "exam"]]).filter.categories == nil)
        #expect(SettingsLogic.parseWorkFilter(["categories": "some"]).filter.categories == nil)
    }
    @Test func moduleCodesAndBadTab() {
        let f = SettingsLogic.parseWorkFilter(["tab": "history", "modules": [" GEOG1081 ", "GEOG1081", "", 7]])
        #expect(f.tab == .upcoming && f.filter.modules == ["GEOG1081"])
        #expect(SettingsLogic.parseWorkFilter(["modules": "GEOG1081"]).filter.modules == nil)
    }
    @Test func weekOne() {
        #expect(SettingsLogic.parseWeekOneStart("2026-07-20") == "2026-07-20")
        #expect(SettingsLogic.parseWeekOneStart("2026-07-22") == "2026-07-20")
        #expect(SettingsLogic.parseWeekOneStart("2026-07-20T00:00:00+00:00") == "2026-07-20")
        for bad in [nil, "2026-02-30", "20/07/2026"] as [String?] { #expect(SettingsLogic.parseWeekOneStart(bad) == nil) }
    }
    @Test func moduleWorkspaces() {
        #expect(WorkspaceLogic.normalizeModuleCode(" geog 1081 ") == "GEOG1081")
        #expect(WorkspaceLogic.normalizeModuleCode("GEOG108") == nil)
        #expect(WorkspaceLogic.normalizeModuleCode("Physical Geography") == nil)
        #expect(WorkspaceLogic.isModuleWorkspace(Workspace(moduleCode: "GEOG1081")))
        #expect(!WorkspaceLogic.isModuleWorkspace(Workspace()))
    }
}

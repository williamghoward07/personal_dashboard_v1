import SwiftUI
import StudyKit

/// Folders and workspaces at one level. The top level also has the archive.
struct WorkspacesView: View {
    @Environment(AppModel.self) private var model
    var folderId: String?
    @State private var naming: Naming?
    @State private var name = ""
    @State private var deleting: WorkspaceFolder?
    @State private var query = ""
    private enum Naming: Hashable { case workspace, folder, rename(WorkspaceFolder) }

    var body: some View {
        let store = model.store, folders = store.rows(WorkspaceFolder.self), all = store.recentWorkspaces
        let shown = query.isEmpty ? all.filter { $0.folderId == folderId } : all.filter { $0.title.localizedCaseInsensitiveContains(query) }
        List {
            let children = query.isEmpty ? WorkspaceLogic.childFolders(folders, folderId) : []
            if !children.isEmpty {
                Section("Folders") {
                    ForEach(children) { f in
                        let counts = WorkspaceLogic.folderCounts(folders, workspaces: all, folderId: f.id)
                        NavigationLink(value: Route.folder(f.id)) {
                            Label { RowText(f.name, "\(counts.workspaces) \(counts.workspaces == 1 ? "workspace" : "workspaces")") } icon: { Image(systemName: "folder.fill").foregroundStyle(Theme.named(WorkspaceLogic.resolveFolderAccent(folders, f.id) ?? "teal")) }
                        }
                        .contextMenu { folderActions(f) }
                    }
                }
            }
            Section(children.isEmpty ? "" : "Workspaces") {
                ForEach(shown) { w in WorkspaceRow(workspace: w) }
                if shown.isEmpty { query.isEmpty ? EmptyNote("No workspaces here", "folder", "Add one for an essay, module or project.") : EmptyNote("No match", "magnifyingglass", "No workspace has that in its title.") }
            }
            let archived = store.rows(Workspace.self).filter { $0.archivedAt != nil && $0.folderId == folderId }.sorted { $0.title < $1.title }
            if !archived.isEmpty, query.isEmpty {
                Section { DisclosureGroup("Archived (\(archived.count))") { ForEach(archived) { w in WorkspaceRow(workspace: w) } } }
            }
        }
        .studyList().syncsOnPull(model).searchable(text: $query, prompt: "Workspace titles")
        .navigationTitle(store.row(WorkspaceFolder.self, folderId)?.name ?? "Workspaces").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu("Add", systemImage: "plus") {
                Button("New workspace", systemImage: "doc.badge.plus") { name = ""; naming = .workspace }
                Button("New folder", systemImage: "folder.badge.plus") { name = ""; naming = .folder }
                if let folder = store.row(WorkspaceFolder.self, folderId) { Divider(); folderActions(folder) }
            }
        }
        .alert(title, isPresented: Binding { naming != nil } set: { if !$0 { naming = nil } }, presenting: naming) { kind in
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save") { save(kind) }
        }
        .confirmationDialog("Delete “\(deleting?.name ?? "")”?", isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } }, titleVisibility: .visible, presenting: deleting) { f in
            Button("Delete folder", role: .destructive) { store.deleteWorkspaceFolder(f) }
        } message: { _ in Text("What's inside moves up a level. Nothing in it is deleted.") }
    }
    private var title: String { switch naming { case .folder: "New folder"; case .rename: "Rename folder"; default: "New workspace" } }
    @ViewBuilder private func folderActions(_ f: WorkspaceFolder) -> some View {
        Button("Rename folder", systemImage: "pencil") { name = f.name; naming = .rename(f) }
        Button("Delete folder", systemImage: "trash", role: .destructive) { deleting = f }
    }
    private func save(_ kind: Naming) {
        let store = model.store, name = name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        switch kind {
        case .workspace: if let w = store.addWorkspace(name, folderId: folderId) { model.open(.workspace(w.id)) }
        case .folder: store.addWorkspaceFolder(name, parentId: folderId)
        case .rename(let f): store.update(WorkspaceFolder.self, f.id, [.name: .string(name)], summary: "Rename folder")
        }
    }
}

struct WorkspaceRow: View {
    @Environment(AppModel.self) private var model
    let workspace: Workspace
    var body: some View {
        let store = model.store, open = store.rows(Todo.self).count { $0.workspaceId == workspace.id && $0.completedAt == nil }
        NavigationLink(value: Route.workspace(workspace.id)) {
            Label {
                RowText(workspace.title, [workspace.moduleCode, open == 0 ? nil : "\(open) to do", workspace.subtitle == workspace.moduleCode ? nil : workspace.subtitle].compactMap { $0 }.joined(separator: " · "))
            } icon: { Image(systemName: workspace.moduleCode == nil ? "doc.text" : "graduationcap").foregroundStyle(Theme.named(WorkspaceLogic.resolveAccent(workspace, folders: store.rows(WorkspaceFolder.self)))) }
        }
        .swipeActions { Button(workspace.archivedAt == nil ? "Archive" : "Restore", systemImage: "archivebox") { archive() }.tint(Theme.warning) }
    }
    private func archive() {
        let store = model.store, was = workspace.archivedAt != nil
        store.setWorkspaceArchived(workspace, !was)
        model.say(was ? "Restored “\(workspace.title)”" : "Archived “\(workspace.title)”") { store.setWorkspaceArchived(workspace, was) }
    }
}

/// A workspace on a phone is for picking up a source, ticking something off, or adding a thought.
struct WorkspaceDetail: View {
    enum Page: String, CaseIterable { case sources = "Sources", todos = "Todos", log = "Log", time = "Time" }
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var page = Page.sources
    @State private var editing = false
    @State private var deleting = false

    var body: some View {
        let store = model.store
        if let w = store.row(Workspace.self, id) {
            List {
                Section {
                    if let subtitle = w.subtitle, !subtitle.isEmpty { Text(subtitle).foregroundStyle(Theme.secondary) }
                    if w.archivedAt != nil { HStack { Label("Archived", systemImage: "archivebox"); Spacer(); Button("Restore") { store.setWorkspaceArchived(w, false) } } }
                    TimerRow(workspaceId: id)
                }
                if let code = w.moduleCode {
                    let next = SessionLogic.splitByTime(store.sessions(), now: Date()).upcoming.filter { $0.moduleCode == code }.prefix(2)
                    if !next.isEmpty { Section("Next sessions") { ForEach(next, id: \.uid) { SessionRow(session: $0) } } }
                }
                Section {
                    Picker("Show", selection: $page) { ForEach(Page.allCases, id: \.self) { Text($0.rawValue) } }
                        .pickerStyle(.segmented).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
                switch page {
                case .sources: SourcesSection(workspace: w)
                case .todos: WorkspaceTodos(id: id)
                case .log: LogSection(id: id)
                case .time: TimeSection(workspace: w)
                }
            }
            .studyList().syncsOnPull(model).navigationTitle(w.title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu("More", systemImage: "ellipsis.circle") {
                    Button("Edit details", systemImage: "pencil") { editing = true }
                    ShareLink(item: export(w), preview: SharePreview(w.title)) { Label("Export as Markdown", systemImage: "square.and.arrow.up") }
                    Button(w.archivedAt == nil ? "Archive" : "Restore", systemImage: "archivebox") { store.setWorkspaceArchived(w, w.archivedAt == nil) }
                    Button("Delete", systemImage: "trash", role: .destructive) { deleting = true }
                }
            }
            .sheet(isPresented: $editing) { WorkspaceEditor(workspace: w) }
            .confirmationDialog("Delete “\(w.title)”?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete workspace", role: .destructive) { store.delete(Workspace.self, id, summary: "Delete “\(w.title)”"); dismiss() }
            } message: { Text("Its sources, notes and logged time go too, and can't be brought back. Archive it to keep them.") }
            .task(id: id) { store.noteWorkspaceOpened(id) }
        } else { EmptyNote("This workspace has gone", "folder", "It may have been deleted on another device.") }
    }
    private func export(_ w: Workspace) -> String {
        let store = model.store, todos = store.rows(Todo.self).filter { $0.workspaceId == id }, ids = Set(todos.map(\.id))
        return WorkspaceLogic.buildMarkdown(workspace: w, links: store.rows(WorkspaceLink.self).filter { $0.workspaceId == id }.sorted { $0.position < $1.position }, todos: todos.sorted { $0.createdAt < $1.createdAt },
                                            notes: store.rows(WorkspaceNote.self).filter { $0.workspaceId == id }.sorted { $0.createdAt > $1.createdAt },
                                            linkTodos: store.rows(WorkspaceLinkTodo.self).filter { ids.contains($0.todoId) }, timeLogs: store.rows(WorkspaceTimeLog.self).filter { $0.workspaceId == id })
    }
}

private struct WorkspaceEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var workspace: Workspace
    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $workspace.title, axis: .vertical)
                TextField("Subtitle", text: Binding { workspace.subtitle ?? "" } set: { workspace.subtitle = $0.isEmpty ? nil : $0 })
                Picker("Folder", selection: $workspace.folderId) {
                    ForEach(WorkspaceLogic.moveTargets(model.store.rows(WorkspaceFolder.self)), id: \.self) { Text(String(repeating: "   ", count: $0.depth) + $0.label).tag($0.id) }
                }
                Picker("Colour", selection: $workspace.color) {
                    Text("From folder").tag(String?.none)
                    ForEach(WorkspaceLogic.accents, id: \.self) { Text($0.capitalized).tag(String?.some($0)) }
                }
                Section { TextField("Module code", text: Binding { workspace.moduleCode ?? "" } set: { workspace.moduleCode = $0.isEmpty ? nil : $0.uppercased() }).textInputAutocapitalization(.characters).autocorrectionDisabled() } footer: { Text("With a module code, readings you add to that module's sessions are kept here.") }
                Section { LabeledContent("Minutes a week") { TextField("Not set", value: $workspace.weeklyMinutesTarget, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing).accessibilityLabel("Minutes a week") } } header: { Text("Weekly target") }
            }
            .navigationTitle("Edit workspace").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(workspace.title.trimmingCharacters(in: .whitespaces).isEmpty) } }
        }
    }
    private func save() {
        let w = workspace, target = w.weeklyMinutesTarget.flatMap { $0 > 0 ? $0 : nil }
        model.store.update(Workspace.self, w.id, [.title: .string(w.title.trimmingCharacters(in: .whitespaces)), .subtitle: JSONValue(w.subtitle), .folderId: JSONValue(w.folderId), .color: JSONValue(w.color),
                                                  .moduleCode: JSONValue(w.moduleCode), .weeklyMinutesTarget: JSONValue(target)], summary: "Edit “\(w.title)”")
        dismiss()
    }
}

private struct SourcesSection: View {
    @Environment(AppModel.self) private var model
    let workspace: Workspace
    @State private var url = ""
    @State private var editing: WorkspaceLink?
    @State private var bad = false

    var body: some View {
        let links = model.store.rows(WorkspaceLink.self).filter { $0.workspaceId == workspace.id }.sorted { ($0.position, $0.id) < ($1.position, $1.id) }
        let split = WorkspaceLogic.splitReadings(links), sources = WorkspaceLogic.partitionLinks(split.sources)
        Section {
            HStack {
                TextField("Paste a link", text: $url).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.done).onSubmit(add)
                if url.isEmpty { PasteButton(payloadType: URL.self) { urls in Task { @MainActor in if let first = urls.first { url = first.absoluteString; add() } } }.labelStyle(.iconOnly).tint(Theme.fill) } else { Button("Add", action: add).buttonStyle(.borderedProminent).tint(Theme.fill) }
            }
            ForEach(sources.open) { row($0) }
            if links.isEmpty { Text("Links you save here, or share from Safari, are kept with this work.").foregroundStyle(Theme.secondary) }
        }
        .alert("That isn't a link", isPresented: $bad) { Button("OK") {} } message: { Text("Paste a web address, like durham.ac.uk.") }
        .sheet(item: $editing) { LinkEditor(link: $0) }
        ForEach(WorkspaceLogic.groupByWeek(split.readings)) { group in
            Section { ForEach(group.links) { row($0) } } header: { HStack { Text(group.week == 0 ? "Readings" : "Week \(group.week)"); Spacer(); Text("\(group.progress.done) of \(group.progress.total) read") }.textCase(nil) }
        }
        if !sources.completed.isEmpty { Section { DisclosureGroup("Finished (\(sources.completed.count))") { ForEach(sources.completed) { row($0) } } } }
    }
    private func row(_ link: WorkspaceLink) -> some View {
        HStack(spacing: 0) {
            Tick("Finish \(link.title)", done: link.completedAt != nil) { model.store.setLinkDone(link, link.completedAt == nil) }
            if let to = URL(string: link.url) {
                Link(destination: to) { HStack { RowText(link.title, [WorkspaceLogic.sourceKind(link.kind).label, link.metaLabel ?? LinkLogic.domainOf(link.url)].joined(separator: " · "), struck: link.completedAt != nil); Spacer(minLength: 8); Image(systemName: "arrow.up.right").foregroundStyle(Theme.secondary) } }
                    .accessibilityHint("Opens outside the app")
            }
        }
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) { let gone = model.store.delete(WorkspaceLink.self, link.id, summary: "Delete “\(link.title)”"); model.say("Deleted “\(link.title)”") { model.store.restore(gone) } }.tint(Theme.danger)
            Button("Edit", systemImage: "pencil") { editing = link }.tint(Theme.accent)
        }
        .contextMenu {
            Button("Edit", systemImage: "pencil") { editing = link }
            if let citation = link.citation { Button("Copy citation", systemImage: "doc.on.doc") { UIPasteboard.general.string = citation; model.say("Copied citation") } }
            Button("Make a todo from this", systemImage: "checklist") {
                guard let todo = model.store.addTodo(link.title, workspaceId: workspace.id) else { return }
                model.store.linkTodo(todo.id, toSource: link.id); model.say("Added todo “\(link.title)”")
            }
        }
    }
    private func add() { if !url.isEmpty { if model.store.addLink(url, to: workspace.id) == nil { bad = true } else { url = "" } } }
}

private struct LinkEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var link: WorkspaceLink
    @State private var problem: String?
    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $link.title, axis: .vertical)
                TextField("Link", text: $link.url).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                Picker("Kind", selection: $link.kind) { ForEach(WorkspaceLogic.sourceKinds) { Text($0.label).tag($0.id) } }
                Picker("Reading for", selection: $link.week) { Text("Not a weekly reading").tag(Int?.none); ForEach(1...WorkspaceLogic.maxWeek, id: \.self) { Text("Week \($0)").tag(Int?.some($0)) } }
                TextField("Citation", text: Binding { link.citation ?? "" } set: { link.citation = $0.isEmpty ? nil : $0 }, axis: .vertical)
                if let problem { Text(problem).foregroundStyle(Theme.danger) }
            }
            .navigationTitle("Edit source").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save", action: save).disabled(link.title.trimmingCharacters(in: .whitespaces).isEmpty) } }
        }
    }
    private func save() {
        guard let url = LinkLogic.normalize(link.url) else { problem = "That isn't a link."; return }
        model.store.update(WorkspaceLink.self, link.id, [.title: .string(link.title), .url: .string(url), .kind: .string(link.kind), .week: JSONValue(link.week), .citation: JSONValue(link.citation)], summary: "Edit “\(link.title)”")
        dismiss()
    }
}

private struct WorkspaceTodos: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State private var title = ""
    @FocusState private var focused: Bool
    var body: some View {
        let todos = model.store.rows(Todo.self).filter { $0.workspaceId == id && $0.parentId == nil }, open = todos.filter { $0.completedAt == nil }.sorted { ($0.dueDate ?? "9", $0.createdAt) < ($1.dueDate ?? "9", $1.createdAt) }
        Section {
            TextField("Add a todo", text: $title).focused($focused).submitLabel(.next).onSubmit { if model.store.addTodo(title, workspaceId: id) != nil { title = ""; focused = true } }
            ForEach(open) { TodoRow(todo: $0) }
        }
        let done = todos.filter { $0.completedAt != nil }.sorted { $0.completedAt! > $1.completedAt! }
        if !done.isEmpty { Section { DisclosureGroup("Finished (\(done.count))") { ForEach(done) { TodoRow(todo: $0) } } } }
    }
}

private struct LogSection: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State private var text = ""
    @State private var kind = "note"
    @State private var tag: String?
    var body: some View {
        let notes = model.store.rows(WorkspaceNote.self).filter { $0.workspaceId == id }.sorted { $0.createdAt > $1.createdAt }
        Section {
            TextField("What did you work out?", text: $text, axis: .vertical).lineLimit(2...8)
            HStack {
                Picker("Kind", selection: $kind) { ForEach(WorkspaceLogic.noteKinds) { Label($0.label, systemImage: $0.symbol).tag($0.id) } }.labelsHidden()
                Spacer()
                Button("Add") { if model.store.addWorkspaceNote(text, to: id, kind: kind) != nil { text = "" } }.buttonStyle(.borderedProminent).tint(Theme.fill).disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        } footer: { Text("Entries can't be edited or deleted later. Use #tags to find them again.") }
        let tags = WorkspaceLogic.tagSuggestions(notes)
        if !tags.isEmpty { Picker("Tag", selection: $tag) { Text("All").tag(String?.none); ForEach(tags, id: \.self) { Text("#\($0)").tag(String?.some($0)) } } }
        ForEach(notes.filter { tag == nil || $0.tags.contains(tag!) }) { n in
            let k = WorkspaceLogic.noteKind(n.kind)
            VStack(alignment: .leading, spacing: 6) {
                Label(k.label, systemImage: k.symbol).font(.subheadline.weight(.medium)).foregroundStyle(Theme.named(k.accent))
                Text(n.body).textSelection(.enabled)
                if let foot = n.footnote { Text(foot).font(.footnote).foregroundStyle(Theme.secondary) }
                Text([Instant.parse(n.createdAt).map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "", n.tags.map { "#\($0)" }.joined(separator: " ")].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(Theme.secondary)
            }
        }
    }
}

private struct TimeSection: View {
    @Environment(AppModel.self) private var model
    let workspace: Workspace
    @State private var typed = ""
    @State private var day = Date()
    var body: some View {
        let store = model.store, logs = store.rows(WorkspaceTimeLog.self).filter { $0.workspaceId == workspace.id }.sorted { ($0.day, $0.createdAt) > ($1.day, $1.createdAt) }
        let sum = WorkspaceLogic.timeSummary(logs, now: Date())
        Section {
            if let target = workspace.weeklyMinutesTarget {
                ProgressView(value: min(Double(sum.thisWeek) / Double(max(target, 1)), 1)) { Text("\(WorkspaceLogic.formatMinutes(sum.thisWeek)) of \(WorkspaceLogic.formatMinutes(target)) this week") }.tint(Theme.accent)
            } else { LabeledContent("This week", value: WorkspaceLogic.formatMinutes(sum.thisWeek)) }
            LabeledContent("Last week", value: WorkspaceLogic.formatMinutes(sum.lastWeek))
            LabeledContent("Altogether", value: WorkspaceLogic.formatMinutes(sum.total))
        } footer: { Text("Time you added yourself. The focus timer keeps its own total.") }
        Section("Add time") {
            DatePicker("Day", selection: $day, in: ...Date(), displayedComponents: .date).environment(\.timeZone, LondonDay.zone)
            FlowRow { ForEach(WorkspaceLogic.quickMinutes, id: \.self) { m in Button(WorkspaceLogic.formatMinutes(m)) { add(m) }.chipStyle(on: false) } }
            HStack { TextField("Or type it: 1h 20m", text: $typed).onSubmit(addTyped); if !typed.isEmpty { Button("Add", action: addTyped).disabled(WorkspaceLogic.parseMinutesInput(typed) == nil) } }
        }
        if !logs.isEmpty {
            Section("Entries") {
                ForEach(logs.prefix(30)) { l in
                    LabeledContent { Text(WorkspaceLogic.formatMinutes(l.minutes)) } label: { RowText(CaptureLogic.shortDayLabel(l.day), l.note) }
                        .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { let gone = store.delete(WorkspaceTimeLog.self, l.id, summary: "Delete time"); model.say("Deleted \(WorkspaceLogic.formatMinutes(l.minutes))") { store.restore(gone) } }.tint(Theme.danger) }
                }
            }
        }
    }
    private func addTyped() { if let m = WorkspaceLogic.parseMinutesInput(typed) { add(m); typed = "" } }
    private func add(_ m: Int) { guard let l = model.store.logStudyTime(m, to: workspace.id, day: LondonDay.key(day)) else { return }; model.say("Added \(WorkspaceLogic.formatMinutes(m))") { model.store.delete(WorkspaceTimeLog.self, l.id, summary: "Undo time") } }
}

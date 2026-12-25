import SwiftUI
import StudyKit

/// One session, in the order you need it: where, what to do before, then what to follow up.
struct SessionDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    let uid: String
    @State private var newPrep = ""
    @State private var newConcept = ""
    @State private var note = ""
    @State private var opened: WorkspaceLink?
    @State private var asking: WorkspaceLink?
    @FocusState private var focus: Field?
    private enum Field { case prep, concept, note }

    var body: some View {
        let store = model.store
        if let s = store.session(uid) {
            let readings = store.rows(WorkspaceLink.self).filter { $0.sessionUid == uid }.sorted { ($0.position, $0.id) < ($1.position, $1.id) }
            let tasks = store.rows(SessionTask.self).filter { $0.sessionUid == uid }.sorted { ($0.position, $0.id) < ($1.position, $1.id) }
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(s.moduleName).font(.title2.bold())
                        Text("\(s.type) · \(SessionLogic.formatDay(s.start)), \(SessionLogic.formatTime(start: s.start, end: s.end))").foregroundStyle(Theme.secondary)
                        if let room = s.location { Label(room, systemImage: "mappin.and.ellipse").font(.headline) }
                        if s.tracked { PrepTags(session: s) }
                    }
                    if let next = readings.first(where: { $0.completedAt == nil }) {
                        Button { open(next) } label: { Label { RowText("Open next reading", next.title) } icon: { Image(systemName: "book") } }
                    }
                    if s.source == .calendar { Toggle("Track prep for this", isOn: Binding { s.tracked } set: { store.setTracked(s.ref, $0) }) }
                }
                if s.tracked {
                    let set = store.work().first { $0.session?.uid == uid }?.setWork ?? []
                    if !set.isEmpty { Section("Set for this session") { ForEach(set, id: \.keyDateId) { work in NavigationLink(value: Route.work("kd:\(work.keyDateId)")) { RowText(work.title, "“\(work.quote)”") } } } }
                    Section("Before") {
                        ForEach(readings) { link in
                            HStack(spacing: 0) {
                                Tick("Read \(link.title)", done: link.completedAt != nil) { store.setLinkDone(link, link.completedAt == nil) }
                                Button { open(link) } label: { HStack { RowText(link.title, [LinkLogic.domainOf(link.url), link.metaLabel].compactMap { $0 }.joined(separator: " · "), struck: link.completedAt != nil); Spacer(); Image(systemName: "arrow.up.right").foregroundStyle(Theme.secondary) } }.accessibilityHint("Opens outside the app")
                            }
                            .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { remove(link) }.tint(Theme.danger) }
                        }
                        taskRows(tasks.filter { $0.phase == "prep" })
                        TextField("Add a task or paste a link", text: $newPrep).focused($focus, equals: .prep).submitLabel(.done).onSubmit { addPrep(s) }
                    }
                    BlackboardSection(session: s)
                    Section("Note") { TextField("Anything to remember", text: $note, axis: .vertical).lineLimit(1...8).focused($focus, equals: .note) }
                    Section {
                        Button(s.prepDone ? "Undo: prep not done" : "Mark prep as done", systemImage: s.prepDone ? "arrow.uturn.backward" : "checkmark.circle.fill") {
                            store.setPrepDone(s.ref, !s.prepDone)
                            if !s.prepDone { model.say("Prep handed in") { store.setPrepDone(s.ref, false) } }
                        }
                        .bold().sensoryFeedback(.success, trigger: s.prepDone) { $1 }
                    } footer: { if !s.prepDone { Text("Prep only counts as done when you say so, even with everything ticked.") } }
                    if s.prepDone {
                        Section {
                            taskRows(tasks.filter { $0.phase == "post" })
                            TextField("Add something to review", text: $newConcept).focused($focus, equals: .concept).submitLabel(.next)
                                .onSubmit { store.addSessionTask(uid, phase: "post", title: newConcept); newConcept = ""; focus = .concept }
                            Button(s.notesDone ? "Undo: still to follow up" : "Nothing left to follow up", systemImage: s.notesDone ? "arrow.uturn.backward" : "checkmark") { store.setFollowUpDone(s.ref, !s.notesDone) }
                        } header: { Text("After") } footer: { Text("Follow-up is optional and never becomes late.") }
                    }
                    if let id = s.workspaceId, let w = store.row(Workspace.self, id) { NavigationLink(value: Route.workspace(id)) { Label(w.title, systemImage: "folder") } }
                }
            }
            .studyList().navigationTitle(s.moduleCode ?? s.type).navigationBarTitleDisplayMode(.inline)
            .onAppear { note = s.note ?? "" }
            .onChange(of: s.note) { old, new in if note == (old ?? "") { note = new ?? "" } }
            .onChange(of: focus) { old, _ in if old == .note { saveNote(s) } }.onDisappear { saveNote(s) }
            .onChange(of: phase) { _, now in if now == .active, let link = opened { opened = nil; if store.row(WorkspaceLink.self, link.id)?.completedAt == nil { asking = link } } }
            .confirmationDialog("Finished “\(asking?.title ?? "")”?", isPresented: Binding { asking != nil } set: { if !$0 { asking = nil } }, titleVisibility: .visible, presenting: asking) { link in
                Button("Yes, tick it") { store.setLinkDone(link, true) }
                Button("Not yet", role: .cancel) {}
            }
        } else { EmptyNote("Session not found", "clock", "It may have moved in your timetable. Pull down on Sessions to refresh.") }
    }

    private func taskRows(_ tasks: [SessionTask]) -> some View {
        ForEach(tasks) { task in
            HStack(spacing: 0) {
                Tick("Finish \(task.title)", done: task.doneAt != nil) { model.store.setSessionTaskDone(task, task.doneAt == nil) }
                RowText(task.title, task.url.map(LinkLogic.domainOf), struck: task.doneAt != nil)
                if let url = task.url.flatMap(URL.init) { Spacer(); Link(destination: url) { Image(systemName: "arrow.up.right").frame(width: 44, height: 44) }.accessibilityLabel("Open \(task.title)") }
            }
            .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { let gone = model.store.delete(SessionTask.self, task.id, summary: "Delete “\(task.title)”"); model.say("Deleted “\(task.title)”") { model.store.restore(gone) } }.tint(Theme.danger) }
        }
    }
    private func open(_ link: WorkspaceLink) { if let url = URL(string: link.url) { opened = link.completedAt == nil ? link : nil; openURL(url) } }
    private func remove(_ link: WorkspaceLink) { let gone = model.store.delete(WorkspaceLink.self, link.id, summary: "Delete “\(link.title)”"); model.say("Deleted “\(link.title)”") { model.store.restore(gone) } }
    /// A pasted link becomes a reading in the module's workspace; without a module it stays a task with a link.
    private func addPrep(_ s: SessionWithPrep) {
        let text = newPrep.trimmingCharacters(in: .whitespacesAndNewlines); newPrep = ""
        guard !text.isEmpty else { return }
        if LinkLogic.looksLikeUrl(text) {
            if model.store.addSessionReading(s.ref, moduleName: s.moduleName, url: text) == nil { model.store.addSessionTask(uid, phase: "prep", title: "", url: text) }
        } else { model.store.addSessionTask(uid, phase: "prep", title: text) }
        focus = .prep
    }
    private func saveNote(_ s: SessionWithPrep) { if note.trimmingCharacters(in: .whitespacesAndNewlines) != (s.note ?? "") { model.store.setSessionNote(s.ref, note) } }
}

import SwiftUI
import StudyKit

/// Opens on the session Will is on. References only: the words are always on another site.
struct BibleView: View {
    @Environment(AppModel.self) private var model
    @State private var importing = false
    @State private var ending: BibleStudy?
    var body: some View {
        let store = model.store, study = store.rows(BibleStudy.self).first { $0.status == "active" }
        List {
            if let study {
                let sessions = BibleLogic.sessions(of: study.id, in: store.rows(BibleStudySession.self)), progress = BibleLogic.progress(sessions)
                Section {
                    VStack(alignment: .leading, spacing: 4) { Text(study.title).font(.title3.bold()); if let d = study.details { Text(d).foregroundStyle(Theme.secondary) } }
                    ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1))) { Text("\(progress.done) of \(progress.total) sessions done").font(.subheadline) }.tint(Theme.accent)
                    if let now = BibleLogic.currentSession(sessions) { NavigationLink(value: Route.bibleSession(now.id)) { Label { RowText("Carry on: session \(now.sessionNumber)", name(now)) } icon: { Image(systemName: "book").foregroundStyle(Theme.accent) } } }
                    else { Button("Finish this study") { store.setStudyStatus(study, "completed"); model.say("Study finished") } }
                }
                Section("Sessions") { ForEach(sessions) { s in NavigationLink(value: Route.bibleSession(s.id)) { Label { RowText("\(s.sessionNumber). \(name(s))", nil, struck: s.completedAt != nil) } icon: { Image(systemName: s.completedAt == nil ? "circle" : "checkmark.circle.fill").foregroundStyle(s.completedAt == nil ? Theme.secondary : Theme.accent) } }.accessibilityValue(s.completedAt == nil ? "Not done" : "Done") } }
            } else { EmptyNote("No study on the go", "book", "Copy the prompt, ask an AI for a study, and paste its reply here."); Button("Start a study", systemImage: "plus") { importing = true } }
            Section {
                NavigationLink(value: Route.passages) { Label("Passages and notes", systemImage: "bookmark") }
                NavigationLink(value: Route.bibleHistory) { Label("Earlier studies", systemImage: "clock.arrow.circlepath") }
            }
        }
        .studyList().syncsOnPull(model).navigationTitle("Bible").navigationBarTitleDisplayMode(.inline)
        .toolbar { if let study { Menu("More", systemImage: "ellipsis.circle") { Button("Finish this study", systemImage: "checkmark") { store.setStudyStatus(study, "completed") }; Button("Archive this study", systemImage: "archivebox") { ending = study } } } }
        .sheet(isPresented: $importing) { StudyImport() }
        .confirmationDialog("Archive “\(ending?.title ?? "")”?", isPresented: Binding { ending != nil } set: { if !$0 { ending = nil } }, titleVisibility: .visible, presenting: ending) { s in Button("Archive") { store.setStudyStatus(s, "archived") } } message: { _ in Text("You'll find it under Earlier studies.") }
    }
    private func name(_ s: BibleStudySession) -> String { [model.store.row(BiblePassage.self, s.passageId).map(BibleLogic.formatReference), s.title].compactMap { $0 }.joined(separator: " · ") }
}

struct BibleHistory: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let store = model.store, old = store.rows(BibleStudy.self).filter { $0.status != "active" }.sorted { $0.startedAt > $1.startedAt }
        List {
            if old.isEmpty { EmptyNote("No earlier studies", "book", "Finished and archived studies are kept here.") }
            ForEach(old) { s in DisclosureGroup { ForEach(BibleLogic.sessions(of: s.id, in: store.rows(BibleStudySession.self))) { x in NavigationLink(value: Route.bibleSession(x.id)) { Text("\(x.sessionNumber). \(store.row(BiblePassage.self, x.passageId).map(BibleLogic.formatReference) ?? x.title ?? "")") } } } label: { RowText(s.title, "\(s.status == "completed" ? "Finished" : "Archived") · started \(PeopleLogic.formatDate(s.startedAt))") } }
        }
        .studyList().navigationTitle("Earlier studies").navigationBarTitleDisplayMode(.inline)
    }
}

struct BibleSessionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var drafts: [String: String] = [:]
    @FocusState private var focused: String?
    var body: some View {
        let store = model.store
        if let s = store.row(BibleStudySession.self, id) {
            let questions = store.rows(BibleSessionQuestion.self).filter { $0.sessionId == id }.sorted { $0.position < $1.position }
            List {
                if let p = store.row(BiblePassage.self, s.passageId) { Section { Text(BibleLogic.formatReference(p)).font(.title2.bold()); ReadLink(passage: p); NavigationLink("Notes on this passage", value: Route.passage(p.id)) } }
                ForEach(questions) { q in Section { Text(q.questionText).font(.headline); TextField("Your answer", text: Binding { drafts[q.id] ?? q.answerText ?? "" } set: { drafts[q.id] = $0 }, axis: .vertical).lineLimit(2...12).focused($focused, equals: q.id) } }
                Section {
                    Button(s.completedAt == nil ? "Finish session" : "Undo: not finished", systemImage: s.completedAt == nil ? "checkmark.circle.fill" : "arrow.uturn.backward") { save(questions); store.setBibleSessionDone(s, s.completedAt == nil); if s.completedAt == nil { model.say("Session finished") { store.setBibleSessionDone(s, false) }; dismiss() } }.bold()
                } footer: { let done = BibleLogic.answered(questions); Text("\(done.done) of \(done.total) answered. Answers are saved as you leave each one, so you can stop halfway.") }
            }
            .studyList().navigationTitle("Session \(s.sessionNumber)").navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
            .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { focused = nil } } }
            .onChange(of: focused) { save(questions) }.onDisappear { save(questions) }
        } else { EmptyNote("This session has gone", "book", "It may have been deleted on another device.") }
    }
    private func save(_ questions: [BibleSessionQuestion]) {
        for q in questions { if let text = drafts[q.id]?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text != q.answerText { model.store.answerQuestion(q, text) } }
    }
}

private struct ReadLink: View {
    let passage: BiblePassage
    var body: some View {
        var url = URLComponents(string: "https://www.biblegateway.com/passage/")!
        let _ = url.queryItems = [.init(name: "search", value: BibleLogic.formatReference(passage)), .init(name: "version", value: "NIVUK")]
        OutsideLink("Read it on Bible Gateway", url.string ?? "")
    }
}

struct PassagesView: View {
    @Environment(AppModel.self) private var model
    @State private var adding = false
    var body: some View {
        let store = model.store, notes = Dictionary(grouping: store.rows(BiblePassageNote.self), by: \.passageId)
        let noted = store.rows(BiblePassage.self).filter { notes[$0.id] != nil }.sorted { ($0.bookOrder, $0.chapter, $0.verseStart ?? 0) < ($1.bookOrder, $1.chapter, $1.verseStart ?? 0) }
        List {
            Section("With your notes") {
                if noted.isEmpty { Text("Passages you write a note on are kept here.").foregroundStyle(Theme.secondary) }
                ForEach(noted) { p in NavigationLink(value: Route.passage(p.id)) { RowText(BibleLogic.formatReference(p), notes[p.id]?.max { $0.createdAt < $1.createdAt }?.noteText) } }
            }
            ForEach(store.rows(BibleTopic.self).sorted { $0.sortOrder < $1.sortOrder }) { t in
                let held = store.rows(BibleTopicPassage.self).filter { $0.topicId == t.id }.sorted { $0.sortOrder < $1.sortOrder }
                if !held.isEmpty { DisclosureGroup(t.label) { ForEach(held) { x in if let p = store.row(BiblePassage.self, x.passageId) { NavigationLink(value: Route.passage(p.id)) { RowText(BibleLogic.formatReference(p), x.reason) } } } } }
            }
        }
        .studyList().syncsOnPull(model).navigationTitle("Passages").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Find a passage", systemImage: "plus") { adding = true } }.sheet(isPresented: $adding) { PassagePicker() }
    }
}

private struct PassagePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var book = "Psalms"
    @State private var chapter = 1
    @State private var from: Int?
    @State private var to: Int?
    var body: some View {
        NavigationStack {
            Form {
                Picker("Book", selection: $book) { ForEach(BibleLogic.books) { Text($0.name).tag($0.name) } }.pickerStyle(.navigationLink)
                LabeledContent("Chapter") { TextField("1", value: $chapter, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                LabeledContent("From verse") { TextField("Whole chapter", value: $from, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                LabeledContent("To verse") { TextField("Optional", value: $to, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                WorkButton("Open") { if let p = try await model.store.passage(book: book, chapter: chapter, from: from, to: from == nil ? nil : to) { dismiss(); model.paths[model.tab, default: []].append(.passage(p.id)) } }
                    .disabled(chapter < 1 || (from ?? 1) < 1 || (to.map { $0 < from ?? 1 } ?? false))
            }
            .navigationTitle("Find a passage").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

struct PassageView: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State private var note = ""
    @State private var question = ""
    var body: some View {
        let store = model.store
        if let p = store.row(BiblePassage.self, id) {
            let ref = BibleLogic.formatReference(p)
            List {
                Section { Text(ref).font(.title2.bold()); ReadLink(passage: p) }
                Section("Notes") {
                    TextField("Add a note", text: $note, axis: .vertical).lineLimit(2...8)
                    if !note.isEmpty { Button("Save note") { if store.addPassageNote(note, passage: id) != nil { note = "" } } }
                    ForEach(store.rows(BiblePassageNote.self).filter { $0.passageId == id }.sorted { $0.createdAt > $1.createdAt }) { n in
                        RowText(n.noteText, PeopleLogic.formatDate(n.createdAt)).textSelection(.enabled)
                            .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { store.delete(BiblePassageNote.self, n.id, summary: "Delete note"); model.say("Deleted note") { store.insert(n, summary: "Restore note") } }.tint(Theme.danger) }
                    }
                }
                Section {
                    TextField("What's confusing, or what to dig into?", text: $question, axis: .vertical)
                    Button("Copy a prompt for Claude", systemImage: "doc.on.doc") { UIPasteboard.general.string = BibleLogic.prompt(for: ref, note: question); model.say("Copied the prompt") }
                } header: { Text("Think it through") } footer: { Text("This only copies text. The app doesn't ask an AI about the Bible.") }
            }
            .studyList().navigationTitle(ref).navigationBarTitleDisplayMode(.inline)
        } else { EmptyNote("Passage not found", "book", "Look it up again under Passages.") }
    }
}

private struct StudyImport: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var topic = ""
    @State private var reply = ""
    @State private var checked: JSONValue?
    @State private var problem: String?
    var body: some View {
        NavigationStack {
            Form {
                Section { TextField("A book or theme", text: $topic); Button("Copy the prompt", systemImage: "doc.on.doc") { UIPasteboard.general.string = Self.prompt(topic); model.say("Copied the prompt") } } header: { Text("1. Ask any AI") } footer: { Text("Paste the prompt into Claude or another AI, then copy its whole reply.") }
                Section("2. Paste the reply") {
                    PasteButton(payloadType: String.self) { texts in Task { @MainActor in reply = texts.first ?? ""; check() } }.tint(Theme.fill)
                    TextField("Or type it here", text: $reply, axis: .vertical).lineLimit(3...6).font(.footnote.monospaced()).autocorrectionDisabled().textInputAutocapitalization(.never).onChange(of: reply) { checked = nil }
                    if checked == nil { Button("Check it", action: check).disabled(reply.isEmpty) }
                    if let problem { Text(problem).foregroundStyle(Theme.danger) }
                }
                if let study = checked {
                    Section("3. Start it") {
                        Text(study["title"].string ?? "Untitled").font(.headline)
                        ForEach(Array((study["sessions"].array ?? []).enumerated()), id: \.offset) { i, s in RowText("\(i + 1). \(s["title"].string ?? "Session")", "\(s["passage"]["book"].string ?? "") \(s["passage"]["chapter"].int ?? 0) · \(s["questions"].array?.count ?? 0) questions") }
                        WorkButton("Start this study") { try await model.store.importBibleStudy(study); dismiss() }.bold()
                    }
                }
            }
            .navigationTitle("Start a study").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
    /// AIs wrap JSON in words or a code fence, so only the outermost braces count.
    private func check() {
        problem = nil
        let text = if let a = reply.firstIndex(of: "{"), let b = reply.lastIndex(of: "}"), a < b { String(reply[a...b]) } else { reply }
        do {
            let study = try BibleLogic.parseImport(text)
            guard study["title"].string != nil, let sessions = study["sessions"].array, !sessions.isEmpty else { problem = "That has no title or sessions. Copy the whole reply and try again."; return }
            if let bad = sessions.compactMap({ $0["passage"]["book"].string }).first(where: { !BibleLogic.isValidBookName($0) }) { problem = "“\(bad)” isn't a book name the app knows."; return }
            checked = study
        } catch { problem = error.localizedDescription }
    }
    private static func prompt(_ topic: String) -> String {
        """
        Plan a short personal Bible study\(topic.isEmpty ? "" : " on \(topic)"): 4 to 6 sessions, each on one passage with 2 to 4 questions that make me think rather than recall. Don't quote any scripture.

        Reply with only this JSON:
        {"title": "…", "description": "…", "sessions": [{"title": "…", "passage": {"book": "Philippians", "chapter": 1, "verse_start": 1, "verse_end": 11}, "questions": ["…", "…"]}]}

        Use full English book names ("1 Corinthians", "Psalms"). Leave out verse_start and verse_end for a whole chapter.
        """
    }
}

import SwiftUI
import StudyKit

/// Type it, save it. Saving never waits for the network; sorting with AI is optional and always asks before writing.
struct CaptureView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// What was typed survives closing the sheet and the app being killed. Text opened from elsewhere, and the demo's, never replaces it.
    @AppStorage("captureText") private var stored = ""
    @State private var text = ""
    @State private var due: String?
    @State private var time: String?
    @State private var starred = false
    @State private var listId: String?
    @State private var drafts: [LocalCaptureDraft] = []
    @State private var saved = 0
    @State private var choosingDate = false
    @FocusState private var typing: Bool
    let prefill: String

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var link: String? { LinkLogic.looksLikeUrl(trimmed) ? LinkLogic.normalize(trimmed) : nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What's on your mind?", text: $text, axis: .vertical).font(.title3).lineLimit(3...10).focused($typing)
                        .accessibilityLabel("Capture")
                    if link == nil { options }
                }
                if let link { linkChoices(link) } else { Section { otherChoices } footer: { Text("Sorting splits a long note into todos, events and people. You check each one before it is saved.") } }
                if !drafts.isEmpty { DraftList(drafts: $drafts) { text = ""; filed() } }
            }
            .scrollContentBackground(.hidden).background(Theme.background)
            .navigationTitle("Capture").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                if link == nil { ToolbarItem(placement: .confirmationAction) { Button("Save") { saveTodo() }.bold().disabled(trimmed.isEmpty).keyboardShortcut(.return) } }
            }
            .sheet(isPresented: $choosingDate) { DueEditor(date: $due, time: $time).presentationDetents([.medium, .large]) }
            .sensoryFeedback(.success, trigger: saved)
            .onAppear { if !prefill.isEmpty { text = prefill } else if text.isEmpty, model.mode != .demo { text = stored }; typing = true }
            .onChange(of: text) { if prefill.isEmpty, model.mode != .demo { stored = text } }
            .onDisappear { model.sorting = nil }
        }
        .presentationDetents([.large])
    }

    private var options: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip("Today", on: due == LondonDay.key()) { toggle(LondonDay.key()) }
                chip("Tomorrow", on: due == LondonDay.shift(LondonDay.key(), 1)) { toggle(LondonDay.shift(LondonDay.key(), 1)) }
                chip(otherDay ?? "Date…", on: otherDay != nil) { choosingDate = true }
                chip("Star", on: starred) { starred.toggle() }
                Menu {
                    Picker("List", selection: $listId) {
                        Text("No list").tag(String?.none)
                        ForEach(model.store.rows(TodoList.self).sorted { $0.sortOrder < $1.sortOrder }) { Text($0.name).tag(String?.some($0.id)) }
                    }
                } label: { Text(model.store.row(TodoList.self, listId)?.name ?? "List").chipStyle(on: listId != nil) }
            }
        }
        .scrollIndicators(.hidden).buttonStyle(.borderless)
    }
    /// The due label when it isn't covered by the Today and Tomorrow chips.
    private var otherDay: String? {
        guard let due, time != nil || LondonDay.days(from: LondonDay.key(), to: due) > 1 || due < LondonDay.key() else { return nil }
        return TodoLogic.formatDue(dueDate: due, dueTime: time, completedAt: nil, todayKey: LondonDay.key())?.label
    }
    private func toggle(_ day: String) { due = due == day ? nil : day; if due == nil { time = nil } }
    private func chip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).chipStyle(on: on) }.accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private var otherChoices: some View {
        Button("Keep in Inbox", systemImage: "tray") {
            if model.sorting != nil { dismiss() } else if model.keepInInbox(trimmed) { finish("Kept in Inbox") }
        }
        .disabled(trimmed.isEmpty)
        WorkButton {
            typing = false
            let found = try await model.store.extractDrafts(trimmed)
            if found.isEmpty { throw StudyError.server(status: 200, message: "Nothing to sort was found in that. You can still save it as a todo.") }
            drafts = found.map { LocalCaptureDraft(draft: $0) }
        } label: { Label("Sort with AI", systemImage: "sparkles") }
        .disabled(trimmed.isEmpty)
    }

    @ViewBuilder private func linkChoices(_ url: String) -> some View {
        Section("Save this link to") {
            ForEach(model.store.recentWorkspaces.prefix(5)) { w in
                Button(w.title, systemImage: "folder") { model.store.addLink(url, to: w.id, title: linkTitle); finish("Saved to \(w.title)") }
            }
            Button("Apps", systemImage: "square.grid.2x2") { model.store.addQuickLink(url, title: linkTitle); finish("Saved to Apps") }
            Button("Inbox", systemImage: "tray") { if model.sorting != nil { dismiss() } else if model.keepInInbox(LinkLogic.domainOf(url), url: url) { finish("Kept in Inbox") } }
        }
    }

    private func saveTodo() {
        guard let todo = model.store.addTodo(trimmed, dueDate: due, dueTime: time, listId: listId, starred: starred) else { return }
        let store = model.store
        finish("Added “\(todo.title)”") { store.deleteTodo(todo.id) }
    }
    /// The words shared with a link, unless they're only its address.
    private var linkTitle: String? { model.sorting.flatMap { $0.text.isEmpty || LinkLogic.looksLikeUrl($0.text) ? nil : $0.text } }
    private func filed() { if let note = model.sorting { model.removeFromInbox(note); model.sorting = nil } }
    private func finish(_ message: String, undo: (() -> Void)? = nil) { saved += 1; text = ""; filed(); model.say(message, undo: undo); dismiss() }
}

extension View {
    func chipStyle(on: Bool) -> some View {
        font(.subheadline.weight(on ? .semibold : .regular)).foregroundStyle(on ? .white : Theme.text).padding(.horizontal, 14).frame(minHeight: 36)
            .background(on ? Theme.fill : Theme.well, in: .capsule).frame(minHeight: 44).contentShape(.rect)
    }
}

/// What the AI found, each waiting for a yes.
struct DraftList: View {
    @Environment(AppModel.self) private var model
    @Binding var drafts: [LocalCaptureDraft]
    let onAllDone: () -> Void
    @State private var editing: PersonDraft?

    var body: some View {
        Section("Check each one") {
            ForEach(drafts.filter { $0.status == .pending }) { item in
                VStack(alignment: .leading, spacing: 8) {
                    Tag(CaptureLogic.kindLabel(item.draft.kind), symbol(item.draft.kind), Theme.accent)
                    RowText(CaptureLogic.summaryText(item.draft, matchedPersonName: person(item)?.fullName), when(item.draft))
                    if let problem = CaptureLogic.draftProblem(item.draft) { Text(problem).font(.footnote).foregroundStyle(Theme.warning) }
                    if CaptureLogic.isActKind(item.draft.kind) { dueRow(item) }
                    HStack(spacing: 12) {
                        WorkButton(CaptureLogic.isActKind(item.draft.kind) ? "Save" : "Check and save") { try await confirm(item) }
                            .buttonStyle(.borderedProminent).tint(Theme.fill).disabled(CaptureLogic.draftProblem(item.draft) != nil)
                        Button("Leave out") { mark(item, .rejected) }.buttonStyle(.bordered)
                    }
                    .frame(minHeight: 44)
                }
                .padding(.vertical, 4)
            }
            if !drafts.contains(where: { $0.status == .pending }) { Text("All sorted.").foregroundStyle(Theme.secondary) }
        }
        .sheet(item: $editing) { PersonDraftSheet(draft: $0) { id in if let item = drafts.first(where: { $0.clientId == id }) { mark(item, .accepted) } } }
    }

    private func dueRow(_ item: LocalCaptureDraft) -> some View {
        DatePicker("Date", selection: Binding {
            item.draft.act?.dueDate.flatMap(LondonDay.start) ?? Date()
        } set: { day in
            if let i = drafts.firstIndex(where: { $0.clientId == item.clientId }) { drafts[i].draft.act?.dueDate = LondonDay.key(day) }
        }, displayedComponents: .date).font(.subheadline).environment(\.timeZone, LondonDay.zone).environment(\.calendar, LondonDay.calendar)
    }
    private func person(_ item: LocalCaptureDraft) -> Person? { CaptureLogic.matchedPerson(item.draft, in: model.store.rows(Person.self)) }
    private func when(_ d: CaptureDraft) -> String? {
        guard let day = d.act?.dueDate else { return d.act?.notes }
        return TodoLogic.formatDue(dueDate: day, dueTime: d.act?.dueTime, completedAt: nil, todayKey: LondonDay.key())?.label
    }
    private func symbol(_ kind: CaptureDraft.Kind) -> String {
        switch kind { case .todo: "checkmark.circle"; case .educationTask: "graduationcap"; case .calendarEvent: "calendar"; case .logInteraction: "bubble.left.and.bubble.right"; default: "person" }
    }
    private func mark(_ item: LocalCaptureDraft, _ status: LocalCaptureDraft.Status) {
        drafts = CaptureLogic.setting(status, of: item.clientId, in: drafts)
        if !drafts.contains(where: { $0.status == .pending }) { onAllDone() }
    }

    private func confirm(_ item: LocalCaptureDraft) async throws {
        let store = model.store
        guard let act = CaptureLogic.actDraft(item.draft) else { editing = PersonDraft(id: item.clientId, draft: item.draft); return }
        switch item.draft.kind {
        case .todo: store.addTodo(act.title, id: item.clientId, notes: act.notes, dueDate: act.dueDate, dueTime: act.dueTime)
        case .educationTask: store.addEducationTask(act.title, dueDate: act.dueDate, notes: act.notes)
        case .calendarEvent: try await store.createEvent(title: act.title, date: act.dueDate ?? "", time: act.dueTime, notes: act.notes)
        default: return
        }
        mark(item, .accepted)
    }
}

/// A person or conversation draft, opened in its own form.
struct PersonDraft: Identifiable, Hashable { let id: String; let draft: CaptureDraft }

/// A day, and a time if wanted.
struct DueEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var date: String?
    @Binding var time: String?

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Day", selection: Binding { date.flatMap(LondonDay.start) ?? Date() } set: { date = LondonDay.key($0) }, displayedComponents: .date).datePickerStyle(.graphical)
                Toggle("Remind at a time", isOn: Binding { time != nil } set: { time = $0 ? "09:00" : nil; if $0, date == nil { date = LondonDay.key() } })
                if time != nil {
                    DatePicker("Time", selection: Binding { LondonDay.date(date ?? LondonDay.key(), time ?? "09:00") ?? Date() } set: { time = LondonDay.time($0) }, displayedComponents: .hourAndMinute)
                }
                Button("No date", role: .destructive) { date = nil; time = nil; dismiss() }
            }
            .environment(\.timeZone, LondonDay.zone)
            .navigationTitle("Due").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { if date == nil { date = LondonDay.key() }; dismiss() } }
        }
    }
}

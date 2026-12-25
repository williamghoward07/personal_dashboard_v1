import SwiftUI
import StudyKit

/// The Education module: coursework by module, soonest first.
struct CourseworkView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: CourseworkTask?

    var body: some View {
        let store = model.store, tasks = store.rows(CourseworkTask.self), modules = store.rows(EducationModule.self).sorted { ($0.name ?? "") < ($1.name ?? "") }
        let captured = store.rows(EducationTask.self).filter { $0.completedAt == nil }.sorted { ($0.dueDate ?? "9") < ($1.dueDate ?? "9") }
        List {
            if tasks.isEmpty, modules.isEmpty { EmptyNote("No coursework yet", "doc.text", "Assignments from Blackboard are in the work list. Coursework you plan yourself goes here.") }
            ForEach(modules) { m in
                Section {
                    ForEach(tasks.filter { $0.moduleId == m.id }.sorted(by: soonest)) { CourseworkRow(task: $0) }
                    NavigationLink("Module details", value: Route.module(m.id)).font(.subheadline)
                } header: { Text([store.row(AcademicYear.self, m.yearId)?.name, m.name].compactMap { $0 }.joined(separator: " · ")).textCase(nil) }
            }
            let loose = tasks.filter { t in !modules.contains { $0.id == t.moduleId } }.sorted(by: soonest)
            if !loose.isEmpty { Section("No module") { ForEach(loose) { CourseworkRow(task: $0) } } }
            if !captured.isEmpty {
                Section("Captured study tasks") {
                    ForEach(captured) { t in
                        HStack(spacing: 0) {
                            Tick("Finish \(t.title)", done: false) { store.setEducationTaskDone(t, true); model.say("Finished “\(t.title)”") { store.setEducationTaskDone(t, false) } }
                            RowText(t.title, TodoLogic.formatDue(dueDate: t.dueDate, dueTime: nil, completedAt: nil, todayKey: LondonDay.key())?.label)
                        }
                    }
                }
            }
        }
        .studyList().syncsOnPull(model).navigationTitle("Coursework").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add", systemImage: "plus") { editing = CourseworkTask(moduleId: modules.first?.id, status: "Not started", title: "") } }
        .sheet(item: $editing) { CourseworkEditor(task: $0) }
    }
    private func soonest(_ a: CourseworkTask, _ b: CourseworkTask) -> Bool {
        let done = { (t: CourseworkTask) in ["Done", "Submitted"].contains(t.status) }
        return done(a) != done(b) ? !done(a) : (a.dueDate ?? "9", a.id) < (b.dueDate ?? "9", b.id)
    }
}

struct CourseworkRow: View {
    @Environment(AppModel.self) private var model
    let task: CourseworkTask
    var body: some View {
        let done = ["Done", "Submitted"].contains(task.status)
        NavigationLink(value: Route.courseworkTask(task.id)) {
            VStack(alignment: .leading, spacing: 5) {
                RowText(task.title ?? "Untitled", nil, struck: done)
                FlowRow {
                    if let due = TodoLogic.formatDue(dueDate: task.dueDate, dueTime: nil, completedAt: done ? "" : nil, todayKey: LondonDay.key()) { Tag(due.label, "clock", due.overdue ? Theme.danger : Theme.secondary) }
                    if let status = task.status { Tag(status, done ? "checkmark" : nil, done ? Theme.named("mint") : Theme.secondary) }
                    if let weight = task.creditWeight { Tag("\(weight)%") }
                    if !done, let risk = EducationLogic.taskRisk(task, minutesLogged: EducationLogic.minutesByTask(model.store.rows(TaskTimeLog.self))[task.id] ?? 0, today: LondonDay.key()), risk.riskLevel != .low { Tag("At risk: \(risk.minutesLogged) min done", "exclamationmark.circle", Theme.warning) }
                }
            }
        }
    }
}

struct CourseworkDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var editing = false
    @State private var deleting = false

    var body: some View {
        let store = model.store
        if let t = store.row(CourseworkTask.self, id) {
            let logged = store.rows(TaskTimeLog.self).filter { $0.taskId == id }.sorted { $0.date > $1.date }, links = store.rows(TaskResearchLink.self).filter { $0.taskId == id }
            List {
                Section {
                    Text(t.title ?? "Untitled").font(.title2.bold())
                    Picker("Status", selection: Binding { t.status ?? "Not started" } set: { store.setCourseworkStatus(t, $0) }) { ForEach(CourseworkEditor.statuses, id: \.self) { Text($0) } }
                    LabeledContent("Due", value: t.dueDate.map(CaptureLogic.shortDayLabel) ?? "No date")
                    if let weight = t.creditWeight { LabeledContent("Worth", value: "\(weight)%") }
                    if let grade = t.grade { LabeledContent("Grade", value: grade) }
                    if let details = t.details, !details.isEmpty { Text(details) }
                    if let notes = t.notes, !notes.isEmpty { Text(notes).textSelection(.enabled) }
                }
                Section {
                    ForEach(logged.prefix(10)) { LabeledContent(CaptureLogic.shortDayLabel($0.date), value: "\($0.minutesSpent) min") }
                    Menu("Add time", systemImage: "plus") { ForEach([15, 25, 45, 60, 90, 120], id: \.self) { m in Button("\(m) minutes") { store.logTaskTime(id, minutes: m, day: LondonDay.key()) } } }
                } header: { Text("Time: \(logged.map(\.minutesSpent).reduce(0, +)) min") }
                if !links.isEmpty {
                    Section("Research") {
                        ForEach(links) { l in
                            if let p = store.row(PerplexityLink.self, l.perplexityLinkId) { OutsideLink(p.title, p.url) }
                            if let p = store.row(Prompt.self, l.promptId) { Button(p.title, systemImage: "doc.on.doc") { UIPasteboard.general.string = p.prompt; model.say("Copied “\(p.title)”") } }
                        }
                    }
                }
                Button("Delete", role: .destructive) { deleting = true }
            }
            .studyList().navigationTitle("Coursework").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Edit") { editing = true } }.sheet(isPresented: $editing) { CourseworkEditor(task: t) }
            .confirmationDialog("Delete “\(t.title ?? "")”?", isPresented: $deleting, titleVisibility: .visible) { Button("Delete it and its time", role: .destructive) { store.delete(CourseworkTask.self, id, summary: "Delete “\(t.title ?? "")”"); dismiss() } }
        } else { EmptyNote("This coursework has gone", "doc.text", "It may have been deleted on another device.") }
    }
}

struct CourseworkEditor: View {
    static let statuses = ["Not started", "In progress", "Submitted", "Done"]
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var task: CourseworkTask

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: Binding { task.title ?? "" } set: { task.title = $0 }, axis: .vertical)
                Picker("Module", selection: $task.moduleId) { Text("None").tag(String?.none); ForEach(model.store.rows(EducationModule.self).sorted { ($0.name ?? "") < ($1.name ?? "") }) { Text($0.name ?? "Module").tag(String?.some($0.id)) } }
                Toggle("Has a due date", isOn: Binding { task.dueDate != nil } set: { task.dueDate = $0 ? LondonDay.key() : nil })
                if task.dueDate != nil { DatePicker("Due", selection: Binding { task.dueDate.flatMap(LondonDay.start) ?? Date() } set: { task.dueDate = LondonDay.key($0) }, displayedComponents: .date).environment(\.timeZone, LondonDay.zone) }
                LabeledContent("Worth (%)") { TextField("Not set", value: $task.creditWeight, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing).accessibilityLabel("Worth, percent") }
                LabeledContent("Grade") { TextField("Not set", text: Binding { task.grade ?? "" } set: { task.grade = $0.isEmpty ? nil : $0 }).multilineTextAlignment(.trailing).accessibilityLabel("Grade") }
                TextField("Description", text: Binding { task.details ?? "" } set: { task.details = $0.isEmpty ? nil : $0 }, axis: .vertical)
                TextField("Notes", text: Binding { task.notes ?? "" } set: { task.notes = $0.isEmpty ? nil : $0 }, axis: .vertical)
            }
            .navigationTitle("Coursework").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled((task.title ?? "").trimmingCharacters(in: .whitespaces).isEmpty) } }
        }
    }
    private func save() {
        let store = model.store, title = task.title ?? ""
        if store.row(CourseworkTask.self, task.id) == nil { store.insert(task, summary: "Add “\(title)”") } else {
            store.update(CourseworkTask.self, task.id, [.title: .string(title), .moduleId: JSONValue(task.moduleId), .dueDate: JSONValue(task.dueDate), .creditWeight: JSONValue(task.creditWeight),
                                                        .grade: JSONValue(task.grade), .details: JSONValue(task.details), .notes: JSONValue(task.notes)], summary: "Edit “\(title)”")
        }
        dismiss()
    }
}

/// A module's topics and OneNote pages.
struct ModuleDetail: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State private var pages: [StudyStore.OneNotePage]?
    @State private var topic = ""

    var body: some View {
        let store = model.store
        if let m = store.row(EducationModule.self, id) {
            List {
                Section("Topics") {
                    ForEach(store.rows(Topic.self).filter { $0.moduleId == id }.sorted { ($0.confidence ?? 0, $0.name ?? "") < ($1.confidence ?? 0, $1.name ?? "") }) { t in
                        Picker(t.name ?? "Topic", selection: Binding { t.confidence ?? 0 } set: { store.update(Topic.self, t.id, [.confidence: .init($0)], summary: "Rate topic") }) { ForEach(0...5, id: \.self) { Text($0 == 0 ? "Not rated" : "\($0) of 5").tag($0) } }
                            .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { let gone = store.delete(Topic.self, t.id, summary: "Delete topic"); model.say("Deleted topic") { store.restore(gone) } }.tint(Theme.danger) }
                    }
                    TextField("Add a topic", text: $topic).onSubmit { if !topic.isEmpty { store.insert(Topic(moduleId: id, name: topic), summary: "Add topic"); topic = "" } }
                }
                Section {
                    if let section = m.onenoteSectionId {
                        ForEach(pages ?? []) { p in if let url = p.links?.oneNoteClientUrl?.href ?? p.links?.oneNoteWebUrl?.href { OutsideLink(p.title ?? "Untitled page", url) } else { Text(p.title ?? "Untitled page") } }
                        if pages?.isEmpty == true { Text("This section has no pages.").foregroundStyle(Theme.secondary) }
                        WorkButton(pages == nil ? "Show pages" : "Refresh pages") { pages = try await store.oneNotePages(section: section) }
                    } else { Text("Link a OneNote section to this module on the website.").foregroundStyle(Theme.secondary) }
                } header: { Text("OneNote") } footer: { Text("Pages open in OneNote.") }
            }
            .studyList().navigationTitle(m.name ?? "Module").navigationBarTitleDisplayMode(.inline)
            .onAppear { if pages == nil, let section = m.onenoteSectionId { pages = try? store.reply("onenote-\(section)")?.value["pages"].decode([StudyStore.OneNotePage].self) } }
        } else { EmptyNote("This module has gone", "graduationcap", "It may have been deleted on another device.") }
    }
}

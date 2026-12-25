import SwiftUI
import StudyKit

struct ListsView: View {
    enum Page: String, CaseIterable { case todos = "Todos", inbox = "Inbox", habits = "Habits" }
    @Environment(AppModel.self) private var model
    @AppStorage("listsPage") private var page = Page.todos

    var body: some View {
        Group {
            switch page {
            case .todos: TodosView()
            case .inbox: InboxView()
            case .habits: HabitsView()
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Picker("Show", selection: $page) {
                ForEach(Page.allCases, id: \.self) { Text($0 == .inbox && !model.inbox.isEmpty ? "Inbox (\(model.inbox.count))" : $0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented).padding(.horizontal, 20).padding(.vertical, 8).background(Theme.background)
        }
        .navigationTitle(page.rawValue).navigationBarTitleDisplayMode(.inline)
    }
}

struct TodosView: View {
    @Environment(AppModel.self) private var model
    @State private var filter = TodoLogic.Filter()
    @State private var justDone: Set<String> = []
    @State private var showDone = false

    var body: some View {
        let store = model.store, today = LondonDay.key(), all = store.rows(Todo.self)
        let groups = TodoLogic.extendedGroups(TodoLogic.visible(all, filter: filter, recentlyCompleted: justDone, todayKey: today), todayKey: today)
        List {
            SyncNote()
            if showDone {
                let done = TodoLogic.completedSections(all, filter: filter, todayKey: today)
                if done.isEmpty { EmptyNote("Nothing finished yet", "checkmark.circle", "Finished todos are kept here by day.") }
                ForEach(done.prefix(30)) { s in Section(s.label == "Today" ? "Today" : CaptureLogic.shortDayLabel(s.label)) { rows(s.todos) } }
            } else {
                let sections = [("Overdue", groups.overdue), ("Today", groups.today), ("Tomorrow", groups.tomorrow), ("This week", groups.thisWeek), ("Later", groups.later), ("No date", groups.noDate)].filter { !$0.1.isEmpty }
                if sections.isEmpty {
                    if filter == .init() { EmptyNote("Nothing to do", "checkmark.circle", "Add a todo with the + button.") } else { EmptyNote("Nothing here", "line.3.horizontal.decrease.circle", "No open todos match this filter.") }
                }
                ForEach(sections, id: \.0) { title, todos in Section(title) { rows(todos) } }
            }
        }
        .studyList().syncsOnPull(model)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Toggle("Starred only", systemImage: "star", isOn: $filter.starredOnly)
                    Toggle("Finished", systemImage: "checkmark.circle", isOn: $showDone)
                    Picker("List", selection: $filter.listId) {
                        Text("All lists").tag(String?.none)
                        ForEach(store.rows(TodoList.self).sorted { $0.sortOrder < $1.sortOrder }) { Text($0.name).tag(String?.some($0.id)) }
                    }
                } label: { Label("Filter", systemImage: filter == .init() && !showDone ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") }
            }
        }
    }
    private func rows(_ todos: [Todo]) -> some View { ForEach(todos) { TodoRow(todo: $0) { justDone.insert($0) } } }
}

/// One todo, wherever it is shown. Tap the circle to finish, the row to open; swipe to star or delete.
struct TodoRow: View {
    @Environment(AppModel.self) private var model
    let todo: Todo
    var onToggle: (String) -> Void = { _ in }

    var body: some View {
        let store = model.store, due = TodoLogic.formatDue(todo, todayKey: LondonDay.key()), steps = store.rows(Todo.self).filter { $0.parentId == todo.id }
        HStack(spacing: 0) {
            Tick("Finish \(todo.title)", done: todo.completedAt != nil) { onToggle(todo.id); model.finish(todo) }
            NavigationLink(value: Route.todo(todo.id)) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        RowText(todo.title, nil, struck: todo.completedAt != nil)
                        if todo.starred { Image(systemName: "star.fill").imageScale(.small).foregroundStyle(Theme.named("amber")).accessibilityLabel("Starred") }
                    }
                    let list = store.row(TodoList.self, todo.listId), space = store.row(Workspace.self, todo.workspaceId)
                    if due != nil || list != nil || space != nil || !steps.isEmpty {
                        FlowRow {
                            if let due { Tag(due.label, due.overdue ? "exclamationmark.circle" : "clock", due.overdue ? Theme.danger : Theme.secondary) }
                            if let list { Tag(list.name, nil, Theme.named(list.color)) }
                            if let space { Tag(space.title, "folder", Theme.named(space.color ?? "teal")) }
                            if !steps.isEmpty { Tag("\(steps.count { $0.completedAt != nil }) of \(steps.count)", "list.bullet") }
                        }
                    }
                }
            }
        }
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) { store.deleteWithUndo(todo, model) }.tint(Theme.danger)
        }
        .swipeActions(edge: .leading) {
            Button(todo.starred ? "Unstar" : "Star", systemImage: todo.starred ? "star.slash" : "star") { store.setTodoStarred(todo.id, !todo.starred) }.tint(Theme.named("amber"))
        }
    }
}

struct InboxView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.inbox.isEmpty { EmptyNote("Inbox is empty", "tray", "Notes you keep from Capture, and things you share from other apps, wait here until you sort them.") }
            ForEach(model.inbox) { note in
                Button { model.sorting = note; model.sheet = .capture(note.url ?? note.text) } label: {
                    HStack { RowText(note.text, note.url.map(LinkLogic.domainOf) ?? note.createdAt.formatted(.relative(presentation: .named))); Spacer(); Text("Sort").foregroundStyle(Theme.accent) }
                }
                .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) { model.removeFromInbox(note); model.say("Deleted note") { model.restoreToInbox(note) } }.tint(Theme.danger)
                    Button("Todo", systemImage: "checkmark.circle") { model.store.addTodo(note.text, id: note.id, notes: note.url); model.removeFromInbox(note); model.say("Moved to Todos") }.tint(Theme.accent)
                }
            }
            if !model.inbox.isEmpty { Section { Text("Kept on this phone only until sorted.").font(.footnote).foregroundStyle(Theme.secondary).listRowBackground(Color.clear) } }
        }
        .studyList().syncsOnPull(model)
    }
}

/// Tags that wrap on to the next line.
struct FlowRow: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { place(subviews, proposal.width ?? .infinity).size }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, p) in zip(subviews, place(subviews, bounds.width).points) { view.place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: ProposedViewSize(width: bounds.width, height: nil)) }
    }
    private func place(_ subviews: Subviews, _ width: CGFloat) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let ideal = view.sizeThatFits(.unspecified), size = ideal.width > width ? view.sizeThatFits(ProposedViewSize(width: width, height: nil)) : ideal
            if x > 0, x + size.width > width + 0.5 { x = 0; y += row + spacing; row = 0 }
            points.append(CGPoint(x: x, y: y)); x += size.width + spacing; row = max(row, size.height); widest = max(widest, x - spacing)
        }
        return (points, CGSize(width: widest.rounded(.up), height: y + row))
    }
}

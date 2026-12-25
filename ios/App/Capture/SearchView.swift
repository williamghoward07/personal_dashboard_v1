import SwiftUI
import StudyKit

/// Finds things on this phone as you type. "Ask AI" is a separate button that needs the website.
struct SearchView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var query: String
    @State private var answer: (question: String, text: String, sources: [SearchHit])?
    @State private var shown = true

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let hits = SearchHit.find(trimmed, in: model.store)
        NavigationStack {
            List {
                if let answer, answer.question == trimmed {
                    Section("Answer") { Text(answer.text).textSelection(.enabled) }
                    if !answer.sources.isEmpty { Section("From") { rows(answer.sources) } }
                } else if trimmed.isEmpty {
                    EmptyNote("Search everything", "magnifyingglass", "Todos, workspaces, sources, people, money, habits, prompts and apps on this phone.")
                } else {
                    if hits.isEmpty { EmptyNote("Nothing found", "magnifyingglass", "Try fewer words, or ask AI.") }
                    ForEach(Dictionary(grouping: hits, by: \.kind).sorted { a, b in hits.firstIndex { $0.kind == a.key }! < hits.firstIndex { $0.kind == b.key }! }, id: \.key) { kind, found in
                        Section(kind) { rows(found) }
                    }
                }
                if !trimmed.isEmpty, answer?.question != trimmed {
                    Section {
                        WorkButton {
                            let question = trimmed, reply = try await model.store.searchSite(question, ask: true)
                            answer = (question, reply.answer ?? "No answer came back.", reply.results.map(SearchHit.init))
                        } label: { Label("Ask AI about “\(trimmed)”", systemImage: "sparkles") }
                    } footer: { Text("Uses one AI call on the website. It reads your own data only.") }
                }
            }
            .studyList()
            .navigationTitle("Search").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, isPresented: $shown, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find anything")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }

    private func rows(_ hits: [SearchHit]) -> some View {
        ForEach(hits) { hit in
            Button { model.open(hit.route) } label: { Label { RowText(hit.title, hit.detail) } icon: { Image(systemName: hit.symbol) } }
        }
    }
}

struct SearchHit: Identifiable, Hashable {
    var kind: String, title: String, detail: String?, symbol: String, route: Route, id: String

    init(kind: String, title: String, detail: String?, symbol: String, route: Route, id: String) {
        self.kind = kind; self.title = title; self.detail = detail; self.symbol = symbol; self.route = route; self.id = id
    }
    init(_ r: SearchResult) {
        let (kind, symbol, route): (String, String, Route) = switch r.module {
        case .people: ("People", "person", .person(r.id))
        case .tasks: ("Coursework", "graduationcap", .courseworkTask(r.id))
        case .todos: ("Todos", "checkmark.circle", .todo(r.id))
        case .transactions: ("Money", "sterlingsign.circle", .money)
        case .habits: ("Habits", "repeat", .habit(r.id))
        case .prompts: ("Research", "text.quote", .research)
        }
        self.init(kind: kind, title: r.title, detail: r.subtitle, symbol: symbol, route: route, id: "\(r.module.rawValue)-\(r.id)")
    }

    /// The website's own search rules, plus places the website can't search: workspaces, sources, notes, conversations and apps.
    @MainActor static func find(_ query: String, in store: StudyStore, now: Date = Date()) -> [SearchHit] {
        guard query.count > 1 else { return [] }
        let words = query.lowercased().split(separator: " ").map(String.init)
        func has(_ fields: String?...) -> Bool { let text = fields.compactMap { $0 }.joined(separator: " ").lowercased(); return words.allSatisfy(text.contains) }
        let spaces = Dictionary(uniqueKeysWithValues: store.rows(Workspace.self).map { ($0.id, $0) })
        var hits = spaces.values.filter { $0.archivedAt == nil && has($0.title, $0.subtitle) }.sorted { $0.title < $1.title }
            .map { SearchHit(kind: "Workspaces", title: $0.title, detail: $0.subtitle, symbol: "folder", route: .workspace($0.id), id: "w-\($0.id)") }
        hits += LocalSearch.run(query: query, in: store.corpus, now: now).map(SearchHit.init)
        hits += store.rows(WorkspaceLink.self).filter { has($0.title, $0.url, $0.citation) }.prefix(8)
            .map { SearchHit(kind: "Sources", title: $0.title, detail: spaces[$0.workspaceId]?.title, symbol: "link", route: .workspace($0.workspaceId), id: "l-\($0.id)") }
        hits += store.rows(WorkspaceNote.self).filter { has($0.body) }.sorted { $0.createdAt > $1.createdAt }.prefix(5)
            .map { SearchHit(kind: "Notes", title: $0.body, detail: spaces[$0.workspaceId]?.title, symbol: "note.text", route: .workspace($0.workspaceId), id: "n-\($0.id)") }
        hits += store.rows(Interaction.self).filter { has($0.title, $0.summary) }.sorted { $0.occurredAt > $1.occurredAt }.prefix(5)
            .map { SearchHit(kind: "Conversations", title: $0.title ?? $0.summary, detail: PeopleLogic.formatDate($0.occurredAt), symbol: "bubble.left.and.bubble.right", route: .conversation($0.id), id: "c-\($0.id)") }
        hits += store.rows(QuickLink.self).filter { $0.archivedAt == nil && has($0.title, $0.url) }.sorted { $0.sortOrder < $1.sortOrder }.prefix(5)
            .map { SearchHit(kind: "Apps", title: $0.title, detail: LinkLogic.domainOf($0.url), symbol: "square.grid.2x2", route: .apps, id: "a-\($0.id)") }
        return hits
    }
}

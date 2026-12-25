import Foundation

// The whole workspace as one Markdown document (lib/workspaces/export-markdown.ts).

extension WorkspaceLogic {
    /// "4 Sept 2026", in London.
    private static func exportDate(_ iso: String) -> String {
        guard let date = Instant.parse(iso), let p = EnglishDate.parts(LondonDay.key(date)) else { return "Invalid Date" }
        return "\(p.day) \(EnglishDate.intlShort(p.month)) \(p.year)"
    }
    private static func exportDateTime(_ iso: String) -> String {
        guard let date = Instant.parse(iso) else { return "Invalid Date" }
        return "\(exportDate(iso)), \(LondonDay.time(date))"
    }

    /// Pass rows as the web loads them: links by position, todos oldest first, notes newest first.
    public static func buildMarkdown(workspace: Workspace, links all: [WorkspaceLink], todos: [Todo], notes: [WorkspaceNote],
                                     linkTodos: [WorkspaceLinkTodo], timeLogs: [WorkspaceTimeLog] = []) -> String {
        func set(_ s: String?) -> String? { s?.isEmpty == false ? s : nil }
        var lines: [String] = []
        let split = splitReadings(all)
        let links = split.sources, readings = split.readings

        lines.append("# \(workspace.title)")
        if let subtitle = set(workspace.subtitle) { lines.append("*\(subtitle)*") }
        lines.append("")
        let state = set(workspace.archivedAt).map { "Archived \(exportDate($0))" } ?? "Active"
        lines.append("Created \(exportDate(workspace.createdAt)) · \(state)")
        lines.append("")

        lines.append("## Sources (\(links.count))")
        lines.append("")
        if links.isEmpty {
            lines.append("_No sources._")
        } else {
            func push(_ link: WorkspaceLink) {
                let attached = linkTodos.filter { $0.workspaceLinkId == link.id }
                    .compactMap { lt in set(todos.first { $0.id == lt.todoId }?.title) }
                lines.append("- **\(link.title)** — <\(link.url)>")
                let meta = [sourceKind(link.kind).label, set(link.metaLabel), "added \(exportDate(link.createdAt))"]
                    .compactMap { $0 }.joined(separator: " · ")
                lines.append("  - \(meta)")
                if let citation = set(link.citation) { lines.append("  - Citation: \(citation)") }
                if let doi = set(link.doi) { lines.append("  - DOI: \(doi)") }
                if !attached.isEmpty { lines.append("  - Linked todos: \(attached.joined(separator: "; "))") }
            }
            let parts = partitionLinks(links)
            parts.open.forEach(push)
            if !parts.completed.isEmpty {
                if !parts.open.isEmpty { lines.append("") }
                lines.append("### Completed (\(parts.completed.count))")
                lines.append("")
                parts.completed.forEach(push)
            }
        }
        lines.append("")

        func pushReading(_ link: WorkspaceLink) {
            lines.append("- [\(isOpenLink(link) ? " " : "x")] **\(link.title)** — <\(link.url)>")
            if let citation = set(link.citation) { lines.append("  - Citation: \(citation)") }
        }
        if !readings.isEmpty {
            let overall = readingProgress(readings)
            lines.append("## Readings (\(overall.done)/\(overall.total) read)")
            for group in groupByWeek(readings) {
                lines.append("")
                lines.append("### Week \(group.week) (\(group.progress.done)/\(group.progress.total))")
                lines.append("")
                group.links.forEach(pushReading)
            }
            let unweeked = readings.filter { $0.week == nil }
            if !unweeked.isEmpty {
                lines.append("")
                lines.append("### Lecture readings (\(readingProgress(unweeked).done)/\(unweeked.count))")
                lines.append("")
                unweeked.forEach(pushReading)
            }
            lines.append("")
        }

        if !timeLogs.isEmpty {
            lines.append("## Study time (\(formatMinutes(totalMinutes(timeLogs))) total)")
            lines.append("")
            for log in timeLogs.stableSorted({ compare($0.day, $1.day) }) {
                lines.append("- \(log.day) — \(formatMinutes(log.minutes))\(set(log.note).map { " · \($0)" } ?? "")")
            }
            lines.append("")
        }

        lines.append("## Scoped actions (\(todos.count))")
        lines.append("")
        if todos.isEmpty {
            lines.append("_No scoped actions._")
        } else {
            for todo in todos {
                let box = set(todo.completedAt) != nil ? "[x]" : "[ ]"
                let due = set(todo.dueDate).map { d in "due \(d)\(set(todo.dueTime).map { " \($0)" } ?? "")" }
                let detail = [due, set(todo.mstodoTaskId) != nil ? "from To Do" : nil].compactMap { $0 }.joined(separator: " · ")
                lines.append("- \(box) \(todo.title)\(detail.isEmpty ? "" : " _(\(detail))_")")
            }
        }
        lines.append("")

        lines.append("## Thinking log (\(notes.count))")
        lines.append("")
        if notes.isEmpty {
            lines.append("_No log entries._")
        } else {
            for note in notes {
                lines.append("### \(noteKind(note.kind).label) — \(exportDateTime(note.createdAt))")
                lines.append("")
                lines.append(note.body)
                if let footnote = set(note.footnote) {
                    lines.append("")
                    lines.append("_\(footnote)_")
                }
                if !note.tags.isEmpty {
                    lines.append("")
                    lines.append("Tags: \(note.tags.map { "#\($0)" }.joined(separator: " "))")
                }
                lines.append("")
            }
        }
        return lines.joined(separator: "\n")
    }

    /// A filesystem-safe name for the exported file.
    public static func exportFilename(_ workspace: Workspace) -> String {
        let slug = JSRegex("^-+|-+$").replacingAll(JSRegex("[^a-z0-9]+").replacingAll(workspace.title.lowercased(), with: "-"), with: "")
        return "\(slug.isEmpty ? "workspace" : slug).md"
    }
}

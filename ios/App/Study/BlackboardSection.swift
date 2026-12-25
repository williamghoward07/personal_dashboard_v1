import SwiftUI
import StudyKit

/// What Blackboard has for this session. Showing something here never changes prep; only "Add to prep" does.
struct BlackboardSection: View {
    @Environment(AppModel.self) private var model
    let session: SessionWithPrep
    @State private var found: BlackboardMatch.SessionBlackboard?

    var body: some View {
        let store = model.store, contents = store.rows(BbContent.self)
        Group {
            if let match = found?.match {
                let groups = [("Slides", "rectangle.on.rectangle", match.slides), ("Readings", "book", match.readings), ("Recordings", "play.rectangle", match.recordings), ("Other", "doc.text", match.other)]
                Section {
                    ForEach(groups, id: \.0) { name, symbol, items in ForEach(items) { row($0, name, symbol) } }
                    if groups.allSatisfy({ $0.2.isEmpty }) { Text("Nothing on Blackboard matched this session.").foregroundStyle(Theme.secondary) }
                    if let list = match.moduleReadingList { OutsideLink("Module reading list", list.href) }
                    if !match.hidden.isEmpty { DisclosureGroup("Hidden (\(match.hidden.count))") { ForEach(match.hidden) { item in HStack { Text(item.label).foregroundStyle(Theme.secondary); Spacer(); Button("Restore") { store.setSessionOverride(session.uid, content: item.content.id, action: nil) }.buttonStyle(.borderless) } } } }
                } header: { Text("From Blackboard") } footer: { BlackboardAge() }
            }
        }
        .task(id: Inputs(overrides: store.rows(BbSessionOverride.self), dates: store.rows(BbKeyDate.self), courses: store.rows(BbCourse.self), start: session.start, synced: store.lastSynced, timetable: store.timetableFetchedAt)) { await match(contents) }
    }

    /// What a new match depends on. Content only changes with a sync.
    private struct Inputs: Equatable { let overrides: [BbSessionOverride], dates: [BbKeyDate], courses: [BbCourse], start: String, synced: Date?, timetable: Date? }

    /// A module can have hundreds of items, so the matching runs off the main thread.
    private func match(_ contents: [BbContent]) async {
        let store = model.store, timetable = store.timetable
        guard session.source != .calendar, let one = timetable.first(where: { $0.uid == session.uid }) else { return }
        let courses = store.rows(BbCourse.self), ai = store.rows(BbContentAi.self), dates = store.rows(BbKeyDate.self), overrides = store.rows(BbSessionOverride.self), start = SettingsLogic.parseWeekOneStart(store.settings?.weekOneStart)
        let result = await Task.detached { BlackboardMatch.session(one, timetable: timetable, courses: courses, contents: contents, ai: ai, keyDates: dates, overrides: overrides, weekOneStart: start) }.value
        if !Task.isCancelled { found = result }
    }

    private func row(_ item: BlackboardMatch.MatchedContent, _ group: String, _ symbol: String) -> some View {
        let store = model.store, url = item.href.flatMap(URL.init), attached = item.confidence == .attached
        let pinned = item.href.map { href in store.rows(WorkspaceLink.self).contains { $0.sessionUid == session.uid && LinkLogic.urlKey($0.url) == LinkLogic.urlKey(href) } } ?? false
        let why: String? = switch item.confidence { case .date: nil; case .ordinal: item.inferred ? "best guess" : "by lecture number"; case .week: "this week"; case .attached: "added by you" }
        let text = Label { RowText(item.label, [String(group.dropLast(group.hasSuffix("s") ? 1 : 0)), why, pinned ? "in your prep" : nil].compactMap { $0 }.joined(separator: " · ")) } icon: { Image(systemName: symbol).foregroundStyle(Theme.accent) }
        return HStack {
            if let url { Link(destination: url) { text }.accessibilityHint("Opens outside the app") } else { text }
            Spacer(minLength: 4)
            Menu {
                if let href = item.href, !pinned { Button("Add to prep", systemImage: "plus") { if store.addSessionReading(session.ref, moduleName: session.moduleName, url: href, title: item.label) != nil { model.say("Added to prep") } } }
                Button(attached ? "Remove" : "Not for this session", systemImage: "eye.slash") {
                    store.setSessionOverride(session.uid, content: item.content.id, action: attached ? nil : "hide")
                    model.say(attached ? "Removed “\(item.label)”" : "Hid “\(item.label)”") { store.setSessionOverride(session.uid, content: item.content.id, action: attached ? "attach" : nil) }
                }
            } label: { Image(systemName: "ellipsis").foregroundStyle(Theme.secondary).frame(width: 36, height: 44).contentShape(.rect) }.accessibilityLabel("Options for \(item.label)")
        }
    }
}

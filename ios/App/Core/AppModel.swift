import SwiftUI
import StudyKit
import WidgetKit

/// The whole app's state: which account, its data, where the user is.
@MainActor @Observable
final class AppModel {
    enum Mode { case starting, signedOut, live, demo }
    struct Toast: Identifiable { let id = UUID(); var text: String; var undo: (() -> Void)? }

    static let shared = AppModel()

    private(set) var mode = Mode.starting
    private(set) var store: StudyStore
    /// Why the timetable or calendar could not be refreshed. What is on screen is then the last copy.
    private(set) var siteProblem: String?
    private(set) var inbox: [InboxNote] = []
    var tab = AppTab.today
    var paths: [AppTab: [Route]] = [:]
    var sheet: AppSheet?
    /// The inbox note being sorted in Capture. It leaves the inbox only once it has been saved somewhere.
    var sorting: InboxNote?
    var toast: Toast?

    @ObservationIgnored let auth: AuthClient
    @ObservationIgnored private let live: StudyStore
    @ObservationIgnored private var lastRefresh = Date.distantPast

    init() {
        let folder = URL.applicationSupportDirectory.appending(path: "study")
        auth = AuthClient(config: StudyConfig(callbackScheme: "studycopilot-auth", keychainService: "com.williamghoward07.studycopilot.session", storageDirectory: folder))
        live = StudyStore(remote: LiveRemote(auth: auth), storageDirectory: folder)
        store = live
    }

    // MARK: Accounts

    func start() async {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-demo") { await startDemo() } else { await restore() }
        if let i = arguments.firstIndex(of: "-open"), arguments.count > i + 1 { open(path: arguments[i + 1]) }
        if mode == .live { await refresh(force: true) }
    }

    /// Picks up the saved session. An App Intent can need this before any window opens.
    func restore() async {
        guard mode == .starting else { return }
        let session = try? await auth.current()
        if let session { live.adopt(owner: session.userID) }
        if mode == .starting { mode = session == nil ? .signedOut : .live }
    }

    func signIn(_ authenticate: @escaping @Sendable (URL, String) async throws -> URL) async throws {
        try await auth.signIn(authenticate: authenticate)
        if let session = try await auth.current() { live.adopt(owner: session.userID) }
        store = live; mode = .live; goHome()
        await refresh(force: true)
    }

    /// Sync hit an ended session: sign in again without losing anything.
    var needsSignIn: Bool { mode == .live && store.sync == .signInNeeded }

    func startDemo() async {
        store = StudyStore(remote: DemoRemote(), storageDirectory: nil)
        mode = .demo; goHome()
        inbox = [InboxNote(text: "Ask about the field trip bus", createdAt: Date().addingTimeInterval(-3000)), InboxNote(text: "Podcast on coastal towns", url: "https://example.com/podcast", createdAt: Date().addingTimeInterval(-90_000))]
        await refresh(force: true)
    }

    func signOut() async {
        if mode == .live { await auth.signOut(); live.erase(); TodaySnapshot.erase(); WidgetCenter.shared.reloadAllTimelines() }
        UserDefaults.standard.removeObject(forKey: "captureText"); store = live; mode = .signedOut; siteProblem = nil; inbox = []; goHome()
    }
    private func goHome() { tab = .today; paths = [:]; sheet = nil; toast = nil }

    // MARK: Refreshing

    /// On opening the app, and on pull to refresh (`force`).
    func refresh(force: Bool = false) async {
        guard mode == .live || mode == .demo else { return }
        fileInbox()
        guard force || Date().timeIntervalSince(lastRefresh) > 60 else { return }
        lastRefresh = Date()
        let store = store
        await store.refresh()
        async let site: Void = refreshSite()
        if store.rows(Integration.self).contains(where: { $0.provider == "microsoft_onenote" }) { _ = await store.pullTodos() }
        await site
        if store === self.store { writeSnapshot() }
    }

    /// The timetable and this fortnight's calendar come through the website.
    private func refreshSite() async {
        do {
            try await store.refreshTimetable()
            try await store.refreshCalendar(Self.agendaRange())
            siteProblem = nil
        } catch is CancellationError {} catch { siteProblem = error.localizedDescription }
    }
    /// Two weeks from this Monday.
    static func agendaRange(_ now: Date = Date()) -> LondonDay.Range { let m = LondonDay.monday(of: LondonDay.key(now)); return .init(startKey: m, endKey: LondonDay.shift(m, 14)) }

    // MARK: Inbox

    /// False, with a message, when it couldn't be saved.
    @discardableResult
    func keepInInbox(_ text: String, url: String? = nil) -> Bool {
        let note = InboxNote(text: text, url: url)
        if mode != .demo {
            do { try note.save() } catch { say("Couldn't save that: \(error.localizedDescription)"); return false }
        }
        inbox.insert(note, at: 0)
        return true
    }
    func removeFromInbox(_ note: InboxNote) { inbox.removeAll { $0.id == note.id }; if mode != .demo { note.remove() } }
    func restoreToInbox(_ note: InboxNote) { if mode != .demo { try? note.save() }; inbox.append(note); inbox.sort { $0.createdAt > $1.createdAt } }

    /// Files what the share sheet left. The note's id becomes the row's id, so doing this twice can't make two.
    private func fileInbox() {
        guard mode == .live else { return }
        for note in InboxNote.all() {
            switch note.destination {
            case .inbox: continue
            case .todo: store.addTodo(note.text, id: note.id, notes: note.url)
            case .workspace(let id):
                guard let url = note.url, store.row(Workspace.self, id) != nil, store.addLink(url, to: id, id: note.id, title: note.text) != nil else {
                    var kept = note; kept.destination = .inbox; try? kept.save(); continue   // its workspace has gone
                }
            }
            note.remove()
        }
        inbox = InboxNote.all()
    }

    // MARK: Moving around

    func open(_ route: Route) { sheet = nil; tab = route.tab; paths[route.tab] = [route] }
    /// "capture", "search", a tab name, or a route such as "workspace/123".
    func open(path: String) {
        if path.hasPrefix("capture") { sheet = .capture(""); return }
        if path.hasPrefix("search") { sheet = .search(String(path.dropFirst(7))); return }
        if let tab = AppTab(rawValue: path) { self.tab = tab; paths[tab] = [] } else if let route = Route(path: path) { open(route) }
    }
    func open(_ url: URL) { if url.scheme == "studycopilot" { open(path: (url.host() ?? "") + url.path()) } }

    /// A short confirmation at the foot of the screen, with an undo where a slip is easy.
    func say(_ text: String, undo: (() -> Void)? = nil) {
        toast = Toast(text: text, undo: undo)
        UIAccessibility.post(notification: .announcement, argument: text)
    }
    func finish(_ todo: Todo) {
        let done = todo.completedAt == nil, store = store
        store.setTodoDone(todo.id, done)
        if done { say("Finished “\(todo.title)”") { store.setTodoDone(todo.id, false) } }
    }
}

import SwiftUI
import StudyKit

/// The screen for a route.
struct RouteView: View {
    let route: Route
    var body: some View {
        switch route {
        case .todo(let id): TodoDetail(id: id)
        case .habit(let id): HabitDetail(id: id)
        case .inbox: InboxView().navigationTitle("Inbox")
        case .sync: SyncView()
        case .session(let uid): SessionDetail(uid: uid)
        case .event(let id): SessionDetail(uid: SessionLogic.calendarEventUid(id))
        case .work(let key): WorkDetail(id: key)
        case .sessions: SessionsView()
        case .tests: TestsView()
        case .announcements: AnnouncementsView()
        case .announcement(let id): AnnouncementDetail(id: id)
        case .coursework: CourseworkView()
        case .courseworkTask(let id): CourseworkDetail(id: id)
        case .module(let id): ModuleDetail(id: id)
        case .workspaces: WorkspacesView()
        case .folder(let id): WorkspacesView(folderId: id)
        case .workspace(let id): WorkspaceDetail(id: id)
        case .people: PeopleView()
        case .person(let id): PersonDetail(id: id)
        case .conversation(let id): ConversationDetail(id: id)
        case .places: PlacesView()
        case .follows: FollowsView()
        case .money: MoneyView()
        case .bible: BibleView()
        case .bibleSession(let id): BibleSessionView(id: id)
        case .bibleHistory: BibleHistory()
        case .passages: PassagesView()
        case .passage(let id): PassageView(id: id)
        case .research: ResearchView()
        case .apps: AppsView()
        case .aiUsage: AiUsageView()
        case .settings: SettingsView()
        }
    }
}

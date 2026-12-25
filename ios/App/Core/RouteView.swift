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
        default: Text("Coming soon")
        }
    }
}
struct CalendarView: View { var body: some View { Text("Calendar") } }
struct MoreView: View { var body: some View { List { NavigationLink("Sync", value: Route.sync) }.studyList() } }
struct PersonDraftSheet: View { let draft: PersonDraft; let onSaved: (String) -> Void; var body: some View { Text("Person") } }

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
        default: Text("Coming soon")
        }
    }
}
struct CalendarView: View { var body: some View { Text("Calendar") } }
struct StudyView: View { var body: some View { Text("Study") } }
struct MoreView: View { var body: some View { List { NavigationLink("Sync", value: Route.sync) }.studyList() } }
struct PersonDraftSheet: View { let draft: PersonDraft; let onSaved: (String) -> Void; var body: some View { Text("Person") } }

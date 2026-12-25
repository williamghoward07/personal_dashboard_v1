import Foundation

enum AppTab: String, CaseIterable, Hashable { case today, calendar, study, lists, more }

/// Every screen that can be pushed, so search, widgets and links can all open anything.
enum Route: Hashable {
    case session(String), work(String), event(String), sessions, tests, announcements, announcement(String), coursework, courseworkTask(String), module(String)
    case workspaces, workspace(String), folder(String)
    case todo(String), inbox, habit(String)
    case people, person(String), follows, places, conversation(String)
    case money, bible, bibleSession(String), bibleHistory, passages, passage(String)
    case research, apps, aiUsage, settings, sync

    /// "workspace/123", as used by `studycopilot://` links and the launch argument for screenshots.
    init?(path: String) {
        let parts = path.split(separator: "/", maxSplits: 1).map(String.init), id = parts.count > 1 ? parts[1].removingPercentEncoding ?? parts[1] : ""
        switch parts.first {
        case "session": self = .session(id)
        case "work": self = .work(id)
        case "event": self = .event(id)
        case "sessions": self = .sessions
        case "tests": self = .tests
        case "announcements": self = .announcements
        case "announcement": self = .announcement(id)
        case "coursework": self = id.isEmpty ? .coursework : .courseworkTask(id)
        case "module": self = .module(id)
        case "workspaces": self = .workspaces
        case "workspace": self = .workspace(id)
        case "folder": self = .folder(id)
        case "todo": self = .todo(id)
        case "inbox": self = .inbox
        case "habit": self = .habit(id)
        case "people": self = .people
        case "person": self = .person(id)
        case "conversation": self = .conversation(id)
        case "follows": self = .follows
        case "places": self = .places
        case "money": self = .money
        case "bible": self = id.isEmpty ? .bible : .bibleSession(id)
        case "bible-history": self = .bibleHistory
        case "passages": self = .passages
        case "passage": self = .passage(id)
        case "research": self = .research
        case "apps": self = .apps
        case "ai-usage": self = .aiUsage
        case "settings": self = .settings
        case "sync": self = .sync
        default: return nil
        }
    }

    /// The tab a link opens in.
    var tab: AppTab {
        switch self {
        case .session, .work, .event, .sessions, .tests, .announcements, .announcement, .coursework, .courseworkTask, .module, .workspaces, .workspace, .folder: .study
        case .todo, .inbox, .habit: .lists
        default: .more
        }
    }
}

enum AppSheet: Identifiable, Hashable {
    case capture(String), search(String)
    var id: Self { self }
}

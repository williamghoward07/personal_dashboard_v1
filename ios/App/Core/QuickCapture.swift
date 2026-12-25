import AppIntents
import StudyKit

/// "Add a todo to Study Copilot", from Siri, Shortcuts or the Action button, without opening the app.
struct AddTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Todo"
    static let description = IntentDescription("Saves a todo in Study Copilot. It works offline and is sent when there is a connection.")
    @Parameter(title: "Todo", requestValueDialog: "What do you need to do?") var text: String

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = AppModel.shared
        if model.mode == .starting { await model.restore() }
        guard model.mode != .signedOut else { return .result(dialog: "Open Study Copilot and sign in first.") }
        guard let todo = model.store.addTodo(text) else { return .result(dialog: "There was nothing to add.") }
        await model.store.flush()
        return .result(dialog: "Added “\(todo.title)”.")
    }
}

struct CaptureIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Capture"
    static let description = IntentDescription("Opens Study Copilot ready to type.")
    static let openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult { AppModel.shared.sheet = .capture(""); return .result() }
}

struct StudyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddTodoIntent(), phrases: ["Add a todo to \(.applicationName)", "Remember something in \(.applicationName)"], shortTitle: "Add Todo", systemImageName: "checkmark.circle")
        AppShortcut(intent: CaptureIntent(), phrases: ["Capture in \(.applicationName)"], shortTitle: "Capture", systemImageName: "square.and.pencil")
    }
}

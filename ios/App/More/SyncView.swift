import SwiftUI
import StudyKit

/// What is waiting, what was refused, and what to do about it.
struct SyncView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let store = model.store
        List {
            Section {
                LabeledContent("Last synced") { if let date = store.lastSynced { Text(date, format: .relative(presentation: .named)) } else { Text("Not yet") } }
                WorkButton("Sync now") { await model.refresh(force: true) }
            }
            if !store.refused.isEmpty {
                Section {
                    ForEach(store.refused) { write in
                        VStack(alignment: .leading, spacing: 8) {
                            RowText(write.summary, write.error)
                            HStack { Button("Try again") { store.retry(write) }.buttonStyle(.bordered); Button("Let it go") { store.discard(write) }.buttonStyle(.bordered) }
                        }
                    }
                } header: { Text("Refused") } footer: { Text("These changes were undone here because the server didn't accept them.") }
            }
            if !store.pending.isEmpty { Section("Waiting to be sent") { ForEach(store.pending) { Text($0.summary) } } }
            if let warning = store.mirrorWarning {
                Section("Microsoft To Do") {
                    Text(warning)
                    Text("Your change is saved in Study Copilot. Nothing is brought in from To Do until it accepts changes again, because that would undo yours.").font(.subheadline).foregroundStyle(Theme.secondary)
                    Button("Try again") { store.retryTodoMirror() }
                    Button("Use what To Do has") { store.letTodoWin(); Task { await model.refresh(force: true) } }
                }
            }
            if let problem = model.siteProblem { Section("Timetable and calendar") { Text(problem); Text("What you see is the last copy.").font(.subheadline).foregroundStyle(Theme.secondary) } }
            if let problem = store.storageProblem { Label(problem, systemImage: "externaldrive.badge.exclamationmark").foregroundStyle(Theme.danger) }
            switch store.sync {
            case .offline: Label("Offline. Showing what's on this phone.", systemImage: "wifi.slash").foregroundStyle(Theme.warning)
            case .signInNeeded: Label("Your sign-in has ended.", systemImage: "person.crop.circle.badge.exclamationmark").foregroundStyle(Theme.warning); SignInButton()
            case .failed(let message): Label("Couldn't sync: \(message)", systemImage: "exclamationmark.triangle").foregroundStyle(Theme.danger)
            case .syncing, .idle: EmptyView()
            }
            if store.sync == .idle, store.lastSynced != nil, store.refused.isEmpty, store.pending.isEmpty, store.mirrorWarning == nil, model.siteProblem == nil { Label("Everything is up to date.", systemImage: "checkmark.circle").foregroundStyle(Theme.secondary) }
        }
        .studyList().navigationTitle("Sync").syncsOnPull(model)
    }
}

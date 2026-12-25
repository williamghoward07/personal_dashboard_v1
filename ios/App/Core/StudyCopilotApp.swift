import SwiftUI

@main
struct StudyCopilotApp: App {
    @State private var model = AppModel.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Theme.accent)
                .task { await model.start() }
                .onOpenURL { model.open($0) }
                .onChange(of: phase) { _, now in
                    guard now == .active else { return }
                    Task { await model.auth.resumeSignIn(); await model.refresh() }
                }
        }
    }
}

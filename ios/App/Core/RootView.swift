import SwiftUI
import StudyKit

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.mode {
        case .starting: Theme.background.ignoresSafeArea()
        case .signedOut: WelcomeView()
        case .live, .demo: MainView()
        }
    }
}

private struct MainView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.tab) {
            Tab("Today", systemImage: "sun.max", value: AppTab.today) { TabStack(.today) { TodayView() } }
            Tab("Calendar", systemImage: "calendar", value: AppTab.calendar) { TabStack(.calendar) { CalendarView() } }
            Tab("Study", systemImage: "graduationcap", value: AppTab.study) { TabStack(.study) { StudyView() } }
            Tab("Lists", systemImage: "checklist", value: AppTab.lists) { TabStack(.lists) { ListsView() } }
            Tab("More", systemImage: "square.grid.2x2", value: AppTab.more) { TabStack(.more) { MoreView() } }
        }
        .sheet(item: $model.sheet) { sheet in
            switch sheet {
            case .capture(let text): CaptureView(prefill: text)
            case .search(let text): SearchView(query: text)
            }
        }
    }
}

/// One tab: its own navigation, with Search and Capture always in the same place.
private struct TabStack<Content: View>: View {
    @Environment(AppModel.self) private var model
    let tab: AppTab, content: Content
    init(_ tab: AppTab, @ViewBuilder content: () -> Content) { self.tab = tab; self.content = content() }

    var body: some View {
        NavigationStack(path: Binding { model.paths[tab] ?? [] } set: { model.paths[tab] = $0 }) {
            content
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Search", systemImage: "magnifyingglass") { model.sheet = .search("") }
                    }
                }
                .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
        .safeAreaInset(edge: .bottom, alignment: .trailing, spacing: 0) { bottomBar }
    }

    private var bottomBar: some View {
        VStack(alignment: .trailing, spacing: 8) {
            Button { model.sheet = .capture("") } label: {
                Image(systemName: "square.and.pencil").font(.title2.weight(.semibold)).foregroundStyle(.white)
                    .frame(width: 56, height: 56).background(Theme.fill, in: .circle).overlay(Circle().stroke(Theme.background, lineWidth: 2)).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .accessibilityLabel("Capture").accessibilityHint("Adds a todo or a note")
            .padding(.trailing, 16)
            if let toast = model.toast { ToastView(toast: toast) }
        }
        .padding(.bottom, 8)
        .animation(.snappy, value: model.toast?.id)
    }
}

private struct ToastView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let toast: AppModel.Toast

    var body: some View {
        HStack {
            Text(toast.text).font(.subheadline).lineLimit(3)
            Spacer(minLength: 12)
            if let undo = toast.undo {
                Button("Undo") { undo(); model.toast = nil }.font(.subheadline.bold()).frame(minHeight: 44)
            }
        }
        .foregroundStyle(.white).tint(.white)
        .padding(.horizontal, 16).frame(minHeight: 48)
        .background(Theme.fill, in: .rect(cornerRadius: 12))
        .padding(.horizontal, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .task(id: toast.id) {
            try? await Task.sleep(for: .seconds(voiceOver ? 15 : toast.undo == nil ? 3 : 6))
            if !Task.isCancelled, model.toast?.id == toast.id { model.toast = nil }
        }
    }
}

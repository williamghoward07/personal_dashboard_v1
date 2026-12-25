import SwiftUI
import StudyKit

// Shared parts. Screens are `List`s with `.studyList()`; build from these before making anything new.

extension View {
    /// The look of every list screen.
    func studyList() -> some View {
        listStyle(.insetGrouped).scrollContentBackground(.hidden).background(Theme.background)
            .listSectionSpacing(.compact).contentMargins(.bottom, 24, for: .scrollContent)
    }
    /// Pull to refresh the whole app.
    func syncsOnPull(_ model: AppModel) -> some View { refreshable { await model.refresh(force: true) } }
}

/// A status in words with a symbol, so it never depends on colour.
struct Tag: View {
    let text: String, symbol: String?, color: Color
    init(_ text: String, _ symbol: String? = nil, _ color: Color = Theme.secondary) { self.text = text; self.symbol = symbol; self.color = color }
    var body: some View {
        HStack(spacing: 4) { if let symbol { Image(systemName: symbol).imageScale(.small) }; Text(text) }
            .font(.caption.weight(.medium)).foregroundStyle(color)
            .padding(.horizontal, 8).padding(.vertical, 3).background(color.opacity(0.12), in: .capsule)
            .accessibilityElement(children: .ignore).accessibilityLabel(text)
    }
}

/// The round tick at the start of a row.
struct Tick: View {
    let done: Bool, label: String, color: Color, action: () -> Void
    init(_ label: String, done: Bool, color: Color = Theme.accent, action: @escaping () -> Void) { self.label = label; self.done = done; self.color = color; self.action = action }
    var body: some View {
        Button(action: action) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(done ? color : Theme.secondary)
                .frame(width: 44, height: 44).contentShape(.rect).dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        .buttonStyle(.borderless)
        .sensoryFeedback(.success, trigger: done) { $1 }
        .accessibilityLabel(label).accessibilityValue(done ? "Done" : "Not done").accessibilityAddTraits(.isToggle)
        .padding(.leading, -12)
    }
}

/// Title, optional second line, optional tags.
struct RowText: View {
    let title: String, detail: String?, struck: Bool
    init(_ title: String, _ detail: String? = nil, struck: Bool = false) { self.title = title; self.detail = detail; self.struck = struck }
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).strikethrough(struck).foregroundStyle(struck ? Theme.secondary : Theme.text)
            if let detail, !detail.isEmpty { Text(detail).font(.subheadline).foregroundStyle(Theme.secondary) }
        }
        .multilineTextAlignment(.leading)
    }
}

/// An empty state inside a list, saying what to do next.
struct EmptyNote: View {
    let title: String, symbol: String, text: String
    init(_ title: String, _ symbol: String, _ text: String) { self.title = title; self.symbol = symbol; self.text = text }
    var body: some View {
        ContentUnavailableView(title, systemImage: symbol, description: Text(text)).listRowBackground(Color.clear).listRowSeparator(.hidden)
    }
}

/// How old something fetched is.
struct Age: View {
    let date: Date?, what: String
    init(_ what: String, _ date: Date?) { self.what = what; self.date = date }
    var body: some View {
        Group {
            if let date { Text("\(what) updated \(date, format: .relative(presentation: .named))") } else { Text("\(what) not loaded yet") }
        }
        .font(.footnote).foregroundStyle(Theme.secondary)
    }
}

/// A button for work that needs a connection: shows progress, and says plainly why it failed.
struct WorkButton<Label: View>: View {
    let role: ButtonRole?, action: () async throws -> Void, label: Label
    @State private var busy = false
    @State private var problem: String?
    init(role: ButtonRole? = nil, action: @escaping () async throws -> Void, @ViewBuilder label: () -> Label) { self.role = role; self.action = action; self.label = label() }

    var body: some View {
        Button(role: role) {
            busy = true
            Task {
                defer { busy = false }
                do { try await action() } catch is CancellationError {} catch { problem = error.localizedDescription }
            }
        } label: { HStack(spacing: 8) { if busy { ProgressView() }; label } }
        .disabled(busy)
        .alert("That didn't work", isPresented: Binding { problem != nil } set: { if !$0 { problem = nil } }) { Button("OK") {} } message: { Text(problem ?? "") }
    }
}
extension WorkButton where Label == Text {
    init(_ title: String, role: ButtonRole? = nil, action: @escaping () async throws -> Void) { self.init(role: role, action: action) { Text(title) } }
}

/// One line above a screen's content, only when something about syncing matters.
struct SyncNote: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let store = model.store
        if model.needsSignIn {
            VStack(alignment: .leading, spacing: 8) {
                Text("Your sign-in has ended. Everything here is still saved on this phone.").font(.subheadline)
                SignInButton()
            }
        } else if let state = state(store) {
            NavigationLink(value: Route.sync) { Label(state.text, systemImage: state.symbol).font(.subheadline).foregroundStyle(state.color) }
        }
    }
    private func state(_ store: StudyStore) -> (text: String, symbol: String, color: Color)? {
        if let problem = store.storageProblem { return (problem, "externaldrive.badge.exclamationmark", Theme.danger) }
        if !store.refused.isEmpty { return ("\(store.refused.count) \(store.refused.count == 1 ? "change was" : "changes were") refused", "exclamationmark.triangle", Theme.danger) }
        if store.sync == .offline { return (store.pending.isEmpty ? "Offline. Showing what's on this phone." : "Offline. \(store.pending.count) to send.", "wifi.slash", Theme.warning) }
        if case .failed(let message) = store.sync { return ("Couldn't sync: \(message)", "exclamationmark.triangle", Theme.danger) }
        if store.mirrorWarning != nil { return ("Microsoft To Do is out of step", "arrow.triangle.2.circlepath", Theme.warning) }
        if let problem = model.siteProblem { return ("Timetable and calendar not updated: \(problem)", "exclamationmark.triangle", Theme.warning) }
        return nil
    }
}

/// A link that opens outside the app.
struct OutsideLink: View {
    let title: String, url: String
    init(_ title: String, _ url: String) { self.title = title; self.url = url }
    var body: some View {
        if let url = URL(string: url) { Link(destination: url) { Label(title, systemImage: "arrow.up.right") }.accessibilityHint("Opens outside the app") }
    }
}

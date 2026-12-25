import SwiftUI
import StudyKit

struct MoreView: View {
    var body: some View {
        List {
            Section {
                row("People", "person.2", .people); row("Money", "sterlingsign.circle", .money); row("Bible", "book", .bible)
                row("Research", "text.magnifyingglass", .research); row("Apps", "square.grid.2x2", .apps)
            }
            Section { row("AI usage", "gauge.with.dots.needle.33percent", .aiUsage); row("Sync", "arrow.triangle.2.circlepath", .sync); row("Settings", "gearshape", .settings) }
        }
        .studyList().navigationTitle("More")
    }
    private func row(_ title: String, _ symbol: String, _ route: Route) -> some View { NavigationLink(value: route) { Label(title, systemImage: symbol) } }
}

struct AiUsageView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let rows = Array(model.store.rows(AiUsageRow.self).sorted { $0.createdAt > $1.createdAt }.prefix(AiUsageLogic.rowLimit)), sum = AiUsageLogic.summary(rows, now: Date()), today = LondonDay.key()
        let blackboard = rows.count { $0.day == today && AiUsageLogic.isBlackboardFeature($0.feature) }
        List {
            Section("Today") {
                meter("Search and capture", sum.todayCount, AiUsageLogic.dailyCallCap); meter("Blackboard", blackboard, AiUsageLogic.bbDailyCallCap)
            }
            Section("Last \(rows.count) calls") {
                LabeledContent("Cost", value: dollars(sum.totalCostUsd))
                ForEach(sum.byFeature) { f in LabeledContent(AiUsageLogic.featureLabel(f.feature)) { Text("\(f.count) · \(dollars(f.costUsd))") } }
                if rows.isEmpty { Text("No AI calls yet.").foregroundStyle(Theme.secondary) }
            }
        }
        .studyList().syncsOnPull(model).navigationTitle("AI usage").navigationBarTitleDisplayMode(.inline)
    }
    private func meter(_ title: String, _ n: Int, _ cap: Int) -> some View { ProgressView(value: min(Double(n) / Double(cap), 1)) { LabeledContent(title, value: "\(n) of \(cap) calls") }.tint(n >= cap ? Theme.danger : Theme.accent) }
    private func dollars(_ v: Double) -> String { v.formatted(.currency(code: "USD").precision(.fractionLength(v < 0.1 ? 4 : 2))) }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var leaving = false
    private static let services = [("google", "Google Calendar and Contacts"), ("microsoft_onenote", "Microsoft To Do and OneNote"), ("starling", "Starling")]

    var body: some View {
        let store = model.store, links = store.rows(Integration.self)
        List {
            if model.mode == .demo {
                Section { Text("You're looking at made-up data. Nothing here is saved."); Button("Leave the demo") { Task { await model.signOut() } } }
            }
            Section {
                ForEach(Self.services, id: \.0) { id, name in
                    let link = links.first { $0.provider == id }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(name)
                        if let problem = link?.lastError { Tag("Needs attention", "exclamationmark.triangle", Theme.danger); Text(problem).font(.subheadline).foregroundStyle(Theme.secondary) }
                        else { Tag(link == nil ? "Not connected" : "Connected", link == nil ? "xmark" : "checkmark", link == nil ? Theme.secondary : Theme.named("mint")) }
                        if let at = Instant.parse(link?.lastSyncedAt) { Age("Data", at) }
                    }
                }
                OutsideLink("Manage on the website", model.auth.config.siteURL.absoluteString)
            } header: { Text("Connections") } footer: { Text("You connect and disconnect these on the website. This app uses the same connections.") }
            Section { NavigationLink("Sync", value: Route.sync); if let url = URL(string: UIApplication.openSettingsURLString) { Link("iPhone settings for this app", destination: url) } } footer: { Text("Light, dark and text size follow your iPhone.") }
            if model.mode == .live { Section { Button("Sign out", role: .destructive) { leaving = true } } }
            Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))").font(.footnote).foregroundStyle(Theme.secondary).listRowBackground(Color.clear)
        }
        .studyList().navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Sign out?", isPresented: $leaving, titleVisibility: .visible) { Button("Sign out", role: .destructive) { Task { await model.signOut() } } } message: {
            let waiting = store.pending.count
            Text(waiting == 0 ? "The copy on this phone is removed. Everything stays on the website. Inbox notes stay on this phone." : "\(waiting) \(waiting == 1 ? "change hasn't" : "changes haven't") been sent yet and will be lost. Connect and sync first to keep \(waiting == 1 ? "it" : "them").")
        }
    }
}

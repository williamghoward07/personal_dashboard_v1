import SwiftUI
import StudyKit

struct MoneyView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("moneyPeriod") private var period = MoneyLogic.ChangePeriod.week
    @State private var query = ""
    @State private var limit = 25
    @State private var problem: String?
    @State private var loading = true

    var body: some View {
        let store = model.store, ts = store.rows(MoneyTransaction.self), accounts = MoneyLogic.sortAccounts(store.rows(Account.self)), kept = store.reply("starling"), live = live
        let head = MoneyLogic.headline(accounts, ts, live: live, period: period, now: Date())
        List {
            if query.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(head.accountCount == 1 ? "Balance" : "Across \(head.accountCount) accounts").font(.subheadline).foregroundStyle(Theme.secondary)
                        if head.anyUnavailable { Text("Not available").font(.title.bold()) } else if head.anyLoading { ProgressView() } else { Text(MoneyLogic.formatPounds(head.total.minorUnits)).font(.largeTitle.bold().monospacedDigit()) }
                        if head.mixedCurrencies { Text("These accounts use different currencies, so the total is only a guide.").font(.footnote).foregroundStyle(Theme.warning) }
                        Age("Balance", kept?.fetchedAt)
                        if let problem { Text("Couldn't refresh: \(problem)").font(.footnote).foregroundStyle(Theme.warning) }
                    }
                    Picker("Change over", selection: $period) { ForEach(MoneyLogic.ChangePeriod.allCases, id: \.self) { Text($0.label) } }.pickerStyle(.segmented)
                    LabeledContent("Money in and out", value: (head.changeMinorUnits > 0 ? "+" : "") + MoneyLogic.formatPounds(head.changeMinorUnits))
                }
                ForEach(accounts.filter { !$0.isHidden }) { a in accountSection(a, ts, live) }
                let away = accounts.filter(\.isHidden)
                if !away.isEmpty { DisclosureGroup("Hidden accounts (\(away.count))") { ForEach(away) { a in Button("Show \(a.name)") { hide(a, false) } } } }
                let slices = MoneyLogic.spendingBreakdown(ts, now: Date())
                if !slices.isEmpty {
                    Section("Spent this month") { ForEach(slices) { s in ProgressView(value: Double(s.percent), total: 100) { LabeledContent(s.label, value: "\(MoneyLogic.formatPounds(s.minorUnits)) · \(s.percent)%") }.tint(Theme.accent) } }
                }
            }
            let shown = MoneyLogic.forDisplay(ts).filter { t in query.isEmpty || [t.merchantName, t.details, t.category, t.accountLabel].contains { $0?.localizedCaseInsensitiveContains(query) == true } }.sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
            Section("Transactions") {
                if shown.isEmpty { Text(query.isEmpty ? "No transactions yet." : "Nothing matches that.").foregroundStyle(Theme.secondary) }
                ForEach(shown.prefix(limit)) { t in row(t) }
                if shown.count > limit { Button("Show more (\(shown.count - limit))") { limit += 50 } }
            }
        }
        .studyList().searchable(text: $query, prompt: "Shop, note or category").navigationTitle("Money").navigationBarTitleDisplayMode(.inline)
        .refreshable { await load(sync: true) }.task { await load(sync: false) }
    }

    private func accountSection(_ a: Account, _ ts: [MoneyTransaction], _ live: MoneyLogic.Live) -> some View {
        let hidden = Set(model.store.rows(HiddenSpace.self).filter { $0.accountId == a.id }.map(\.spaceExternalId))
        let spaces: [StarlingSpaceBalance] = if case .spaces(let s) = MoneyLogic.resolveAccountSpaces(a, live: live) { s } else { [] }
        return Section {
            LabeledContent(a.name) {
                switch MoneyLogic.resolveAccountBalance(a, ts, live: live) { case .loading: ProgressView(); case .unavailable: Text("Not available"); case .amount(let b): Text(MoneyLogic.formatPounds(b.minorUnits)) }
            }
            .contextMenu { Button("Hide this account", systemImage: "eye.slash") { hide(a, true); model.say("Hid \(a.name)") { hide(a, false) } } }
            ForEach(spaces.filter { !hidden.contains($0.externalId) }) { s in
                LabeledContent { Text(MoneyLogic.formatPounds(s.minorUnits)) } label: { Label(s.name, systemImage: "tray") }
                    .swipeActions { Button("Hide") { model.store.setSpaceHidden(account: a.id, space: s.externalId, true) } }.contextMenu { Button("Hide this Space", systemImage: "eye.slash") { model.store.setSpaceHidden(account: a.id, space: s.externalId, true) } }
            }
            let away = spaces.filter { hidden.contains($0.externalId) }
            if !away.isEmpty { DisclosureGroup("Hidden Spaces (\(away.count))") { ForEach(away) { s in Button("Show \(s.name)") { model.store.setSpaceHidden(account: a.id, space: s.externalId, false) } } } }
        } footer: { if !spaces.isEmpty { Text("Spaces are part of the balance above.") } }
    }
    private func hide(_ a: Account, _ on: Bool) { model.store.update(Account.self, a.id, [.isHidden: .bool(on)], summary: "\(on ? "Hide" : "Show") \(a.name)") }
    private func row(_ t: MoneyTransaction) -> some View {
        let amount = MoneyLogic.minorUnits(t), odd = !MoneyLogic.isSuccessful(t), pending = MoneyLogic.isPendingStarlingStatus(t.starlingStatus)
        return HStack(alignment: .top) {
            RowText(t.merchantName ?? t.details ?? t.category, [CaptureLogic.shortDayLabel(t.date), t.category, pending ? "Pending" : odd ? "Didn't go through" : nil].compactMap { $0 }.joined(separator: " · "))
            Spacer()
            Text((t.type == "income" ? "+" : "") + MoneyLogic.formatPounds(amount)).monospacedDigit().foregroundStyle(t.type == "income" ? Theme.accent : Theme.text)
        }
        .accessibilityElement(children: .combine)
    }
    /// The last balances fetched count as an answer; their age is on screen.
    private var live: MoneyLogic.Live {
        if let kept = model.store.reply("starling"), let all = try? kept.value.decode(StarlingBalanceResponse.self) { return .ready(all.accounts) }
        return loading ? .loading : .unavailable
    }
    private func load(sync: Bool) async {
        defer { loading = false }
        do { try await model.store.refreshBalances(); if sync { try await model.store.syncStarling() }; problem = nil } catch is CancellationError {} catch { problem = error.localizedDescription }
    }
}

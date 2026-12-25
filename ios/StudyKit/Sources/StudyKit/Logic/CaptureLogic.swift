import Foundation

/// Cleaning, reviewing and confirming capture drafts (lib/braindump, app/components/capture).
public enum CaptureLogic {
    static let channels: Set<String> = ["in_person", "call", "video", "message", "email", "other"]
    public static let maxDrafts = 30
    /// Below this a suggested person is treated as no match.
    public static let matchConfidenceThreshold = 0.6
    public static let actKinds: [CaptureDraft.Kind] = [.todo, .educationTask, .calendarEvent]
    public static let nothingFoundMessage = "Didn't find anything to add in that."

    public static func isActKind(_ kind: CaptureDraft.Kind) -> Bool { actKinds.contains(kind) }

    // MARK: Cleaning model output

    private static func string(_ v: JSONValue) -> String? {
        guard let t = v.string?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }

    /// A real calendar day: rejects 2026-02-30.
    public static func validDate(_ value: String?) -> String? {
        let t = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return LondonDay.isKey(t) && t!.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil ? t : nil
    }

    public static func validTime(_ value: String?) -> String? {
        guard let t = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              t.wholeMatch(of: /([01][0-9]|2[0-3]):[0-5][0-9]/) != nil else { return nil }
        return t
    }

    private static func act(_ raw: JSONValue, _ kind: CaptureDraft.Kind) -> CaptureActFields? {
        guard let title = string(raw["title"]) else { return nil }
        // Education tasks have no time column.
        return CaptureActFields(title: title, dueDate: validDate(raw["due_date"].string),
                                dueTime: kind == .educationTask ? nil : validTime(raw["due_time"].string),
                                notes: string(raw["notes"]))
    }

    private static func match(_ raw: JSONValue, _ ids: Set<String>) -> CapturePersonMatch? {
        guard let id = raw["id"].string, ids.contains(id), let c = raw["confidence"].number, c.isFinite else { return nil }
        return CapturePersonMatch(id: id, confidence: min(1, max(0, c)))
    }

    private static func person(_ raw: JSONValue) -> CaptureExtractedPerson {
        let tags = raw["tags"].array?.compactMap(string) ?? []
        return CaptureExtractedPerson(
            fullName: string(raw["full_name"]), email: string(raw["email"]), phone: string(raw["phone"]),
            company: string(raw["company"]), jobTitle: string(raw["job_title"]), howWeMet: string(raw["how_we_met"]),
            notes: string(raw["notes"]), tags: tags.isEmpty ? nil : tags)
    }

    private static func interaction(_ raw: JSONValue) -> CaptureExtractedInteraction? {
        guard let summary = string(raw["summary"]) else { return nil }
        let occurred = string(raw["occurred_at"])
        return CaptureExtractedInteraction(
            summary: summary, occurredAt: Instant.parse(occurred) == nil ? nil : occurred,
            channel: raw["channel"].string.flatMap { channels.contains($0) ? $0 : nil },
            followUp: string(raw["follow_up"]))
    }

    private static func draft(_ raw: JSONValue, _ ids: Set<String>) -> CaptureDraft? {
        guard let kind = raw["kind"].string.flatMap(CaptureDraft.Kind.init) else { return nil }
        var d = CaptureDraft(kind: kind)
        switch kind {
        case .todo, .educationTask, .calendarEvent:
            d.act = act(raw["act"], kind)
            return d.act == nil ? nil : d
        case .newPerson:
            guard raw["person"].object != nil else { return nil }
            d.person = person(raw["person"])
            return d.person?.fullName == nil ? nil : d
        case .updatePerson:
            guard raw["person"].object != nil else { return nil }
            d.person = person(raw["person"])
        case .logInteraction:
            d.interaction = interaction(raw["interaction"])
            if d.interaction == nil { return nil }
        }
        d.personMatch = match(raw["person_match"], ids)
        return d
    }

    /// Cleans untrusted model JSON: bad drafts dropped, duplicates removed, 30 at most.
    public static func normaliseDrafts(_ result: JSONValue, candidateIds: [String]) -> CaptureExtractResult {
        let ids = Set(candidateIds)
        var seen: Set<String> = [], drafts: [CaptureDraft] = []
        for raw in result["drafts"].array ?? [] {
            guard let d = draft(raw, ids) else { continue }
            let text = d.act?.title ?? d.person?.fullName ?? d.interaction?.summary ?? ""
            let date = d.act?.dueDate ?? d.interaction?.occurredAt ?? ""
            guard seen.insert("\(d.kind.rawValue)|\(text.lowercased())|\(date)").inserted else { continue }
            drafts.append(d)
            if drafts.count >= maxDrafts { break }
        }
        return CaptureExtractResult(drafts: drafts)
    }

    // MARK: The review list

    /// Whether text is worth sending: not blank, not already in flight or just extracted.
    public static func canSubmit(_ text: String, loading: Bool, lastExtractedText: String?) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !t.isEmpty && !loading && t != lastExtractedText
    }

    /// New drafts go on top, as pending.
    public static func adding(_ result: CaptureExtractResult, to list: [LocalCaptureDraft],
                              makeID: () -> String = newID) -> [LocalCaptureDraft] {
        result.drafts.map { LocalCaptureDraft(clientId: makeID(), draft: $0) } + list
    }

    public static func setting(_ status: LocalCaptureDraft.Status, of clientId: String,
                               in list: [LocalCaptureDraft]) -> [LocalCaptureDraft] {
        list.map { item in
            var item = item
            if item.clientId == clientId { item.status = status }
            return item
        }
    }

    public static func updatingAct(of clientId: String, in list: [LocalCaptureDraft],
                                   _ change: (inout CaptureActFields) -> Void) -> [LocalCaptureDraft] {
        list.map { item in
            var item = item
            if item.clientId == clientId, var act = item.draft.act {
                change(&act)
                item.draft.act = act
            }
            return item
        }
    }

    /// Drops accepted and dismissed drafts.
    public static func clearingFinished(_ list: [LocalCaptureDraft]) -> [LocalCaptureDraft] {
        list.filter { $0.status == .pending }
    }

    // MARK: Confirming

    /// Why a one-click draft can't be saved as it stands.
    public static func draftProblem(_ draft: CaptureDraft) -> String? {
        guard isActKind(draft.kind) else { return nil }
        if draft.act?.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty != false { return "Needs a title." }
        if draft.kind == .calendarEvent && (draft.act?.dueDate ?? "").isEmpty { return "A calendar event needs a date." }
        return nil
    }

    /// Saves in one click. People drafts always open their form instead.
    public static func canConfirm(_ item: LocalCaptureDraft) -> Bool {
        item.status == .pending && isActKind(item.draft.kind) && draftProblem(item.draft) == nil
    }

    public static func actDraft(_ draft: CaptureDraft) -> CaptureActDraft? {
        guard let act = draft.act, isActKind(draft.kind) else { return nil }
        return CaptureActDraft(entity: draft.kind, title: act.title.trimmingCharacters(in: .whitespacesAndNewlines),
                               dueDate: act.dueDate, dueTime: act.dueTime, notes: act.notes)
    }

    public static func kindLabel(_ kind: CaptureDraft.Kind) -> String {
        switch kind {
        case .todo: "Todo"
        case .educationTask: "Education task"
        case .calendarEvent: "Calendar event"
        case .newPerson: "New person"
        case .updatePerson: "Update person"
        case .logInteraction: "Log conversation"
        }
    }

    /// The card's headline.
    public static func summaryText(_ draft: CaptureDraft, matchedPersonName: String?) -> String {
        switch draft.kind {
        case .todo, .educationTask, .calendarEvent:
            let title = draft.act?.title ?? ""
            return title.isEmpty ? "Untitled" : title
        case .newPerson: return draft.person?.fullName ?? "New person"
        case .updatePerson:
            return matchedPersonName.map { "Update \($0)" } ?? draft.person?.fullName ?? "Update person"
        case .logInteraction: return draft.interaction?.summary ?? "Logged conversation"
        }
    }

    public static func matchedPerson(_ draft: CaptureDraft, in people: [Person]) -> Person? {
        guard let m = draft.personMatch, m.confidence >= matchConfidenceThreshold else { return nil }
        return people.first { $0.id == m.id }
    }

    /// The person form's starting values: what was extracted, over what's already saved.
    public static func merged(_ existing: Person, with extracted: CaptureExtractedPerson?) -> Person {
        guard let e = extracted else { return existing }
        var p = existing
        p.fullName = e.fullName ?? p.fullName
        p.email = e.email ?? p.email
        p.phone = e.phone ?? p.phone
        p.company = e.company ?? p.company
        p.jobTitle = e.jobTitle ?? p.jobTitle
        p.howWeMet = e.howWeMet ?? p.howWeMet
        p.notes = e.notes ?? p.notes
        p.tags = e.tags ?? p.tags
        return p
    }

    // MARK: Dates

    /// "Mon 16 Nov".
    public static func shortDayLabel(_ key: String) -> String {
        guard let p = EnglishDate.parts(key) else { return key }
        return "\(EnglishDate.shortWeekday(p.weekday)) \(p.day) \(EnglishDate.intlShort(p.month))"
    }

    /// The prompt block: today in London plus a 14-day lookup table.
    public static func buildDateContext(now: Date) -> String {
        let today = LondonDay.key(now), p = EnglishDate.parts(today)!
        let long = "\(EnglishDate.weekday(p.weekday)) \(p.day) \(EnglishDate.month(p.month)) \(p.year)"
        let rows = (0..<14).map { i in
            let key = LondonDay.shift(today, i)
            return "- \(i == 0 ? "today, " : i == 1 ? "tomorrow, " : "")\(shortDayLabel(key)) = \(key)"
        }
        return ([
            "Today: \(long) (\(today)), \(LondonDay.time(now)) Europe/London time.",
            "Date lookup — copy dates from this table, never calculate them:",
        ] + rows).joined(separator: "\n")
    }

    /// "Fri 20 Nov", with the year only when it isn't `currentYear`. Anything unparseable is unchanged.
    public static func formatDraftDate(_ value: String, currentYear: Int) -> String {
        guard value.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil, let p = EnglishDate.parts(value) else { return value }
        return p.year == currentYear ? shortDayLabel(value) : "\(shortDayLabel(value)) \(p.year)"
    }
}

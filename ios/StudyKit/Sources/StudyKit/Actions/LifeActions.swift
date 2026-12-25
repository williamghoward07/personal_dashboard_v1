import Foundation

/// People, money, Bible, research, apps and settings.
extension StudyStore {
    // MARK: People

    /// Saves a person. A Google-linked contact is sent back to Google too.
    @discardableResult
    public func savePerson(_ person: Person) -> Person {
        var p = person
        p.fullName = p.fullName.trimmed; p.updatedAt = Instant.now()
        guard let old = row(Person.self, p.id) else { return insert(p, summary: "Add \(p.fullName)") }
        update(Person.self, p.id, [
            .fullName: .string(p.fullName), .email: JSONValue(p.email.nonBlank), .phone: JSONValue(p.phone.nonBlank), .company: JSONValue(p.company.nonBlank),
            .jobTitle: JSONValue(p.jobTitle.nonBlank), .linkedinUrl: JSONValue(p.linkedinUrl.nonBlank), .photoUrl: JSONValue(p.photoUrl.nonBlank),
            .howWeMet: JSONValue(p.howWeMet.nonBlank), .birthday: JSONValue(p.birthday), .notes: JSONValue(p.notes.nonBlank), .tags: JSONValue(p.tags),
            .archived: .bool(p.archived), .updatedAt: .string(p.updatedAt),
        ], summary: "Edit \(p.fullName)")
        let card = { (x: Person) in [x.fullName, x.email, x.phone, x.company, x.jobTitle, x.linkedinUrl] }
        if old.googleResourceName != nil, card(old) != card(p) {
            enqueue(PendingWrite(summary: "Send \(p.fullName) to Google Contacts", write: .site(path: "/api/google/contacts/push", body: ["personId": .string(p.id)]), bestEffort: true))
        }
        return p
    }

    /// Saves a conversation with its people. A "bring up next time" note becomes one follow-up per person, and edits keep finished ones finished.
    @discardableResult
    public func saveInteraction(_ interaction: Interaction, people: [String], followUp: String? = nil, keepFollowUps: Bool = false) -> Interaction {
        var saved = interaction
        if row(Interaction.self, interaction.id) == nil { saved = insert(interaction, summary: "Log conversation") } else {
            update(Interaction.self, interaction.id, [.occurredAt: .string(interaction.occurredAt), .title: JSONValue(interaction.title.nonBlank), .summary: .string(interaction.summary),
                                                      .channel: .string(interaction.channel), .placeId: JSONValue(interaction.placeId)], summary: "Edit conversation")
        }
        let linked = rows(InteractionPerson.self).filter { $0.interactionId == saved.id }
        for gone in linked where !people.contains(gone.personId) { delete(InteractionPerson.self, gone.id, summary: "Remove from conversation") }
        for id in people where !linked.contains(where: { $0.personId == id }) {
            insert(InteractionPerson(interactionId: saved.id, personId: id), onConflict: "interaction_id,person_id", summary: "Add to conversation")
        }
        if keepFollowUps { return saved }
        let notes = rows(FollowUp.self).filter { $0.interactionId == saved.id }, wanted = followUp.nonBlank == nil ? [] : people
        for gone in notes where !wanted.contains(gone.personId) { delete(FollowUp.self, gone.id, summary: "Remove follow-up") }
        for id in wanted {
            if let old = notes.first(where: { $0.personId == id }) {
                if old.note != followUp.nonBlank { update(FollowUp.self, old.id, [.note: JSONValue(followUp.nonBlank)], summary: "Edit follow-up") }
            } else { insert(FollowUp(interactionId: saved.id, note: followUp.nonBlank ?? "", personId: id), summary: "Add follow-up") }
        }
        return saved
    }

    @discardableResult
    public func addFollowUp(_ note: String, person: String, dueDate: String? = nil) -> FollowUp? {
        guard !note.trimmed.isEmpty else { return nil }
        return insert(FollowUp(dueDate: dueDate, note: note.trimmed, personId: person), summary: "Add follow-up")
    }
    /// The live table still has `done`; the website's code expects `completed_at`. Whichever exists is written.
    public func setFollowUpDone(_ f: FollowUp, _ done: Bool) {
        update(FollowUp.self, f.id, has("completed_at", in: FollowUp.table) ? [.completedAt: done ? .string(Instant.now()) : .null] : [.done: .bool(done)], summary: done ? "Finish follow-up" : "Reopen follow-up")
    }

    /// Imports Instagram's own export (following.json). Only new handles are added; nothing stored is touched.
    public func importInstagram(_ json: String) async throws -> Int {
        let reply = try await remote.site(SiteRequest(.post, "/api/instagram/import", body: ["json": .string(json)], timeout: 60))
        await refresh([InstagramFollow.self])
        return reply["added"].int ?? 0
    }
    public func syncGoogleContacts() async throws { _ = try await remote.site(SiteRequest(.post, "/api/google/contacts/sync", timeout: 60)); await refresh([Person.self, Integration.self]) }

    // MARK: Money

    /// Live Starling balances, kept for offline.
    public func refreshBalances() async throws { try await fetch(SiteRequest(.get, "/api/starling/balance"), keepAs: "starling") }
    public func syncStarling() async throws {
        _ = try await remote.site(SiteRequest(.post, "/api/starling/sync", timeout: 60))
        await refresh([MoneyTransaction.self, Account.self, SpaceSnapshot.self, Integration.self])
    }
    public func setSpaceHidden(account: String, space: String, _ hidden: Bool) {
        let existing = rows(HiddenSpace.self).first { $0.accountId == account && $0.spaceExternalId == space }
        if hidden, existing == nil { insert(HiddenSpace(accountId: account, spaceExternalId: space), onConflict: "user_id,account_id,space_external_id", summary: "Hide Space") }
        if !hidden, let existing { delete(HiddenSpace.self, existing.id, summary: "Show Space") }
    }

    // MARK: Bible (references only)

    public func answerQuestion(_ q: BibleSessionQuestion, _ answer: String) { update(BibleSessionQuestion.self, q.id, [.answerText: .string(answer), .answeredAt: .string(Instant.now())], summary: "Answer question") }
    public func setBibleSessionDone(_ s: BibleStudySession, _ done: Bool = true) { update(BibleStudySession.self, s.id, [.completedAt: done ? .string(Instant.now()) : .null], summary: "Finish session") }
    /// Needs a connection: the database gives each reference one row.
    public func passage(book: String, chapter: Int, from: Int? = nil, to: Int? = nil) async throws -> BiblePassage? {
        if let known = rows(BiblePassage.self).first(where: { $0.book == book && $0.chapter == chapter && $0.verseStart == from && $0.verseEnd == to }) { return known }
        let id = try await remote.rpc("get_or_create_bible_passage", ["p_book": .string(book), "p_chapter": .init(chapter), "p_verse_start": JSONValue(from), "p_verse_end": JSONValue(to)]).string
        await refresh([BiblePassage.self])
        return row(BiblePassage.self, id)
    }
    @discardableResult
    public func addPassageNote(_ text: String, passage: String, session: String? = nil) -> BiblePassageNote? {
        guard !text.trimmed.isEmpty else { return nil }
        return insert(BiblePassageNote(noteText: text.trimmed, passageId: passage, sessionId: session), summary: "Add note")
    }
    public func importBibleStudy(_ study: JSONValue) async throws {
        do { _ = try await remote.rpc("import_bible_study", ["p_study": study]) } catch StudyError.server(let status, let message) {
            throw StudyError.server(status: status, message: status == 409 || message.contains("one_active") ? "You already have an active study. Complete or archive it before starting a new one." : message)
        }
        await refresh([BibleStudy.self, BibleStudySession.self, BibleSessionQuestion.self, BiblePassage.self])
    }
    public func setStudyStatus(_ s: BibleStudy, _ status: String) {
        update(BibleStudy.self, s.id, [.status: .string(status), .completedAt: status == "completed" ? .string(Instant.now()) : .null], summary: "\(status.capitalized): \(s.title)")
    }

    // MARK: App Library

    @discardableResult
    public func addQuickLink(_ url: String, title: String? = nil, folderId: String? = nil) -> QuickLink? {
        guard let url = LinkLogic.normalize(url) else { return nil }
        return insert(QuickLink(folderId: folderId, sortOrder: nextOrder(rows(QuickLink.self).map(\.sortOrder)), title: title.nonBlank ?? LinkLogic.domainOf(url), url: url), summary: "Save \(LinkLogic.domainOf(url))")
    }
    public func noteLinkOpened(_ link: QuickLink) { update(QuickLink.self, link.id, [.lastOpenedAt: .string(Instant.now())], summary: "Open \(link.title)") }
    /// An unarchived link goes to the end.
    public func setQuickLinkArchived(_ link: QuickLink, _ archived: Bool) {
        update(QuickLink.self, link.id, [.archivedAt: archived ? .string(Instant.now()) : .null, .sortOrder: .init(archived ? link.sortOrder : nextOrder(rows(QuickLink.self).map(\.sortOrder)))],
               summary: "\(archived ? "Archive" : "Restore") \(link.title)")
    }

    // MARK: Settings (shared with the website)

    public var settings: UserSettingsRow? { rows(UserSettingsRow.self).first }
    public func updateSettings(_ fields: [UserSettingsRow.CodingKeys: JSONValue]) {
        let named = Dictionary(uniqueKeysWithValues: (fields.merging([.updatedAt: .string(Instant.now())]) { a, _ in a }).map { ($0.key.stringValue, $0.value) })
        if let id = settings?.userId { return enqueue(PendingWrite(summary: "Save settings", write: .update(table: UserSettingsRow.table, key: "user_id", id: id, fields: named),
                                                                  effects: [.patch(table: UserSettingsRow.table, id: id, fields: named)])) }
        enqueue(PendingWrite(summary: "Save settings", write: .insert(table: UserSettingsRow.table, rows: [.object(named)], onConflict: "user_id", merge: true)))
    }
}

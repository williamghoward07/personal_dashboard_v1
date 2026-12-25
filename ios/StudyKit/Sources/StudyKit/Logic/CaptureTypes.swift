import Foundation

// Drafts from /api/brain-dump/extract and lib/people/nl-extract.ts. Nothing here is saved
// until the user confirms it. Nil values encode as explicit `null`, as the web sends them.

public struct CapturePersonMatch: Codable, Sendable, Hashable {
    public var id: String
    public var confidence: Double
    public init(id: String, confidence: Double) { self.id = id; self.confidence = confidence }
}

public struct CaptureActFields: Codable, Sendable, Hashable {
    public var title: String
    public var dueDate, dueTime, notes: String?
    public init(title: String, dueDate: String? = nil, dueTime: String? = nil, notes: String? = nil) {
        self.title = title; self.dueDate = dueDate; self.dueTime = dueTime; self.notes = notes
    }
    enum CodingKeys: String, CodingKey { case title, dueDate = "due_date", dueTime = "due_time", notes }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(title, forKey: .title)
        try c.encode(dueDate, forKey: .dueDate)
        try c.encode(dueTime, forKey: .dueTime)
        try c.encode(notes, forKey: .notes)
    }
}

public struct CaptureExtractedPerson: Codable, Sendable, Hashable {
    public var fullName, email, phone, company, jobTitle, howWeMet, notes: String?
    public var tags: [String]?
    public init(fullName: String? = nil, email: String? = nil, phone: String? = nil, company: String? = nil,
                jobTitle: String? = nil, howWeMet: String? = nil, notes: String? = nil, tags: [String]? = nil) {
        self.fullName = fullName; self.email = email; self.phone = phone; self.company = company
        self.jobTitle = jobTitle; self.howWeMet = howWeMet; self.notes = notes; self.tags = tags
    }
    enum CodingKeys: String, CodingKey {
        case fullName = "full_name", email, phone, company, jobTitle = "job_title", howWeMet = "how_we_met", notes, tags
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(fullName, forKey: .fullName)
        try c.encode(email, forKey: .email)
        try c.encode(phone, forKey: .phone)
        try c.encode(company, forKey: .company)
        try c.encode(jobTitle, forKey: .jobTitle)
        try c.encode(howWeMet, forKey: .howWeMet)
        try c.encode(notes, forKey: .notes)
        try c.encode(tags, forKey: .tags)
    }
}

public struct CaptureExtractedInteraction: Codable, Sendable, Hashable {
    public var summary: String
    public var occurredAt, channel, followUp: String?
    public init(summary: String, occurredAt: String? = nil, channel: String? = nil, followUp: String? = nil) {
        self.summary = summary; self.occurredAt = occurredAt; self.channel = channel; self.followUp = followUp
    }
    enum CodingKeys: String, CodingKey { case summary, occurredAt = "occurred_at", channel, followUp = "follow_up" }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(summary, forKey: .summary)
        try c.encode(occurredAt, forKey: .occurredAt)
        try c.encode(channel, forKey: .channel)
        try c.encode(followUp, forKey: .followUp)
    }
}

public struct CaptureDraft: Codable, Sendable, Hashable {
    public enum Kind: String, Codable, Sendable, Hashable, CaseIterable {
        case todo, educationTask = "education_task", calendarEvent = "calendar_event"
        case newPerson = "new_person", updatePerson = "update_person", logInteraction = "log_interaction"
    }
    public var kind: Kind
    /// Todo, education task and calendar event.
    public var act: CaptureActFields?
    /// Update person and log interaction.
    public var personMatch: CapturePersonMatch?
    /// New and update person.
    public var person: CaptureExtractedPerson?
    /// Log interaction.
    public var interaction: CaptureExtractedInteraction?

    public init(kind: Kind, act: CaptureActFields? = nil, personMatch: CapturePersonMatch? = nil,
                person: CaptureExtractedPerson? = nil, interaction: CaptureExtractedInteraction? = nil) {
        self.kind = kind; self.act = act; self.personMatch = personMatch; self.person = person; self.interaction = interaction
    }
    enum CodingKeys: String, CodingKey { case kind, act, personMatch = "person_match", person, interaction }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(kind, forKey: .kind)
        try c.encode(act, forKey: .act)
        try c.encode(personMatch, forKey: .personMatch)
        try c.encode(person, forKey: .person)
        try c.encode(interaction, forKey: .interaction)
    }
}

public struct CaptureExtractResult: Codable, Sendable, Hashable {
    public var drafts: [CaptureDraft]
    public init(drafts: [CaptureDraft] = []) { self.drafts = drafts }
}

/// A draft in the review list.
public struct LocalCaptureDraft: Sendable, Hashable, Identifiable {
    public enum Status: String, Sendable, Hashable { case pending, accepted, rejected }
    public var clientId: String
    public var status: Status
    public var draft: CaptureDraft
    public var id: String { clientId }
    public init(clientId: String = newID(), status: Status = .pending, draft: CaptureDraft) {
        self.clientId = clientId; self.status = status; self.draft = draft
    }
}

/// The body /api/capture/confirm takes: `{ "draft": CaptureActDraft }`.
public struct CaptureActDraft: Codable, Sendable, Hashable {
    /// todo, education_task or calendar_event.
    public var entity: CaptureDraft.Kind
    public var title: String
    public var dueDate, dueTime, notes: String?
    public init(entity: CaptureDraft.Kind, title: String, dueDate: String? = nil, dueTime: String? = nil, notes: String? = nil) {
        self.entity = entity; self.title = title; self.dueDate = dueDate; self.dueTime = dueTime; self.notes = notes
    }
    enum CodingKeys: String, CodingKey { case entity, title, dueDate = "due_date", dueTime = "due_time", notes }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(entity, forKey: .entity)
        try c.encode(title, forKey: .title)
        try c.encode(dueDate, forKey: .dueDate)
        try c.encode(dueTime, forKey: .dueTime)
        try c.encode(notes, forKey: .notes)
    }
}

public struct CaptureConfirmRequest: Codable, Sendable, Hashable {
    public var draft: CaptureActDraft
    public init(draft: CaptureActDraft) { self.draft = draft }
}

public struct PeopleExtract: Codable, Sendable, Hashable {
    public enum Intent: String, Codable, Sendable, Hashable, CaseIterable {
        case newPerson = "new_person", updatePerson = "update_person"
        case logInteraction = "log_interaction", addFollowUp = "add_follow_up"
    }
    public struct FollowUpNote: Codable, Sendable, Hashable {
        public var note: String
        public var dueDate: String?
        public init(note: String, dueDate: String? = nil) { self.note = note; self.dueDate = dueDate }
        enum CodingKeys: String, CodingKey { case note, dueDate = "due_date" }
    }
    public var intent: Intent
    public var personMatch: CapturePersonMatch?
    public var person: CaptureExtractedPerson?
    public var interaction: CaptureExtractedInteraction?
    /// Only for `addFollowUp`.
    public var followUp: FollowUpNote?
    public init(intent: Intent, personMatch: CapturePersonMatch? = nil, person: CaptureExtractedPerson? = nil,
                interaction: CaptureExtractedInteraction? = nil, followUp: FollowUpNote? = nil) {
        self.intent = intent; self.personMatch = personMatch; self.person = person
        self.interaction = interaction; self.followUp = followUp
    }
    enum CodingKeys: String, CodingKey {
        case intent, personMatch = "person_match", person, interaction, followUp = "follow_up"
    }
}

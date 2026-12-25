// Generated from Tests/StudyKitTests/Fixtures/schema.json (the live database, 24 Dec 2026).
// One struct per live table. Timestamps are ISO strings and days are "YYYY-MM-DD", as stored:
// use `Instant` and `LondonDay` to work with them. A column missing from a row decodes to its default.

import Foundation

public struct AcademicYear: StudyRow {
    public static let table = "years"
    public var id: String
    public var name: String?
    public var startDate: String?
    public var createdAt: String

    public init(id: String = newID(), name: String? = nil, startDate: String? = nil, createdAt: String = "") {
        self.id = id; self.name = name; self.startDate = startDate; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        startDate = try c.decodeIfPresent(String.self, forKey: .startDate)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, name, startDate = "start_date", createdAt = "created_at"
    }
}

public struct Account: StudyRow {
    public static let table = "accounts"
    public var id: String
    public var currency: String
    public var externalId: String?
    public var isHidden: Bool
    public var isPinned: Bool
    public var name: String
    public var openingBalanceMinorUnits: Int
    public var source: String
    public var createdAt: String

    public init(id: String = newID(), currency: String = "GBP", externalId: String? = nil, isHidden: Bool = false, isPinned: Bool = false, name: String = "", openingBalanceMinorUnits: Int = 0, source: String = "", createdAt: String = "") {
        self.id = id; self.currency = currency; self.externalId = externalId; self.isHidden = isHidden; self.isPinned = isPinned; self.name = name; self.openingBalanceMinorUnits = openingBalanceMinorUnits; self.source = source; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? "GBP"
        externalId = try c.decodeIfPresent(String.self, forKey: .externalId)
        isHidden = try c.decodeIfPresent(Bool.self, forKey: .isHidden) ?? false
        isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        openingBalanceMinorUnits = try c.decodeIfPresent(Int.self, forKey: .openingBalanceMinorUnits) ?? 0
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, currency, externalId = "external_id", isHidden = "is_hidden", isPinned = "is_pinned", name, openingBalanceMinorUnits = "opening_balance_minor_units", source, createdAt = "created_at"
    }
}

public struct AiUsageRow: StudyRow {
    public static let table = "ai_usage"
    public var rowID: String { String(id) }
    public var id: Int
    public var day: String
    public var estCostUsd: Double
    public var feature: String
    public var inputTokens: Int
    public var model: String
    public var outputTokens: Int
    public var tier: String
    public var createdAt: String

    public init(id: Int = 0, day: String = "", estCostUsd: Double = 0, feature: String = "", inputTokens: Int = 0, model: String = "", outputTokens: Int = 0, tier: String = "", createdAt: String = "") {
        self.id = id; self.day = day; self.estCostUsd = estCostUsd; self.feature = feature; self.inputTokens = inputTokens; self.model = model; self.outputTokens = outputTokens; self.tier = tier; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        day = try c.decodeIfPresent(String.self, forKey: .day) ?? ""
        estCostUsd = try c.decodeIfPresent(Double.self, forKey: .estCostUsd) ?? 0
        feature = try c.decodeIfPresent(String.self, forKey: .feature) ?? ""
        inputTokens = try c.decodeIfPresent(Int.self, forKey: .inputTokens) ?? 0
        model = try c.decodeIfPresent(String.self, forKey: .model) ?? ""
        outputTokens = try c.decodeIfPresent(Int.self, forKey: .outputTokens) ?? 0
        tier = try c.decodeIfPresent(String.self, forKey: .tier) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, day, estCostUsd = "est_cost_usd", feature, inputTokens = "input_tokens", model, outputTokens = "output_tokens", tier, createdAt = "created_at"
    }
}

public struct BbAnnouncement: StudyRow {
    public static let table = "bb_announcements"
    public static let columns = "id,bb_id,body_text,course_id,first_seen_at,last_seen_at,posted_at,read_at,removed_at,title,url"
    public var id: String
    public var bbId: String
    public var bodyText: String?
    public var courseId: String
    public var firstSeenAt: String
    public var lastSeenAt: String
    public var postedAt: String?
    public var readAt: String?
    public var removedAt: String?
    public var title: String
    public var url: String?

    public init(id: String = newID(), bbId: String = "", bodyText: String? = nil, courseId: String = "", firstSeenAt: String = "", lastSeenAt: String = "", postedAt: String? = nil, readAt: String? = nil, removedAt: String? = nil, title: String = "", url: String? = nil) {
        self.id = id; self.bbId = bbId; self.bodyText = bodyText; self.courseId = courseId; self.firstSeenAt = firstSeenAt; self.lastSeenAt = lastSeenAt; self.postedAt = postedAt; self.readAt = readAt; self.removedAt = removedAt; self.title = title; self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        bbId = try c.decodeIfPresent(String.self, forKey: .bbId) ?? ""
        bodyText = try c.decodeIfPresent(String.self, forKey: .bodyText)
        courseId = try c.decodeIfPresent(String.self, forKey: .courseId) ?? ""
        firstSeenAt = try c.decodeIfPresent(String.self, forKey: .firstSeenAt) ?? ""
        lastSeenAt = try c.decodeIfPresent(String.self, forKey: .lastSeenAt) ?? ""
        postedAt = try c.decodeIfPresent(String.self, forKey: .postedAt)
        readAt = try c.decodeIfPresent(String.self, forKey: .readAt)
        removedAt = try c.decodeIfPresent(String.self, forKey: .removedAt)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, bbId = "bb_id", bodyText = "body_text", courseId = "course_id", firstSeenAt = "first_seen_at", lastSeenAt = "last_seen_at", postedAt = "posted_at", readAt = "read_at", removedAt = "removed_at", title, url
    }
}

public struct BbAssignment: StudyRow {
    public static let table = "bb_assignments"
    public var id: String
    public var bbContentId: String?
    public var bbId: String
    public var courseId: String
    public var doneAt: String?
    public var dueAt: String?
    public var firstSeenAt: String
    public var isFormative: Bool?
    public var lastSeenAt: String
    public var removedAt: String?
    public var status: String
    public var title: String
    public var url: String?

    public init(id: String = newID(), bbContentId: String? = nil, bbId: String = "", courseId: String = "", doneAt: String? = nil, dueAt: String? = nil, firstSeenAt: String = "", isFormative: Bool? = nil, lastSeenAt: String = "", removedAt: String? = nil, status: String = "not_submitted", title: String = "", url: String? = nil) {
        self.id = id; self.bbContentId = bbContentId; self.bbId = bbId; self.courseId = courseId; self.doneAt = doneAt; self.dueAt = dueAt; self.firstSeenAt = firstSeenAt; self.isFormative = isFormative; self.lastSeenAt = lastSeenAt; self.removedAt = removedAt; self.status = status; self.title = title; self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        bbContentId = try c.decodeIfPresent(String.self, forKey: .bbContentId)
        bbId = try c.decodeIfPresent(String.self, forKey: .bbId) ?? ""
        courseId = try c.decodeIfPresent(String.self, forKey: .courseId) ?? ""
        doneAt = try c.decodeIfPresent(String.self, forKey: .doneAt)
        dueAt = try c.decodeIfPresent(String.self, forKey: .dueAt)
        firstSeenAt = try c.decodeIfPresent(String.self, forKey: .firstSeenAt) ?? ""
        isFormative = try c.decodeIfPresent(Bool.self, forKey: .isFormative)
        lastSeenAt = try c.decodeIfPresent(String.self, forKey: .lastSeenAt) ?? ""
        removedAt = try c.decodeIfPresent(String.self, forKey: .removedAt)
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "not_submitted"
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, bbContentId = "bb_content_id", bbId = "bb_id", courseId = "course_id", doneAt = "done_at", dueAt = "due_at", firstSeenAt = "first_seen_at", isFormative = "is_formative", lastSeenAt = "last_seen_at", removedAt = "removed_at", status, title, url
    }
}

public struct BbContent: StudyRow {
    public static let table = "bb_content"
    public static let columns = "id,available_from,bb_id,body_text,course_id,first_seen_at,kind,last_seen_at,links,parent_bb_id,path,removed_at,title,url,week_label"
    public var id: String
    public var availableFrom: String?
    public var bbId: String
    public var bodyText: String?
    public var courseId: String
    public var firstSeenAt: String
    public var kind: String
    public var lastSeenAt: String
    public var links: JSONValue
    public var parentBbId: String?
    public var path: [String]
    public var removedAt: String?
    public var title: String
    public var url: String?
    public var weekLabel: Int?

    public init(id: String = newID(), availableFrom: String? = nil, bbId: String = "", bodyText: String? = nil, courseId: String = "", firstSeenAt: String = "", kind: String = "other", lastSeenAt: String = "", links: JSONValue = .null, parentBbId: String? = nil, path: [String] = [], removedAt: String? = nil, title: String = "", url: String? = nil, weekLabel: Int? = nil) {
        self.id = id; self.availableFrom = availableFrom; self.bbId = bbId; self.bodyText = bodyText; self.courseId = courseId; self.firstSeenAt = firstSeenAt; self.kind = kind; self.lastSeenAt = lastSeenAt; self.links = links; self.parentBbId = parentBbId; self.path = path; self.removedAt = removedAt; self.title = title; self.url = url; self.weekLabel = weekLabel
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        availableFrom = try c.decodeIfPresent(String.self, forKey: .availableFrom)
        bbId = try c.decodeIfPresent(String.self, forKey: .bbId) ?? ""
        bodyText = try c.decodeIfPresent(String.self, forKey: .bodyText)
        courseId = try c.decodeIfPresent(String.self, forKey: .courseId) ?? ""
        firstSeenAt = try c.decodeIfPresent(String.self, forKey: .firstSeenAt) ?? ""
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "other"
        lastSeenAt = try c.decodeIfPresent(String.self, forKey: .lastSeenAt) ?? ""
        links = try c.decodeIfPresent(JSONValue.self, forKey: .links) ?? .null
        parentBbId = try c.decodeIfPresent(String.self, forKey: .parentBbId)
        path = try c.decodeIfPresent([String].self, forKey: .path) ?? []
        removedAt = try c.decodeIfPresent(String.self, forKey: .removedAt)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url)
        weekLabel = try c.decodeIfPresent(Int.self, forKey: .weekLabel)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, availableFrom = "available_from", bbId = "bb_id", bodyText = "body_text", courseId = "course_id", firstSeenAt = "first_seen_at", kind, lastSeenAt = "last_seen_at", links, parentBbId = "parent_bb_id", path, removedAt = "removed_at", title, url, weekLabel = "week_label"
    }
}

public struct BbContentAi: StudyRow {
    public static let table = "bb_content_ai"
    public var id: String
    public var classifiedHash: String?
    public var contentId: String
    public var explicitDate: String?
    public var extractedHash: String?
    public var lectureOrdinal: Int?
    public var model: String?
    public var readWithAi: Bool
    public var role: String
    public var sessionType: String?
    public var uniWeek: Int?
    public var updatedAt: String
    public var createdAt: String

    public init(id: String = newID(), classifiedHash: String? = nil, contentId: String = "", explicitDate: String? = nil, extractedHash: String? = nil, lectureOrdinal: Int? = nil, model: String? = nil, readWithAi: Bool = false, role: String = "other", sessionType: String? = nil, uniWeek: Int? = nil, updatedAt: String = "", createdAt: String = "") {
        self.id = id; self.classifiedHash = classifiedHash; self.contentId = contentId; self.explicitDate = explicitDate; self.extractedHash = extractedHash; self.lectureOrdinal = lectureOrdinal; self.model = model; self.readWithAi = readWithAi; self.role = role; self.sessionType = sessionType; self.uniWeek = uniWeek; self.updatedAt = updatedAt; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        classifiedHash = try c.decodeIfPresent(String.self, forKey: .classifiedHash)
        contentId = try c.decodeIfPresent(String.self, forKey: .contentId) ?? ""
        explicitDate = try c.decodeIfPresent(String.self, forKey: .explicitDate)
        extractedHash = try c.decodeIfPresent(String.self, forKey: .extractedHash)
        lectureOrdinal = try c.decodeIfPresent(Int.self, forKey: .lectureOrdinal)
        model = try c.decodeIfPresent(String.self, forKey: .model)
        readWithAi = try c.decodeIfPresent(Bool.self, forKey: .readWithAi) ?? false
        role = try c.decodeIfPresent(String.self, forKey: .role) ?? "other"
        sessionType = try c.decodeIfPresent(String.self, forKey: .sessionType)
        uniWeek = try c.decodeIfPresent(Int.self, forKey: .uniWeek)
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, classifiedHash = "classified_hash", contentId = "content_id", explicitDate = "explicit_date", extractedHash = "extracted_hash", lectureOrdinal = "lecture_ordinal", model, readWithAi = "read_with_ai", role, sessionType = "session_type", uniWeek = "uni_week", updatedAt = "updated_at", createdAt = "created_at"
    }
}

public struct BbCourse: StudyRow {
    public static let table = "bb_courses"
    public var id: String
    public var bbId: String
    public var courseCode: String
    public var firstSeenAt: String
    public var lastSeenAt: String
    public var moduleCode: String?
    public var name: String
    public var removedAt: String?
    public var term: String?
    public var url: String?
    public var weekOffset: Int
    public var workspaceId: String?

    public init(id: String = newID(), bbId: String = "", courseCode: String = "", firstSeenAt: String = "", lastSeenAt: String = "", moduleCode: String? = nil, name: String = "", removedAt: String? = nil, term: String? = nil, url: String? = nil, weekOffset: Int = 0, workspaceId: String? = nil) {
        self.id = id; self.bbId = bbId; self.courseCode = courseCode; self.firstSeenAt = firstSeenAt; self.lastSeenAt = lastSeenAt; self.moduleCode = moduleCode; self.name = name; self.removedAt = removedAt; self.term = term; self.url = url; self.weekOffset = weekOffset; self.workspaceId = workspaceId
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        bbId = try c.decodeIfPresent(String.self, forKey: .bbId) ?? ""
        courseCode = try c.decodeIfPresent(String.self, forKey: .courseCode) ?? ""
        firstSeenAt = try c.decodeIfPresent(String.self, forKey: .firstSeenAt) ?? ""
        lastSeenAt = try c.decodeIfPresent(String.self, forKey: .lastSeenAt) ?? ""
        moduleCode = try c.decodeIfPresent(String.self, forKey: .moduleCode)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        removedAt = try c.decodeIfPresent(String.self, forKey: .removedAt)
        term = try c.decodeIfPresent(String.self, forKey: .term)
        url = try c.decodeIfPresent(String.self, forKey: .url)
        weekOffset = try c.decodeIfPresent(Int.self, forKey: .weekOffset) ?? 0
        workspaceId = try c.decodeIfPresent(String.self, forKey: .workspaceId)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, bbId = "bb_id", courseCode = "course_code", firstSeenAt = "first_seen_at", lastSeenAt = "last_seen_at", moduleCode = "module_code", name, removedAt = "removed_at", term, url, weekOffset = "week_offset", workspaceId = "workspace_id"
    }
}

public struct BbGrade: StudyRow {
    public static let table = "bb_grades"
    public var id: String
    public var assignmentId: String?
    public var bbId: String
    public var courseId: String
    public var displayGrade: String?
    public var feedback: String?
    public var firstSeenAt: String
    public var lastSeenAt: String
    public var possible: Double?
    public var releasedAt: String?
    public var removedAt: String?
    public var score: Double?

    public init(id: String = newID(), assignmentId: String? = nil, bbId: String = "", courseId: String = "", displayGrade: String? = nil, feedback: String? = nil, firstSeenAt: String = "", lastSeenAt: String = "", possible: Double? = nil, releasedAt: String? = nil, removedAt: String? = nil, score: Double? = nil) {
        self.id = id; self.assignmentId = assignmentId; self.bbId = bbId; self.courseId = courseId; self.displayGrade = displayGrade; self.feedback = feedback; self.firstSeenAt = firstSeenAt; self.lastSeenAt = lastSeenAt; self.possible = possible; self.releasedAt = releasedAt; self.removedAt = removedAt; self.score = score
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        assignmentId = try c.decodeIfPresent(String.self, forKey: .assignmentId)
        bbId = try c.decodeIfPresent(String.self, forKey: .bbId) ?? ""
        courseId = try c.decodeIfPresent(String.self, forKey: .courseId) ?? ""
        displayGrade = try c.decodeIfPresent(String.self, forKey: .displayGrade)
        feedback = try c.decodeIfPresent(String.self, forKey: .feedback)
        firstSeenAt = try c.decodeIfPresent(String.self, forKey: .firstSeenAt) ?? ""
        lastSeenAt = try c.decodeIfPresent(String.self, forKey: .lastSeenAt) ?? ""
        possible = try c.decodeIfPresent(Double.self, forKey: .possible)
        releasedAt = try c.decodeIfPresent(String.self, forKey: .releasedAt)
        removedAt = try c.decodeIfPresent(String.self, forKey: .removedAt)
        score = try c.decodeIfPresent(Double.self, forKey: .score)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, assignmentId = "assignment_id", bbId = "bb_id", courseId = "course_id", displayGrade = "display_grade", feedback, firstSeenAt = "first_seen_at", lastSeenAt = "last_seen_at", possible, releasedAt = "released_at", removedAt = "removed_at", score
    }
}

public struct BbKeyDate: StudyRow {
    public static let table = "bb_key_dates"
    public var id: String
    public var aiDueOn: String?
    public var announcementId: String?
    public var assignmentId: String?
    public var category: String
    public var contentId: String?
    public var courseId: String
    public var documentId: String?
    public var doneAt: String?
    public var dueAt: String?
    public var dueOn: String
    public var fingerprint: String
    public var forSessionType: String?
    public var forWeek: Int?
    public var model: String?
    public var quote: String
    public var status: String
    public var title: String
    public var updatedAt: String
    public var createdAt: String

    public init(id: String = newID(), aiDueOn: String? = nil, announcementId: String? = nil, assignmentId: String? = nil, category: String = "other", contentId: String? = nil, courseId: String = "", documentId: String? = nil, doneAt: String? = nil, dueAt: String? = nil, dueOn: String = "", fingerprint: String = "", forSessionType: String? = nil, forWeek: Int? = nil, model: String? = nil, quote: String = "", status: String = "suggested", title: String = "", updatedAt: String = "", createdAt: String = "") {
        self.id = id; self.aiDueOn = aiDueOn; self.announcementId = announcementId; self.assignmentId = assignmentId; self.category = category; self.contentId = contentId; self.courseId = courseId; self.documentId = documentId; self.doneAt = doneAt; self.dueAt = dueAt; self.dueOn = dueOn; self.fingerprint = fingerprint; self.forSessionType = forSessionType; self.forWeek = forWeek; self.model = model; self.quote = quote; self.status = status; self.title = title; self.updatedAt = updatedAt; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        aiDueOn = try c.decodeIfPresent(String.self, forKey: .aiDueOn)
        announcementId = try c.decodeIfPresent(String.self, forKey: .announcementId)
        assignmentId = try c.decodeIfPresent(String.self, forKey: .assignmentId)
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "other"
        contentId = try c.decodeIfPresent(String.self, forKey: .contentId)
        courseId = try c.decodeIfPresent(String.self, forKey: .courseId) ?? ""
        documentId = try c.decodeIfPresent(String.self, forKey: .documentId)
        doneAt = try c.decodeIfPresent(String.self, forKey: .doneAt)
        dueAt = try c.decodeIfPresent(String.self, forKey: .dueAt)
        dueOn = try c.decodeIfPresent(String.self, forKey: .dueOn) ?? ""
        fingerprint = try c.decodeIfPresent(String.self, forKey: .fingerprint) ?? ""
        forSessionType = try c.decodeIfPresent(String.self, forKey: .forSessionType)
        forWeek = try c.decodeIfPresent(Int.self, forKey: .forWeek)
        model = try c.decodeIfPresent(String.self, forKey: .model)
        quote = try c.decodeIfPresent(String.self, forKey: .quote) ?? ""
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "suggested"
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, aiDueOn = "ai_due_on", announcementId = "announcement_id", assignmentId = "assignment_id", category, contentId = "content_id", courseId = "course_id", documentId = "document_id", doneAt = "done_at", dueAt = "due_at", dueOn = "due_on", fingerprint, forSessionType = "for_session_type", forWeek = "for_week", model, quote, status, title, updatedAt = "updated_at", createdAt = "created_at"
    }
}

public struct BbSessionOverride: StudyRow {
    public static let table = "bb_session_overrides"
    public var id: String
    public var action: String
    public var contentId: String
    public var sessionUid: String
    public var createdAt: String

    public init(id: String = newID(), action: String = "", contentId: String = "", sessionUid: String = "", createdAt: String = "") {
        self.id = id; self.action = action; self.contentId = contentId; self.sessionUid = sessionUid; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        action = try c.decodeIfPresent(String.self, forKey: .action) ?? ""
        contentId = try c.decodeIfPresent(String.self, forKey: .contentId) ?? ""
        sessionUid = try c.decodeIfPresent(String.self, forKey: .sessionUid) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, action, contentId = "content_id", sessionUid = "session_uid", createdAt = "created_at"
    }
}

public struct BbSyncRun: StudyRow {
    public static let table = "bb_sync_runs"
    public var id: String
    public var counts: JSONValue
    public var error: String?
    public var finishedAt: String
    public var ok: Bool
    public var startedAt: String
    public var trigger: String

    public init(id: String = newID(), counts: JSONValue = .null, error: String? = nil, finishedAt: String = "", ok: Bool = false, startedAt: String = "", trigger: String = "") {
        self.id = id; self.counts = counts; self.error = error; self.finishedAt = finishedAt; self.ok = ok; self.startedAt = startedAt; self.trigger = trigger
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        counts = try c.decodeIfPresent(JSONValue.self, forKey: .counts) ?? .null
        error = try c.decodeIfPresent(String.self, forKey: .error)
        finishedAt = try c.decodeIfPresent(String.self, forKey: .finishedAt) ?? ""
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok) ?? false
        startedAt = try c.decodeIfPresent(String.self, forKey: .startedAt) ?? ""
        trigger = try c.decodeIfPresent(String.self, forKey: .trigger) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, counts, error, finishedAt = "finished_at", ok, startedAt = "started_at", trigger
    }
}

public struct BiblePassage: StudyRow {
    public static let table = "bible_passages"
    public var id: String
    public var book: String
    public var bookOrder: Int
    public var chapter: Int
    public var verseEnd: Int?
    public var verseStart: Int?
    public var createdAt: String

    public init(id: String = newID(), book: String = "", bookOrder: Int = 0, chapter: Int = 0, verseEnd: Int? = nil, verseStart: Int? = nil, createdAt: String = "") {
        self.id = id; self.book = book; self.bookOrder = bookOrder; self.chapter = chapter; self.verseEnd = verseEnd; self.verseStart = verseStart; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        book = try c.decodeIfPresent(String.self, forKey: .book) ?? ""
        bookOrder = try c.decodeIfPresent(Int.self, forKey: .bookOrder) ?? 0
        chapter = try c.decodeIfPresent(Int.self, forKey: .chapter) ?? 0
        verseEnd = try c.decodeIfPresent(Int.self, forKey: .verseEnd)
        verseStart = try c.decodeIfPresent(Int.self, forKey: .verseStart)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, book, bookOrder = "book_order", chapter, verseEnd = "verse_end", verseStart = "verse_start", createdAt = "created_at"
    }
}

public struct BiblePassageNote: StudyRow {
    public static let table = "bible_passage_notes"
    public var id: String
    public var noteText: String
    public var passageId: String
    public var sessionId: String?
    public var createdAt: String

    public init(id: String = newID(), noteText: String = "", passageId: String = "", sessionId: String? = nil, createdAt: String = "") {
        self.id = id; self.noteText = noteText; self.passageId = passageId; self.sessionId = sessionId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        noteText = try c.decodeIfPresent(String.self, forKey: .noteText) ?? ""
        passageId = try c.decodeIfPresent(String.self, forKey: .passageId) ?? ""
        sessionId = try c.decodeIfPresent(String.self, forKey: .sessionId)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, noteText = "note_text", passageId = "passage_id", sessionId = "session_id", createdAt = "created_at"
    }
}

public struct BibleSessionQuestion: StudyRow {
    public static let table = "bible_session_questions"
    public var id: String
    public var answerText: String?
    public var answeredAt: String?
    public var position: Int
    public var questionText: String
    public var sessionId: String
    public var createdAt: String

    public init(id: String = newID(), answerText: String? = nil, answeredAt: String? = nil, position: Int = 0, questionText: String = "", sessionId: String = "", createdAt: String = "") {
        self.id = id; self.answerText = answerText; self.answeredAt = answeredAt; self.position = position; self.questionText = questionText; self.sessionId = sessionId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        answerText = try c.decodeIfPresent(String.self, forKey: .answerText)
        answeredAt = try c.decodeIfPresent(String.self, forKey: .answeredAt)
        position = try c.decodeIfPresent(Int.self, forKey: .position) ?? 0
        questionText = try c.decodeIfPresent(String.self, forKey: .questionText) ?? ""
        sessionId = try c.decodeIfPresent(String.self, forKey: .sessionId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, answerText = "answer_text", answeredAt = "answered_at", position, questionText = "question_text", sessionId = "session_id", createdAt = "created_at"
    }
}

public struct BibleStudy: StudyRow {
    public static let table = "bible_studies"
    public var id: String
    public var completedAt: String?
    public var details: String?
    public var startedAt: String
    public var status: String
    public var title: String
    public var createdAt: String

    public init(id: String = newID(), completedAt: String? = nil, details: String? = nil, startedAt: String = "", status: String = "active", title: String = "", createdAt: String = "") {
        self.id = id; self.completedAt = completedAt; self.details = details; self.startedAt = startedAt; self.status = status; self.title = title; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        completedAt = try c.decodeIfPresent(String.self, forKey: .completedAt)
        details = try c.decodeIfPresent(String.self, forKey: .details)
        startedAt = try c.decodeIfPresent(String.self, forKey: .startedAt) ?? ""
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "active"
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, completedAt = "completed_at", details = "description", startedAt = "started_at", status, title, createdAt = "created_at"
    }
}

public struct BibleStudySession: StudyRow {
    public static let table = "bible_study_sessions"
    public var id: String
    public var completedAt: String?
    public var passageId: String
    public var sessionNumber: Int
    public var startedAt: String?
    public var studyId: String
    public var title: String?
    public var createdAt: String

    public init(id: String = newID(), completedAt: String? = nil, passageId: String = "", sessionNumber: Int = 0, startedAt: String? = nil, studyId: String = "", title: String? = nil, createdAt: String = "") {
        self.id = id; self.completedAt = completedAt; self.passageId = passageId; self.sessionNumber = sessionNumber; self.startedAt = startedAt; self.studyId = studyId; self.title = title; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        completedAt = try c.decodeIfPresent(String.self, forKey: .completedAt)
        passageId = try c.decodeIfPresent(String.self, forKey: .passageId) ?? ""
        sessionNumber = try c.decodeIfPresent(Int.self, forKey: .sessionNumber) ?? 0
        startedAt = try c.decodeIfPresent(String.self, forKey: .startedAt)
        studyId = try c.decodeIfPresent(String.self, forKey: .studyId) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, completedAt = "completed_at", passageId = "passage_id", sessionNumber = "session_number", startedAt = "started_at", studyId = "study_id", title, createdAt = "created_at"
    }
}

public struct BibleTopic: StudyRow {
    public static let table = "bible_topics"
    public var id: String
    public var label: String
    public var slug: String
    public var sortOrder: Int
    public var createdAt: String

    public init(id: String = newID(), label: String = "", slug: String = "", sortOrder: Int = 0, createdAt: String = "") {
        self.id = id; self.label = label; self.slug = slug; self.sortOrder = sortOrder; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        slug = try c.decodeIfPresent(String.self, forKey: .slug) ?? ""
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, label, slug, sortOrder = "sort_order", createdAt = "created_at"
    }
}

public struct BibleTopicPassage: StudyRow {
    public static let table = "bible_topic_passages"
    public var id: String
    public var passageId: String
    public var reason: String
    public var sortOrder: Int
    public var topicId: String
    public var createdAt: String

    public init(id: String = newID(), passageId: String = "", reason: String = "", sortOrder: Int = 0, topicId: String = "", createdAt: String = "") {
        self.id = id; self.passageId = passageId; self.reason = reason; self.sortOrder = sortOrder; self.topicId = topicId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        passageId = try c.decodeIfPresent(String.self, forKey: .passageId) ?? ""
        reason = try c.decodeIfPresent(String.self, forKey: .reason) ?? ""
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        topicId = try c.decodeIfPresent(String.self, forKey: .topicId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, passageId = "passage_id", reason, sortOrder = "sort_order", topicId = "topic_id", createdAt = "created_at"
    }
}

public struct CourseworkTask: StudyRow {
    public static let table = "tasks"
    public var id: String
    public var creditWeight: Int?
    public var details: String?
    public var dueDate: String?
    public var grade: String?
    public var moduleId: String?
    public var notes: String?
    public var status: String?
    public var title: String?
    public var type: String?
    public var createdAt: String

    public init(id: String = newID(), creditWeight: Int? = nil, details: String? = nil, dueDate: String? = nil, grade: String? = nil, moduleId: String? = nil, notes: String? = nil, status: String? = nil, title: String? = nil, type: String? = nil, createdAt: String = "") {
        self.id = id; self.creditWeight = creditWeight; self.details = details; self.dueDate = dueDate; self.grade = grade; self.moduleId = moduleId; self.notes = notes; self.status = status; self.title = title; self.type = type; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        creditWeight = try c.decodeIfPresent(Int.self, forKey: .creditWeight)
        details = try c.decodeIfPresent(String.self, forKey: .details)
        dueDate = try c.decodeIfPresent(String.self, forKey: .dueDate)
        grade = try c.decodeIfPresent(String.self, forKey: .grade)
        moduleId = try c.decodeIfPresent(String.self, forKey: .moduleId)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        status = try c.decodeIfPresent(String.self, forKey: .status)
        title = try c.decodeIfPresent(String.self, forKey: .title)
        type = try c.decodeIfPresent(String.self, forKey: .type)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, creditWeight = "credit_weight", details = "description", dueDate = "due_date", grade, moduleId = "module_id", notes, status, title, type, createdAt = "created_at"
    }
}

public struct EducationModule: StudyRow {
    public static let table = "modules"
    public var id: String
    public var name: String?
    public var onenoteSectionId: String?
    public var onenoteSectionName: String?
    public var yearId: String?
    public var createdAt: String

    public init(id: String = newID(), name: String? = nil, onenoteSectionId: String? = nil, onenoteSectionName: String? = nil, yearId: String? = nil, createdAt: String = "") {
        self.id = id; self.name = name; self.onenoteSectionId = onenoteSectionId; self.onenoteSectionName = onenoteSectionName; self.yearId = yearId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        onenoteSectionId = try c.decodeIfPresent(String.self, forKey: .onenoteSectionId)
        onenoteSectionName = try c.decodeIfPresent(String.self, forKey: .onenoteSectionName)
        yearId = try c.decodeIfPresent(String.self, forKey: .yearId)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, name, onenoteSectionId = "onenote_section_id", onenoteSectionName = "onenote_section_name", yearId = "year_id", createdAt = "created_at"
    }
}

public struct EducationTask: StudyRow {
    public static let table = "education_tasks"
    public var id: String
    public var completedAt: String?
    public var dueDate: String?
    public var moduleId: String?
    public var notes: String?
    public var title: String
    public var createdAt: String

    public init(id: String = newID(), completedAt: String? = nil, dueDate: String? = nil, moduleId: String? = nil, notes: String? = nil, title: String = "", createdAt: String = "") {
        self.id = id; self.completedAt = completedAt; self.dueDate = dueDate; self.moduleId = moduleId; self.notes = notes; self.title = title; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        completedAt = try c.decodeIfPresent(String.self, forKey: .completedAt)
        dueDate = try c.decodeIfPresent(String.self, forKey: .dueDate)
        moduleId = try c.decodeIfPresent(String.self, forKey: .moduleId)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, completedAt = "completed_at", dueDate = "due_date", moduleId = "module_id", notes, title, createdAt = "created_at"
    }
}

public struct FollowUp: StudyRow {
    public static let table = "follow_ups"
    public var id: String
    public var done: Bool
    public var dueDate: String?
    public var interactionId: String?
    public var note: String
    public var personId: String
    public var createdAt: String
    public var completedAt: String?

    public init(id: String = newID(), done: Bool = false, dueDate: String? = nil, interactionId: String? = nil, note: String = "", personId: String = "", createdAt: String = "", completedAt: String? = nil) {
        self.id = id; self.done = done; self.dueDate = dueDate; self.interactionId = interactionId; self.note = note; self.personId = personId; self.createdAt = createdAt; self.completedAt = completedAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        dueDate = try c.decodeIfPresent(String.self, forKey: .dueDate)
        interactionId = try c.decodeIfPresent(String.self, forKey: .interactionId)
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        personId = try c.decodeIfPresent(String.self, forKey: .personId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        completedAt = try c.decodeIfPresent(String.self, forKey: .completedAt)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, done, dueDate = "due_date", interactionId = "interaction_id", note, personId = "person_id", createdAt = "created_at", completedAt = "completed_at"
    }
}

public struct Habit: StudyRow {
    public static let table = "daily_goal_habits"
    public var id: String
    public var colour: String
    public var daysOfWeek: [Int]?
    public var details: String
    public var frequencyType: String
    public var icon: String
    public var isActive: Bool
    public var isQuantifiable: Bool
    public var name: String
    public var sortOrder: Int
    public var targetValue: Double?
    public var unit: String?
    public var weeklyTarget: Int?
    public var widget: String
    public var createdAt: String

    public init(id: String = newID(), colour: String = "", daysOfWeek: [Int]? = nil, details: String = "", frequencyType: String = "", icon: String = "", isActive: Bool = true, isQuantifiable: Bool = false, name: String = "", sortOrder: Int = 0, targetValue: Double? = nil, unit: String? = nil, weeklyTarget: Int? = nil, widget: String = "", createdAt: String = "") {
        self.id = id; self.colour = colour; self.daysOfWeek = daysOfWeek; self.details = details; self.frequencyType = frequencyType; self.icon = icon; self.isActive = isActive; self.isQuantifiable = isQuantifiable; self.name = name; self.sortOrder = sortOrder; self.targetValue = targetValue; self.unit = unit; self.weeklyTarget = weeklyTarget; self.widget = widget; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        colour = try c.decodeIfPresent(String.self, forKey: .colour) ?? ""
        daysOfWeek = try c.decodeIfPresent([Int].self, forKey: .daysOfWeek)
        details = try c.decodeIfPresent(String.self, forKey: .details) ?? ""
        frequencyType = try c.decodeIfPresent(String.self, forKey: .frequencyType) ?? ""
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? ""
        isActive = try c.decodeIfPresent(Bool.self, forKey: .isActive) ?? true
        isQuantifiable = try c.decodeIfPresent(Bool.self, forKey: .isQuantifiable) ?? false
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        targetValue = try c.decodeIfPresent(Double.self, forKey: .targetValue)
        unit = try c.decodeIfPresent(String.self, forKey: .unit)
        weeklyTarget = try c.decodeIfPresent(Int.self, forKey: .weeklyTarget)
        widget = try c.decodeIfPresent(String.self, forKey: .widget) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, colour, daysOfWeek = "days_of_week", details = "description", frequencyType = "frequency_type", icon, isActive = "is_active", isQuantifiable = "is_quantifiable", name, sortOrder = "sort_order", targetValue = "target_value", unit, weeklyTarget = "weekly_target", widget, createdAt = "created_at"
    }
}

public struct HabitCompletion: StudyRow {
    public static let table = "daily_goal_habit_completions"
    public var id: String
    public var completedOn: String
    public var habitId: String
    public var value: Double?
    public var createdAt: String

    public init(id: String = newID(), completedOn: String = "", habitId: String = "", value: Double? = nil, createdAt: String = "") {
        self.id = id; self.completedOn = completedOn; self.habitId = habitId; self.value = value; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        completedOn = try c.decodeIfPresent(String.self, forKey: .completedOn) ?? ""
        habitId = try c.decodeIfPresent(String.self, forKey: .habitId) ?? ""
        value = try c.decodeIfPresent(Double.self, forKey: .value)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, completedOn = "completed_on", habitId = "habit_id", value, createdAt = "created_at"
    }
}

public struct HabitStep: StudyRow {
    public static let table = "habit_steps"
    public var id: String
    public var habitId: String
    public var isCore: Bool
    public var sortOrder: Int
    public var title: String
    public var createdAt: String

    public init(id: String = newID(), habitId: String = "", isCore: Bool = false, sortOrder: Int = 0, title: String = "", createdAt: String = "") {
        self.id = id; self.habitId = habitId; self.isCore = isCore; self.sortOrder = sortOrder; self.title = title; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        habitId = try c.decodeIfPresent(String.self, forKey: .habitId) ?? ""
        isCore = try c.decodeIfPresent(Bool.self, forKey: .isCore) ?? false
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, habitId = "habit_id", isCore = "is_core", sortOrder = "sort_order", title, createdAt = "created_at"
    }
}

public struct HabitStepCheck: StudyRow {
    public static let table = "habit_step_checks"
    public var id: String
    public var checkedOn: String
    public var habitId: String
    public var stepId: String
    public var createdAt: String

    public init(id: String = newID(), checkedOn: String = "", habitId: String = "", stepId: String = "", createdAt: String = "") {
        self.id = id; self.checkedOn = checkedOn; self.habitId = habitId; self.stepId = stepId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        checkedOn = try c.decodeIfPresent(String.self, forKey: .checkedOn) ?? ""
        habitId = try c.decodeIfPresent(String.self, forKey: .habitId) ?? ""
        stepId = try c.decodeIfPresent(String.self, forKey: .stepId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, checkedOn = "checked_on", habitId = "habit_id", stepId = "step_id", createdAt = "created_at"
    }
}

public struct HiddenSpace: StudyRow {
    public static let table = "starling_hidden_spaces"
    public var id: String
    public var accountId: String
    public var spaceExternalId: String
    public var createdAt: String

    public init(id: String = newID(), accountId: String = "", spaceExternalId: String = "", createdAt: String = "") {
        self.id = id; self.accountId = accountId; self.spaceExternalId = spaceExternalId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        accountId = try c.decodeIfPresent(String.self, forKey: .accountId) ?? ""
        spaceExternalId = try c.decodeIfPresent(String.self, forKey: .spaceExternalId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, accountId = "account_id", spaceExternalId = "space_external_id", createdAt = "created_at"
    }
}

public struct InstagramFollow: StudyRow {
    public static let table = "instagram_follows"
    public var id: String
    public var category: String?
    public var displayName: String?
    public var followedAt: String
    public var handle: String
    public var note: String?
    public var personId: String?

    public init(id: String = newID(), category: String? = nil, displayName: String? = nil, followedAt: String = "", handle: String = "", note: String? = nil, personId: String? = nil) {
        self.id = id; self.category = category; self.displayName = displayName; self.followedAt = followedAt; self.handle = handle; self.note = note; self.personId = personId
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        category = try c.decodeIfPresent(String.self, forKey: .category)
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName)
        followedAt = try c.decodeIfPresent(String.self, forKey: .followedAt) ?? ""
        handle = try c.decodeIfPresent(String.self, forKey: .handle) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note)
        personId = try c.decodeIfPresent(String.self, forKey: .personId)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, category, displayName = "display_name", followedAt = "followed_at", handle, note, personId = "person_id"
    }
}

public struct Integration: StudyRow {
    public static let table = "integrations"
    public static let columns = "id,account_email,connected_at,expires_at,last_error,last_synced_at,provider,scopes"
    public var id: String
    public var accountEmail: String?
    public var connectedAt: String
    public var expiresAt: String?
    public var lastError: String?
    public var lastSyncedAt: String?
    public var provider: String
    public var scopes: [String]

    public init(id: String = newID(), accountEmail: String? = nil, connectedAt: String = "", expiresAt: String? = nil, lastError: String? = nil, lastSyncedAt: String? = nil, provider: String = "", scopes: [String] = []) {
        self.id = id; self.accountEmail = accountEmail; self.connectedAt = connectedAt; self.expiresAt = expiresAt; self.lastError = lastError; self.lastSyncedAt = lastSyncedAt; self.provider = provider; self.scopes = scopes
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        accountEmail = try c.decodeIfPresent(String.self, forKey: .accountEmail)
        connectedAt = try c.decodeIfPresent(String.self, forKey: .connectedAt) ?? ""
        expiresAt = try c.decodeIfPresent(String.self, forKey: .expiresAt)
        lastError = try c.decodeIfPresent(String.self, forKey: .lastError)
        lastSyncedAt = try c.decodeIfPresent(String.self, forKey: .lastSyncedAt)
        provider = try c.decodeIfPresent(String.self, forKey: .provider) ?? ""
        scopes = try c.decodeIfPresent([String].self, forKey: .scopes) ?? []
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, accountEmail = "account_email", connectedAt = "connected_at", expiresAt = "expires_at", lastError = "last_error", lastSyncedAt = "last_synced_at", provider, scopes
    }
}

public struct Interaction: StudyRow {
    public static let table = "interactions"
    public var id: String
    public var channel: String
    public var occurredAt: String
    public var placeId: String?
    public var summary: String
    public var title: String?
    public var createdAt: String

    public init(id: String = newID(), channel: String = "in_person", occurredAt: String = "", placeId: String? = nil, summary: String = "", title: String? = nil, createdAt: String = "") {
        self.id = id; self.channel = channel; self.occurredAt = occurredAt; self.placeId = placeId; self.summary = summary; self.title = title; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        channel = try c.decodeIfPresent(String.self, forKey: .channel) ?? "in_person"
        occurredAt = try c.decodeIfPresent(String.self, forKey: .occurredAt) ?? ""
        placeId = try c.decodeIfPresent(String.self, forKey: .placeId)
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, channel, occurredAt = "occurred_at", placeId = "place_id", summary, title, createdAt = "created_at"
    }
}

public struct InteractionPerson: StudyRow {
    public static let table = "interaction_people"
    public var id: String
    public var interactionId: String
    public var personId: String
    public var createdAt: String

    public init(id: String = newID(), interactionId: String = "", personId: String = "", createdAt: String = "") {
        self.id = id; self.interactionId = interactionId; self.personId = personId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        interactionId = try c.decodeIfPresent(String.self, forKey: .interactionId) ?? ""
        personId = try c.decodeIfPresent(String.self, forKey: .personId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, interactionId = "interaction_id", personId = "person_id", createdAt = "created_at"
    }
}

public struct LectureSession: StudyRow {
    public static let table = "lecture_sessions"
    public var id: String
    public var moduleCode: String?
    public var noReadings: Bool
    public var note: String?
    public var notesDoneAt: String?
    public var prepDoneAt: String?
    public var startsAt: String?
    public var title: String
    public var tracked: Bool
    public var uid: String
    public var createdAt: String

    public init(id: String = newID(), moduleCode: String? = nil, noReadings: Bool = false, note: String? = nil, notesDoneAt: String? = nil, prepDoneAt: String? = nil, startsAt: String? = nil, title: String = "", tracked: Bool = false, uid: String = "", createdAt: String = "") {
        self.id = id; self.moduleCode = moduleCode; self.noReadings = noReadings; self.note = note; self.notesDoneAt = notesDoneAt; self.prepDoneAt = prepDoneAt; self.startsAt = startsAt; self.title = title; self.tracked = tracked; self.uid = uid; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        moduleCode = try c.decodeIfPresent(String.self, forKey: .moduleCode)
        noReadings = try c.decodeIfPresent(Bool.self, forKey: .noReadings) ?? false
        note = try c.decodeIfPresent(String.self, forKey: .note)
        notesDoneAt = try c.decodeIfPresent(String.self, forKey: .notesDoneAt)
        prepDoneAt = try c.decodeIfPresent(String.self, forKey: .prepDoneAt)
        startsAt = try c.decodeIfPresent(String.self, forKey: .startsAt)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        tracked = try c.decodeIfPresent(Bool.self, forKey: .tracked) ?? false
        uid = try c.decodeIfPresent(String.self, forKey: .uid) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, moduleCode = "module_code", noReadings = "no_readings", note, notesDoneAt = "notes_done_at", prepDoneAt = "prep_done_at", startsAt = "starts_at", title, tracked, uid, createdAt = "created_at"
    }
}

public struct LinkFolder: StudyRow {
    public static let table = "link_folders"
    public var id: String
    public var archivedAt: String?
    public var color: String
    public var name: String
    public var sortOrder: Int
    public var createdAt: String

    public init(id: String = newID(), archivedAt: String? = nil, color: String = "", name: String = "", sortOrder: Int = 0, createdAt: String = "") {
        self.id = id; self.archivedAt = archivedAt; self.color = color; self.name = name; self.sortOrder = sortOrder; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        archivedAt = try c.decodeIfPresent(String.self, forKey: .archivedAt)
        color = try c.decodeIfPresent(String.self, forKey: .color) ?? ""
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, archivedAt = "archived_at", color, name, sortOrder = "sort_order", createdAt = "created_at"
    }
}

public struct MoneyTransaction: StudyRow {
    public static let table = "transactions"
    public static let columns = "id,account_id,account_label,amount,amount_minor_units,category,date,description,external_id,merchant_name,source,type,created_at,starling_status:raw->>status"
    public var id: String
    public var accountId: String?
    public var accountLabel: String?
    public var amount: Double?
    public var amountMinorUnits: Int?
    public var category: String
    public var date: String
    public var details: String?
    public var externalId: String?
    public var merchantName: String?
    public var source: String
    public var type: String
    public var createdAt: String
    public var starlingStatus: String?

    public init(id: String = newID(), accountId: String? = nil, accountLabel: String? = nil, amount: Double? = nil, amountMinorUnits: Int? = nil, category: String = "", date: String = "", details: String? = nil, externalId: String? = nil, merchantName: String? = nil, source: String = "manual", type: String = "", createdAt: String = "", starlingStatus: String? = nil) {
        self.id = id; self.accountId = accountId; self.accountLabel = accountLabel; self.amount = amount; self.amountMinorUnits = amountMinorUnits; self.category = category; self.date = date; self.details = details; self.externalId = externalId; self.merchantName = merchantName; self.source = source; self.type = type; self.createdAt = createdAt; self.starlingStatus = starlingStatus
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        accountId = try c.decodeIfPresent(String.self, forKey: .accountId)
        accountLabel = try c.decodeIfPresent(String.self, forKey: .accountLabel)
        amount = try c.decodeIfPresent(Double.self, forKey: .amount)
        amountMinorUnits = try c.decodeIfPresent(Int.self, forKey: .amountMinorUnits)
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? ""
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? ""
        details = try c.decodeIfPresent(String.self, forKey: .details)
        externalId = try c.decodeIfPresent(String.self, forKey: .externalId)
        merchantName = try c.decodeIfPresent(String.self, forKey: .merchantName)
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? "manual"
        type = try c.decodeIfPresent(String.self, forKey: .type) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        starlingStatus = try c.decodeIfPresent(String.self, forKey: .starlingStatus)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, accountId = "account_id", accountLabel = "account_label", amount, amountMinorUnits = "amount_minor_units", category, date, details = "description", externalId = "external_id", merchantName = "merchant_name", source, type, createdAt = "created_at", starlingStatus = "starling_status"
    }
}

public struct PerplexityLink: StudyRow {
    public static let table = "perplexity_links"
    public var id: String
    public var folder: String
    public var title: String
    public var url: String
    public var createdAt: String

    public init(id: String = newID(), folder: String = "", title: String = "", url: String = "", createdAt: String = "") {
        self.id = id; self.folder = folder; self.title = title; self.url = url; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        folder = try c.decodeIfPresent(String.self, forKey: .folder) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, folder, title, url, createdAt = "created_at"
    }
}

public struct Person: StudyRow {
    public static let table = "people"
    public static let columns = "id,archived,birthday,company,email,full_name,google_resource_name,google_synced_at,how_we_met,job_title,linkedin_url,notes,phone,photo_url,tags,updated_at,created_at"
    public var id: String
    public var archived: Bool
    public var birthday: String?
    public var company: String?
    public var email: String?
    public var fullName: String
    public var googleResourceName: String?
    public var googleSyncedAt: String?
    public var howWeMet: String?
    public var jobTitle: String?
    public var linkedinUrl: String?
    public var notes: String?
    public var phone: String?
    public var photoUrl: String?
    public var tags: [String]
    public var updatedAt: String
    public var createdAt: String

    public init(id: String = newID(), archived: Bool = false, birthday: String? = nil, company: String? = nil, email: String? = nil, fullName: String = "", googleResourceName: String? = nil, googleSyncedAt: String? = nil, howWeMet: String? = nil, jobTitle: String? = nil, linkedinUrl: String? = nil, notes: String? = nil, phone: String? = nil, photoUrl: String? = nil, tags: [String] = [], updatedAt: String = "", createdAt: String = "") {
        self.id = id; self.archived = archived; self.birthday = birthday; self.company = company; self.email = email; self.fullName = fullName; self.googleResourceName = googleResourceName; self.googleSyncedAt = googleSyncedAt; self.howWeMet = howWeMet; self.jobTitle = jobTitle; self.linkedinUrl = linkedinUrl; self.notes = notes; self.phone = phone; self.photoUrl = photoUrl; self.tags = tags; self.updatedAt = updatedAt; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        archived = try c.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        birthday = try c.decodeIfPresent(String.self, forKey: .birthday)
        company = try c.decodeIfPresent(String.self, forKey: .company)
        email = try c.decodeIfPresent(String.self, forKey: .email)
        fullName = try c.decodeIfPresent(String.self, forKey: .fullName) ?? ""
        googleResourceName = try c.decodeIfPresent(String.self, forKey: .googleResourceName)
        googleSyncedAt = try c.decodeIfPresent(String.self, forKey: .googleSyncedAt)
        howWeMet = try c.decodeIfPresent(String.self, forKey: .howWeMet)
        jobTitle = try c.decodeIfPresent(String.self, forKey: .jobTitle)
        linkedinUrl = try c.decodeIfPresent(String.self, forKey: .linkedinUrl)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        phone = try c.decodeIfPresent(String.self, forKey: .phone)
        photoUrl = try c.decodeIfPresent(String.self, forKey: .photoUrl)
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, archived, birthday, company, email, fullName = "full_name", googleResourceName = "google_resource_name", googleSyncedAt = "google_synced_at", howWeMet = "how_we_met", jobTitle = "job_title", linkedinUrl = "linkedin_url", notes, phone, photoUrl = "photo_url", tags, updatedAt = "updated_at", createdAt = "created_at"
    }
}

public struct Place: StudyRow {
    public static let table = "places"
    public var id: String
    public var address: String?
    public var category: String
    public var latitude: Double?
    public var longitude: Double?
    public var name: String
    public var notes: String?
    public var createdAt: String

    public init(id: String = newID(), address: String? = nil, category: String = "other", latitude: Double? = nil, longitude: Double? = nil, name: String = "", notes: String? = nil, createdAt: String = "") {
        self.id = id; self.address = address; self.category = category; self.latitude = latitude; self.longitude = longitude; self.name = name; self.notes = notes; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        address = try c.decodeIfPresent(String.self, forKey: .address)
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "other"
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, address, category, latitude, longitude, name, notes, createdAt = "created_at"
    }
}

public struct Prompt: StudyRow {
    public static let table = "prompts"
    public var id: String
    public var prompt: String
    public var title: String
    public var createdAt: String

    public init(id: String = newID(), prompt: String = "", title: String = "", createdAt: String = "") {
        self.id = id; self.prompt = prompt; self.title = title; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        prompt = try c.decodeIfPresent(String.self, forKey: .prompt) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, prompt, title, createdAt = "created_at"
    }
}

public struct QuickLink: StudyRow {
    public static let table = "quick_links"
    public var id: String
    public var archivedAt: String?
    public var faviconCustomUrl: String?
    public var faviconPath: String?
    public var folderId: String?
    public var isPinned: Bool
    public var lastOpenedAt: String?
    public var sortOrder: Int
    public var title: String
    public var url: String
    public var createdAt: String

    public init(id: String = newID(), archivedAt: String? = nil, faviconCustomUrl: String? = nil, faviconPath: String? = nil, folderId: String? = nil, isPinned: Bool = false, lastOpenedAt: String? = nil, sortOrder: Int = 0, title: String = "", url: String = "", createdAt: String = "") {
        self.id = id; self.archivedAt = archivedAt; self.faviconCustomUrl = faviconCustomUrl; self.faviconPath = faviconPath; self.folderId = folderId; self.isPinned = isPinned; self.lastOpenedAt = lastOpenedAt; self.sortOrder = sortOrder; self.title = title; self.url = url; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        archivedAt = try c.decodeIfPresent(String.self, forKey: .archivedAt)
        faviconCustomUrl = try c.decodeIfPresent(String.self, forKey: .faviconCustomUrl)
        faviconPath = try c.decodeIfPresent(String.self, forKey: .faviconPath)
        folderId = try c.decodeIfPresent(String.self, forKey: .folderId)
        isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        lastOpenedAt = try c.decodeIfPresent(String.self, forKey: .lastOpenedAt)
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, archivedAt = "archived_at", faviconCustomUrl = "favicon_custom_url", faviconPath = "favicon_path", folderId = "folder_id", isPinned = "is_pinned", lastOpenedAt = "last_opened_at", sortOrder = "sort_order", title, url, createdAt = "created_at"
    }
}

public struct Routine: StudyRow {
    public static let table = "routines"
    public var id: String
    public var colour: String
    public var name: String
    public var createdAt: String

    public init(id: String = newID(), colour: String = "", name: String = "", createdAt: String = "") {
        self.id = id; self.colour = colour; self.name = name; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        colour = try c.decodeIfPresent(String.self, forKey: .colour) ?? ""
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, colour, name, createdAt = "created_at"
    }
}

public struct RoutineInstance: StudyRow {
    public static let table = "routine_instances"
    public var id: String
    public var durationMinutes: Int
    public var googleEventId: String
    public var routineColour: String
    public var routineId: String?
    public var routineName: String
    public var startAt: String
    public var createdAt: String

    public init(id: String = newID(), durationMinutes: Int = 0, googleEventId: String = "", routineColour: String = "", routineId: String? = nil, routineName: String = "", startAt: String = "", createdAt: String = "") {
        self.id = id; self.durationMinutes = durationMinutes; self.googleEventId = googleEventId; self.routineColour = routineColour; self.routineId = routineId; self.routineName = routineName; self.startAt = startAt; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        durationMinutes = try c.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? 0
        googleEventId = try c.decodeIfPresent(String.self, forKey: .googleEventId) ?? ""
        routineColour = try c.decodeIfPresent(String.self, forKey: .routineColour) ?? ""
        routineId = try c.decodeIfPresent(String.self, forKey: .routineId)
        routineName = try c.decodeIfPresent(String.self, forKey: .routineName) ?? ""
        startAt = try c.decodeIfPresent(String.self, forKey: .startAt) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, durationMinutes = "duration_minutes", googleEventId = "google_event_id", routineColour = "routine_colour", routineId = "routine_id", routineName = "routine_name", startAt = "start_at", createdAt = "created_at"
    }
}

public struct RoutineStep: StudyRow {
    public static let table = "routine_items"
    public var id: String
    public var details: String
    public var durationMinutes: Int
    public var name: String
    public var routineId: String
    public var sortOrder: Int
    public var createdAt: String

    public init(id: String = newID(), details: String = "", durationMinutes: Int = 0, name: String = "", routineId: String = "", sortOrder: Int = 0, createdAt: String = "") {
        self.id = id; self.details = details; self.durationMinutes = durationMinutes; self.name = name; self.routineId = routineId; self.sortOrder = sortOrder; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        details = try c.decodeIfPresent(String.self, forKey: .details) ?? ""
        durationMinutes = try c.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? 0
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        routineId = try c.decodeIfPresent(String.self, forKey: .routineId) ?? ""
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, details = "description", durationMinutes = "duration_minutes", name, routineId = "routine_id", sortOrder = "sort_order", createdAt = "created_at"
    }
}

public struct SessionTask: StudyRow {
    public static let table = "session_tasks"
    public var id: String
    public var doneAt: String?
    public var phase: String
    public var position: Int
    public var sessionUid: String
    public var title: String
    public var url: String?
    public var createdAt: String

    public init(id: String = newID(), doneAt: String? = nil, phase: String = "prep", position: Int = 0, sessionUid: String = "", title: String = "", url: String? = nil, createdAt: String = "") {
        self.id = id; self.doneAt = doneAt; self.phase = phase; self.position = position; self.sessionUid = sessionUid; self.title = title; self.url = url; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        doneAt = try c.decodeIfPresent(String.self, forKey: .doneAt)
        phase = try c.decodeIfPresent(String.self, forKey: .phase) ?? "prep"
        position = try c.decodeIfPresent(Int.self, forKey: .position) ?? 0
        sessionUid = try c.decodeIfPresent(String.self, forKey: .sessionUid) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, doneAt = "done_at", phase, position, sessionUid = "session_uid", title, url, createdAt = "created_at"
    }
}

public struct SpaceSnapshot: StudyRow {
    public static let table = "starling_space_snapshots"
    public var id: String
    public var accountId: String
    public var currency: String
    public var minorUnits: Int
    public var name: String
    public var spaceExternalId: String
    public var spaceType: String
    public var state: String?
    public var syncedAt: String

    public init(id: String = newID(), accountId: String = "", currency: String = "", minorUnits: Int = 0, name: String = "", spaceExternalId: String = "", spaceType: String = "", state: String? = nil, syncedAt: String = "") {
        self.id = id; self.accountId = accountId; self.currency = currency; self.minorUnits = minorUnits; self.name = name; self.spaceExternalId = spaceExternalId; self.spaceType = spaceType; self.state = state; self.syncedAt = syncedAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        accountId = try c.decodeIfPresent(String.self, forKey: .accountId) ?? ""
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? ""
        minorUnits = try c.decodeIfPresent(Int.self, forKey: .minorUnits) ?? 0
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        spaceExternalId = try c.decodeIfPresent(String.self, forKey: .spaceExternalId) ?? ""
        spaceType = try c.decodeIfPresent(String.self, forKey: .spaceType) ?? ""
        state = try c.decodeIfPresent(String.self, forKey: .state)
        syncedAt = try c.decodeIfPresent(String.self, forKey: .syncedAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, accountId = "account_id", currency, minorUnits = "minor_units", name, spaceExternalId = "space_external_id", spaceType = "space_type", state, syncedAt = "synced_at"
    }
}

public struct TaskResearchLink: StudyRow {
    public static let table = "task_research_links"
    public var id: String
    public var perplexityLinkId: String?
    public var promptId: String?
    public var taskId: String
    public var createdAt: String

    public init(id: String = newID(), perplexityLinkId: String? = nil, promptId: String? = nil, taskId: String = "", createdAt: String = "") {
        self.id = id; self.perplexityLinkId = perplexityLinkId; self.promptId = promptId; self.taskId = taskId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        perplexityLinkId = try c.decodeIfPresent(String.self, forKey: .perplexityLinkId)
        promptId = try c.decodeIfPresent(String.self, forKey: .promptId)
        taskId = try c.decodeIfPresent(String.self, forKey: .taskId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, perplexityLinkId = "perplexity_link_id", promptId = "prompt_id", taskId = "task_id", createdAt = "created_at"
    }
}

public struct TaskTimeLog: StudyRow {
    public static let table = "time_logs"
    public var id: String
    public var date: String
    public var minutesSpent: Int
    public var taskId: String
    public var createdAt: String

    public init(id: String = newID(), date: String = "", minutesSpent: Int = 0, taskId: String = "", createdAt: String = "") {
        self.id = id; self.date = date; self.minutesSpent = minutesSpent; self.taskId = taskId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? ""
        minutesSpent = try c.decodeIfPresent(Int.self, forKey: .minutesSpent) ?? 0
        taskId = try c.decodeIfPresent(String.self, forKey: .taskId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, date, minutesSpent = "minutes_spent", taskId = "task_id", createdAt = "created_at"
    }
}

public struct TimerSegment: StudyRow {
    public static let table = "time_sessions"
    public var id: String
    public var checkinAcknowledgedAt: String?
    public var client: String
    public var endedAt: String?
    public var endedReason: String?
    public var label: String?
    public var note: String?
    public var sessionGroupId: String
    public var startedAt: String
    public var workspaceId: String
    public var createdAt: String

    public init(id: String = newID(), checkinAcknowledgedAt: String? = nil, client: String = "phone", endedAt: String? = nil, endedReason: String? = nil, label: String? = nil, note: String? = nil, sessionGroupId: String = "", startedAt: String = "", workspaceId: String = "", createdAt: String = "") {
        self.id = id; self.checkinAcknowledgedAt = checkinAcknowledgedAt; self.client = client; self.endedAt = endedAt; self.endedReason = endedReason; self.label = label; self.note = note; self.sessionGroupId = sessionGroupId; self.startedAt = startedAt; self.workspaceId = workspaceId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        checkinAcknowledgedAt = try c.decodeIfPresent(String.self, forKey: .checkinAcknowledgedAt)
        client = try c.decodeIfPresent(String.self, forKey: .client) ?? "phone"
        endedAt = try c.decodeIfPresent(String.self, forKey: .endedAt)
        endedReason = try c.decodeIfPresent(String.self, forKey: .endedReason)
        label = try c.decodeIfPresent(String.self, forKey: .label)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        sessionGroupId = try c.decodeIfPresent(String.self, forKey: .sessionGroupId) ?? ""
        startedAt = try c.decodeIfPresent(String.self, forKey: .startedAt) ?? ""
        workspaceId = try c.decodeIfPresent(String.self, forKey: .workspaceId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, checkinAcknowledgedAt = "checkin_acknowledged_at", client, endedAt = "ended_at", endedReason = "ended_reason", label, note, sessionGroupId = "session_group_id", startedAt = "started_at", workspaceId = "workspace_id", createdAt = "created_at"
    }
}

public struct Todo: StudyRow {
    public static let table = "todos"
    public var id: String
    public var completedAt: String?
    public var dueDate: String?
    public var dueTime: String?
    public var listId: String?
    public var mstodoListId: String?
    public var mstodoTaskId: String?
    public var notes: String?
    public var parentId: String?
    public var starred: Bool
    public var title: String
    public var workspaceId: String?
    public var createdAt: String
    public var mstodoChecklistItemId: String?

    public init(id: String = newID(), completedAt: String? = nil, dueDate: String? = nil, dueTime: String? = nil, listId: String? = nil, mstodoListId: String? = nil, mstodoTaskId: String? = nil, notes: String? = nil, parentId: String? = nil, starred: Bool = false, title: String = "", workspaceId: String? = nil, createdAt: String = "", mstodoChecklistItemId: String? = nil) {
        self.id = id; self.completedAt = completedAt; self.dueDate = dueDate; self.dueTime = dueTime; self.listId = listId; self.mstodoListId = mstodoListId; self.mstodoTaskId = mstodoTaskId; self.notes = notes; self.parentId = parentId; self.starred = starred; self.title = title; self.workspaceId = workspaceId; self.createdAt = createdAt; self.mstodoChecklistItemId = mstodoChecklistItemId
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        completedAt = try c.decodeIfPresent(String.self, forKey: .completedAt)
        dueDate = try c.decodeIfPresent(String.self, forKey: .dueDate)
        dueTime = try c.decodeIfPresent(String.self, forKey: .dueTime)
        listId = try c.decodeIfPresent(String.self, forKey: .listId)
        mstodoListId = try c.decodeIfPresent(String.self, forKey: .mstodoListId)
        mstodoTaskId = try c.decodeIfPresent(String.self, forKey: .mstodoTaskId)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        parentId = try c.decodeIfPresent(String.self, forKey: .parentId)
        starred = try c.decodeIfPresent(Bool.self, forKey: .starred) ?? false
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        workspaceId = try c.decodeIfPresent(String.self, forKey: .workspaceId)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        mstodoChecklistItemId = try c.decodeIfPresent(String.self, forKey: .mstodoChecklistItemId)
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, completedAt = "completed_at", dueDate = "due_date", dueTime = "due_time", listId = "list_id", mstodoListId = "mstodo_list_id", mstodoTaskId = "mstodo_task_id", notes, parentId = "parent_id", starred, title, workspaceId = "workspace_id", createdAt = "created_at", mstodoChecklistItemId = "mstodo_checklist_item_id"
    }
}

public struct TodoList: StudyRow {
    public static let table = "todo_lists"
    public var id: String
    public var color: String
    public var name: String
    public var sortOrder: Int
    public var createdAt: String

    public init(id: String = newID(), color: String = "", name: String = "", sortOrder: Int = 0, createdAt: String = "") {
        self.id = id; self.color = color; self.name = name; self.sortOrder = sortOrder; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        color = try c.decodeIfPresent(String.self, forKey: .color) ?? ""
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, color, name, sortOrder = "sort_order", createdAt = "created_at"
    }
}

public struct Topic: StudyRow {
    public static let table = "topics"
    public var id: String
    public var confidence: Int?
    public var moduleId: String?
    public var name: String?
    public var createdAt: String

    public init(id: String = newID(), confidence: Int? = nil, moduleId: String? = nil, name: String? = nil, createdAt: String = "") {
        self.id = id; self.confidence = confidence; self.moduleId = moduleId; self.name = name; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        confidence = try c.decodeIfPresent(Int.self, forKey: .confidence)
        moduleId = try c.decodeIfPresent(String.self, forKey: .moduleId)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, confidence, moduleId = "module_id", name, createdAt = "created_at"
    }
}

public struct UserSettingsRow: StudyRow {
    public static let table = "user_settings"
    public static let primaryKey = "user_id"
    public var id: String { userId }
    public var userId: String
    public var calendarView: String
    public var hiddenNavItems: [String]
    public var homeLayout: JSONValue
    public var homeLayoutPhone: JSONValue?
    public var launcherLinkIds: [String]
    public var updatedAt: String
    public var weekOneStart: String?
    public var workFilter: JSONValue

    public init(userId: String, calendarView: String = "week", hiddenNavItems: [String] = [], homeLayout: JSONValue = .null, homeLayoutPhone: JSONValue? = nil, launcherLinkIds: [String] = [], updatedAt: String = "", weekOneStart: String? = nil, workFilter: JSONValue = .null) {
        self.userId = userId; self.calendarView = calendarView; self.hiddenNavItems = hiddenNavItems; self.homeLayout = homeLayout; self.homeLayoutPhone = homeLayoutPhone; self.launcherLinkIds = launcherLinkIds; self.updatedAt = updatedAt; self.weekOneStart = weekOneStart; self.workFilter = workFilter
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        userId = try c.decode(String.self, forKey: .userId)
        calendarView = try c.decodeIfPresent(String.self, forKey: .calendarView) ?? "week"
        hiddenNavItems = try c.decodeIfPresent([String].self, forKey: .hiddenNavItems) ?? []
        homeLayout = try c.decodeIfPresent(JSONValue.self, forKey: .homeLayout) ?? .null
        homeLayoutPhone = try c.decodeIfPresent(JSONValue.self, forKey: .homeLayoutPhone)
        launcherLinkIds = try c.decodeIfPresent([String].self, forKey: .launcherLinkIds) ?? []
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
        weekOneStart = try c.decodeIfPresent(String.self, forKey: .weekOneStart)
        workFilter = try c.decodeIfPresent(JSONValue.self, forKey: .workFilter) ?? .null
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case userId = "user_id", calendarView = "calendar_view", hiddenNavItems = "hidden_nav_items", homeLayout = "home_layout", homeLayoutPhone = "home_layout_phone", launcherLinkIds = "launcher_link_ids", updatedAt = "updated_at", weekOneStart = "week_one_start", workFilter = "work_filter"
    }
}

public struct Workspace: StudyRow {
    public static let table = "workspaces"
    public var id: String
    public var archivedAt: String?
    public var collapsedSections: [String]
    public var color: String?
    public var folderId: String?
    public var hiddenSections: [String]
    public var moduleCode: String?
    public var subtitle: String?
    public var title: String
    public var weeklyMinutesTarget: Int?
    public var createdAt: String

    public init(id: String = newID(), archivedAt: String? = nil, collapsedSections: [String] = [], color: String? = nil, folderId: String? = nil, hiddenSections: [String] = [], moduleCode: String? = nil, subtitle: String? = nil, title: String = "", weeklyMinutesTarget: Int? = nil, createdAt: String = "") {
        self.id = id; self.archivedAt = archivedAt; self.collapsedSections = collapsedSections; self.color = color; self.folderId = folderId; self.hiddenSections = hiddenSections; self.moduleCode = moduleCode; self.subtitle = subtitle; self.title = title; self.weeklyMinutesTarget = weeklyMinutesTarget; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        archivedAt = try c.decodeIfPresent(String.self, forKey: .archivedAt)
        collapsedSections = try c.decodeIfPresent([String].self, forKey: .collapsedSections) ?? []
        color = try c.decodeIfPresent(String.self, forKey: .color)
        folderId = try c.decodeIfPresent(String.self, forKey: .folderId)
        hiddenSections = try c.decodeIfPresent([String].self, forKey: .hiddenSections) ?? []
        moduleCode = try c.decodeIfPresent(String.self, forKey: .moduleCode)
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        weeklyMinutesTarget = try c.decodeIfPresent(Int.self, forKey: .weeklyMinutesTarget)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, archivedAt = "archived_at", collapsedSections = "collapsed_sections", color, folderId = "folder_id", hiddenSections = "hidden_sections", moduleCode = "module_code", subtitle, title, weeklyMinutesTarget = "weekly_minutes_target", createdAt = "created_at"
    }
}

public struct WorkspaceFolder: StudyRow {
    public static let table = "workspace_folders"
    public var id: String
    public var color: String?
    public var name: String
    public var parentId: String?
    public var sortOrder: Int
    public var createdAt: String

    public init(id: String = newID(), color: String? = nil, name: String = "", parentId: String? = nil, sortOrder: Int = 0, createdAt: String = "") {
        self.id = id; self.color = color; self.name = name; self.parentId = parentId; self.sortOrder = sortOrder; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        color = try c.decodeIfPresent(String.self, forKey: .color)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        parentId = try c.decodeIfPresent(String.self, forKey: .parentId)
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, color, name, parentId = "parent_id", sortOrder = "sort_order", createdAt = "created_at"
    }
}

public struct WorkspaceLink: StudyRow {
    public static let table = "workspace_links"
    public var id: String
    public var citation: String?
    public var completedAt: String?
    public var doi: String?
    public var faviconPath: String?
    public var isReading: Bool
    public var kind: String
    public var metaLabel: String?
    public var position: Int
    public var sessionUid: String?
    public var title: String
    public var url: String
    public var week: Int?
    public var workspaceId: String
    public var createdAt: String

    public init(id: String = newID(), citation: String? = nil, completedAt: String? = nil, doi: String? = nil, faviconPath: String? = nil, isReading: Bool = false, kind: String = "other", metaLabel: String? = nil, position: Int = 0, sessionUid: String? = nil, title: String = "", url: String = "", week: Int? = nil, workspaceId: String = "", createdAt: String = "") {
        self.id = id; self.citation = citation; self.completedAt = completedAt; self.doi = doi; self.faviconPath = faviconPath; self.isReading = isReading; self.kind = kind; self.metaLabel = metaLabel; self.position = position; self.sessionUid = sessionUid; self.title = title; self.url = url; self.week = week; self.workspaceId = workspaceId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        citation = try c.decodeIfPresent(String.self, forKey: .citation)
        completedAt = try c.decodeIfPresent(String.self, forKey: .completedAt)
        doi = try c.decodeIfPresent(String.self, forKey: .doi)
        faviconPath = try c.decodeIfPresent(String.self, forKey: .faviconPath)
        isReading = try c.decodeIfPresent(Bool.self, forKey: .isReading) ?? false
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "other"
        metaLabel = try c.decodeIfPresent(String.self, forKey: .metaLabel)
        position = try c.decodeIfPresent(Int.self, forKey: .position) ?? 0
        sessionUid = try c.decodeIfPresent(String.self, forKey: .sessionUid)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        week = try c.decodeIfPresent(Int.self, forKey: .week)
        workspaceId = try c.decodeIfPresent(String.self, forKey: .workspaceId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, citation, completedAt = "completed_at", doi, faviconPath = "favicon_path", isReading = "is_reading", kind, metaLabel = "meta_label", position, sessionUid = "session_uid", title, url, week, workspaceId = "workspace_id", createdAt = "created_at"
    }
}

public struct WorkspaceLinkTodo: StudyRow {
    public static let table = "workspace_link_todos"
    public var id: String
    public var todoId: String
    public var workspaceLinkId: String
    public var createdAt: String

    public init(id: String = newID(), todoId: String = "", workspaceLinkId: String = "", createdAt: String = "") {
        self.id = id; self.todoId = todoId; self.workspaceLinkId = workspaceLinkId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        todoId = try c.decodeIfPresent(String.self, forKey: .todoId) ?? ""
        workspaceLinkId = try c.decodeIfPresent(String.self, forKey: .workspaceLinkId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, todoId = "todo_id", workspaceLinkId = "workspace_link_id", createdAt = "created_at"
    }
}

public struct WorkspaceNote: StudyRow {
    public static let table = "workspace_notes"
    public var id: String
    public var body: String
    public var footnote: String?
    public var kind: String
    public var tags: [String]
    public var workspaceId: String
    public var createdAt: String

    public init(id: String = newID(), body: String = "", footnote: String? = nil, kind: String = "note", tags: [String] = [], workspaceId: String = "", createdAt: String = "") {
        self.id = id; self.body = body; self.footnote = footnote; self.kind = kind; self.tags = tags; self.workspaceId = workspaceId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        footnote = try c.decodeIfPresent(String.self, forKey: .footnote)
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "note"
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        workspaceId = try c.decodeIfPresent(String.self, forKey: .workspaceId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, body, footnote, kind, tags, workspaceId = "workspace_id", createdAt = "created_at"
    }
}

public struct WorkspaceTimeLog: StudyRow {
    public static let table = "workspace_time_logs"
    public var id: String
    public var day: String
    public var minutes: Int
    public var note: String?
    public var workspaceId: String
    public var createdAt: String

    public init(id: String = newID(), day: String = "", minutes: Int = 0, note: String? = nil, workspaceId: String = "", createdAt: String = "") {
        self.id = id; self.day = day; self.minutes = minutes; self.note = note; self.workspaceId = workspaceId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        day = try c.decodeIfPresent(String.self, forKey: .day) ?? ""
        minutes = try c.decodeIfPresent(Int.self, forKey: .minutes) ?? 0
        note = try c.decodeIfPresent(String.self, forKey: .note)
        workspaceId = try c.decodeIfPresent(String.self, forKey: .workspaceId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, day, minutes, note, workspaceId = "workspace_id", createdAt = "created_at"
    }
}

public struct WorkspaceVisit: StudyRow {
    public static let table = "workspace_sessions"
    public var id: String
    public var startedAt: String
    public var workspaceId: String
    public var createdAt: String

    public init(id: String = newID(), startedAt: String = "", workspaceId: String = "", createdAt: String = "") {
        self.id = id; self.startedAt = startedAt; self.workspaceId = workspaceId; self.createdAt = createdAt
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        startedAt = try c.decodeIfPresent(String.self, forKey: .startedAt) ?? ""
        workspaceId = try c.decodeIfPresent(String.self, forKey: .workspaceId) ?? ""
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    public enum CodingKeys: String, CodingKey, CaseIterable, Sendable {
        case id, startedAt = "started_at", workspaceId = "workspace_id", createdAt = "created_at"
    }
}

/// Every table the kit reads, for refresh, demo and schema tests.
public let allStudyRowTypes: [any StudyRow.Type] = [
    AcademicYear.self, Account.self, AiUsageRow.self, BbAnnouncement.self, BbAssignment.self, BbContent.self,
    BbContentAi.self, BbCourse.self, BbGrade.self, BbKeyDate.self, BbSessionOverride.self, BbSyncRun.self,
    BiblePassage.self, BiblePassageNote.self, BibleSessionQuestion.self, BibleStudy.self, BibleStudySession.self, BibleTopic.self,
    BibleTopicPassage.self, CourseworkTask.self, EducationModule.self, EducationTask.self, FollowUp.self, Habit.self,
    HabitCompletion.self, HabitStep.self, HabitStepCheck.self, HiddenSpace.self, InstagramFollow.self, Integration.self,
    Interaction.self, InteractionPerson.self, LectureSession.self, LinkFolder.self, MoneyTransaction.self, PerplexityLink.self,
    Person.self, Place.self, Prompt.self, QuickLink.self, Routine.self, RoutineInstance.self,
    RoutineStep.self, SessionTask.self, SpaceSnapshot.self, TaskResearchLink.self, TaskTimeLog.self, TimerSegment.self,
    Todo.self, TodoList.self, Topic.self, UserSettingsRow.self, Workspace.self, WorkspaceFolder.self,
    WorkspaceLink.self, WorkspaceLinkTodo.self, WorkspaceNote.self, WorkspaceTimeLog.self, WorkspaceVisit.self
]

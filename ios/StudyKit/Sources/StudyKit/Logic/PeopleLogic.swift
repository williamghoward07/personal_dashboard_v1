import Foundation

/// Ordering, filtering and wording on the People page (app/components/widgets/people, lib/places.ts).
/// The web has no birthday ordering rule, so there is none here.
public enum PeopleLogic {
    // MARK: Follow-ups

    public static func isDone(_ f: FollowUp) -> Bool { f.done || f.completedAt != nil }

    /// Open, soonest due first, undated last.
    public static func openFollowUps(_ all: [FollowUp], personId: String? = nil) -> [FollowUp] {
        let open = all.filter { !isDone($0) && (personId == nil || $0.personId == personId) }
        // A person's own page keeps the fetched order.
        if personId != nil { return open }
        return open.stableSorted { a, b in
            switch (a.dueDate, b.dueDate) {
            case (nil, nil): 0
            case (nil, _): 1
            case (_, nil): -1
            case (let x?, let y?): compare(x, y)
            }
        }
    }

    /// The "Bring up next time" card shows the first three, in fetched (newest created) order.
    public static func recentlyDone(_ all: [FollowUp], limit: Int = 3) -> [FollowUp] {
        Array(all.filter(isDone).prefix(limit))
    }

    /// A person's closed follow-ups, latest completion first. Rows with only `done` sort by when they were made.
    public static func closedFollowUps(_ all: [FollowUp], personId: String) -> [FollowUp] {
        all.filter { $0.personId == personId && isDone($0) }
            .stableSorted { compare($1.completedAt ?? $1.createdAt, $0.completedAt ?? $0.createdAt) }
    }

    // MARK: Directory

    public static func allTags(_ people: [Person]) -> [String] { Set(people.flatMap(\.tags)).sorted() }

    public static func directory(_ people: [Person], query: String = "", tag: String? = nil) -> [Person] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return people.filter { p in
            if p.archived { return false }
            if let tag, !tag.isEmpty, !p.tags.contains(tag) { return false }
            return q.isEmpty || [p.fullName, p.email, p.company, p.jobTitle, p.notes, p.howWeMet]
                .contains { $0?.lowercased().contains(q) ?? false }
        }
    }

    public static func initials(_ fullName: String) -> String {
        let parts = fullName.split(whereSeparator: \.isWhitespace)
        guard let first = parts.first else { return "?" }
        if parts.count == 1 { return first.prefix(2).uppercased() }
        return "\(first.prefix(1))\(parts.last!.prefix(1))".uppercased()
    }

    /// "12 Mar 2026", the London day.
    public static func formatDate(_ iso: String) -> String {
        guard let key = LondonDay.key(of: iso), let p = EnglishDate.parts(key) else { return iso }
        return "\(p.day) \(EnglishDate.intlShort(p.month)) \(p.year)"
    }

    // MARK: Interactions

    public static let channels: [(value: String, label: String)] = [
        ("in_person", "In person"), ("call", "Call"), ("video", "Video"),
        ("message", "Message"), ("email", "Email"), ("other", "Other"),
    ]
    public static func channelLabel(_ channel: String) -> String { channels.first { $0.value == channel }?.label ?? "Other" }

    public static func people(for interactionId: String, links: [InteractionPerson], people: [Person]) -> [Person] {
        let ids = Set(links.filter { $0.interactionId == interactionId }.map(\.personId))
        return people.filter { ids.contains($0.id) }
    }
    public static func interactions(for personId: String, links: [InteractionPerson],
                                    interactions: [Interaction]) -> [Interaction] {
        let ids = Set(links.filter { $0.personId == personId }.map(\.interactionId))
        return interactions.filter { ids.contains($0.id) }
    }
    public static func attendeeNames(_ interactionId: String, links: [InteractionPerson], people: [Person]) -> String {
        self.people(for: interactionId, links: links, people: people).map(\.fullName).joined(separator: ", ")
    }

    /// Distinct people met at a place, in the order first met.
    public static func peopleMet(at placeId: String, interactions: [Interaction], links: [InteractionPerson],
                                 people: [Person]) -> [Person] {
        var seen: Set<String> = []
        return interactions.filter { $0.placeId == placeId }
            .flatMap { self.people(for: $0.id, links: links, people: people) }
            .filter { seen.insert($0.id).inserted }
    }

    // MARK: Places

    public static let placeCategories: [(value: String, label: String)] = [
        ("cafe", "Cafe"), ("university", "University"), ("pub", "Pub"), ("restaurant", "Restaurant"), ("gym", "Gym"),
        ("office", "Office"), ("home", "Home"), ("event", "Event"), ("other", "Other"),
    ]
    public static func placeCategoryLabel(_ category: String) -> String {
        placeCategories.first { $0.value == category }?.label ?? "Other"
    }

    /// A Google Maps search link: coordinates, else the address, else the name.
    public static func mapURL(_ place: Place) -> String? {
        let query: String
        if let lat = place.latitude, let lon = place.longitude {
            query = "\(number(lat)),\(number(lon))"
        } else {
            query = place.address.flatMap { $0.isEmpty ? nil : $0 } ?? place.name
        }
        return query.isEmpty ? nil : "https://www.google.com/maps/search/?api=1&query=\(encodeURIComponent(query))"
    }
    /// Whole numbers without ".0", as JavaScript writes them.
    private static func number(_ d: Double) -> String { Int(exactly: d).map(String.init) ?? String(d) }
}

import Foundation

/// App Library ordering and the home launcher (lib/app-launcher).
public enum AppsLogic {
    public static let unfiledKey = "unfiled"

    public struct RowPatch: Sendable, Hashable {
        public var id: String
        public var sortOrder: Int?
        /// Outer nil leaves the folder alone; `.some(nil)` unfiles.
        public var folderId: String??
        public init(id: String, sortOrder: Int? = nil, folderId: String?? = nil) { self.id = id; self.sortOrder = sortOrder; self.folderId = folderId }
        /// The columns to write.
        public var fields: [String: JSONValue] {
            var f: [String: JSONValue] = [:]
            if let sortOrder { f["sort_order"] = .number(Double(sortOrder)) }
            if let folderId { f["folder_id"] = JSONValue(folderId) }
            return f
        }
    }

    // MARK: Order

    public static func folderKey(of link: QuickLink) -> String { link.folderId ?? unfiledKey }

    /// Links by folder key, each group in input order.
    public static func groupLinks(_ links: [QuickLink]) -> [String: [QuickLink]] { Dictionary(grouping: links, by: folderKey) }

    /// Folder by folder in the given order, Unfiled last; a link in an unknown folder is never dropped.
    public static func displayOrder(_ links: [QuickLink], folderIds: [String]) -> [QuickLink] {
        let groups = groupLinks(links)
        var ordered = (folderIds + [unfiledKey]).flatMap { groups[$0] ?? [] }
        var done = Set(folderIds + [unfiledKey])
        for key in links.map(folderKey) where done.insert(key).inserted { ordered += groups[key] ?? [] }
        return ordered
    }

    /// Moves a link to where `overId` is, possibly into another folder; without one it goes to the
    /// end of the target folder.
    public static func moveLink(_ links: [QuickLink], activeId: String, targetFolderId: String?, overId: String?) -> [QuickLink] {
        guard let from = links.firstIndex(where: { $0.id == activeId }) else { return links }
        var moved = links[from]
        moved.folderId = targetFolderId
        var rest = links.filter { $0.id != activeId }
        if let overId, overId != activeId, let over = rest.firstIndex(where: { $0.id == overId }) {
            // Dragging down within a group lands after the target, otherwise before it.
            let inOriginal = links.firstIndex { $0.id == overId } ?? 0
            let after = folderKey(of: links[from]) == folderKey(of: moved) && from < inOriginal
            rest.insert(moved, at: after ? over + 1 : over)
            return rest
        }
        let last = rest.lastIndex { folderKey(of: $0) == folderKey(of: moved) }
        rest.insert(moved, at: last.map { $0 + 1 } ?? rest.count)
        return rest
    }

    /// Writes needed to store `ordered` (display order) as one sequence 0..n across every folder.
    public static func linkOrderPatches(_ ordered: [QuickLink], previous: [QuickLink]) -> [RowPatch] {
        let before = Dictionary(previous.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        return ordered.enumerated().compactMap { index, link in
            let prev = before[link.id]
            var patch = RowPatch(id: link.id)
            if prev == nil || prev!.sortOrder != index { patch.sortOrder = index }
            if prev == nil || prev!.folderId != link.folderId { patch.folderId = .some(link.folderId) }
            return patch.sortOrder == nil && patch.folderId == nil ? nil : patch
        }
    }

    public static func folderOrderPatches(_ ordered: [LinkFolder]) -> [RowPatch] {
        ordered.enumerated().compactMap { $1.sortOrder == $0 ? nil : RowPatch(id: $1.id, sortOrder: $0) }
    }

    public static func apply(_ patches: [RowPatch], to links: [QuickLink]) -> [QuickLink] {
        let byId = Dictionary(patches.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        return links.map { link in
            guard let p = byId[link.id] else { return link }
            var link = link
            if let s = p.sortOrder { link.sortOrder = s }
            if let f = p.folderId { link.folderId = f }
            return link
        }
    }

    // MARK: Launcher selection

    /// The stored ids that still exist, without duplicates, in stored order.
    public static func resolveLauncherIds(_ ids: [String], available: some Sequence<String>) -> [String] {
        let available = Set(available)
        var seen: Set<String> = []
        return ids.filter { available.contains($0) && seen.insert($0).inserted }
    }
    /// First-time seed from the retired `is_pinned` links.
    public static func seedLauncherIds(_ links: [QuickLink]) -> [String] {
        links.filter(\.isPinned).stableSorted { $0.sortOrder - $1.sortOrder }.map(\.id)
    }
    public static func toggleLauncherLink(_ ids: [String], _ id: String) -> [String] {
        ids.contains(id) ? ids.filter { $0 != id } : ids + [id]
    }
    public static func reorderLauncherIds(_ ids: [String], activeId: String, overId: String) -> [String] {
        guard let from = ids.firstIndex(of: activeId), let to = ids.firstIndex(of: overId), from != to else { return ids }
        var next = ids
        next.insert(next.remove(at: from), at: to)
        return next
    }

    // MARK: Launcher groups

    public enum LauncherEntry: Sendable, Hashable, Identifiable {
        case link(QuickLink)
        case folder(LinkFolder, [QuickLink])
        public var id: String {
            switch self {
            case .link(let l): l.id
            case .folder(let f, _): f.id
            }
        }
    }

    /// Selected links, each folder grouped where its first selected link sits. Archived ones are left out.
    public static func groupLauncherLinks(_ links: [QuickLink], folders: [LinkFolder]) -> [LauncherEntry] {
        let byId = Dictionary(folders.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        var entries: [LauncherEntry] = [], position: [String: Int] = [:]
        for link in links where link.archivedAt == nil {
            let folder = link.folderId.flatMap { byId[$0] }
            if folder?.archivedAt != nil { continue }
            guard let folder else { entries.append(.link(link)); continue }
            if let i = position[folder.id], case .folder(_, let held) = entries[i] { entries[i] = .folder(folder, held + [link]) }
            else { position[folder.id] = entries.count; entries.append(.folder(folder, [link])) }
        }
        return entries
    }

    /// The home launcher from the stored ids.
    public static func launcher(ids: [String], links: [QuickLink], folders: [LinkFolder]) -> [LauncherEntry] {
        let byId = Dictionary(links.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        return groupLauncherLinks(resolveLauncherIds(ids, available: byId.keys).compactMap { byId[$0] }, folders: folders)
    }
}

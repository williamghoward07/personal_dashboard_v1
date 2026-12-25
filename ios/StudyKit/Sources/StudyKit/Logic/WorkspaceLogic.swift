import Foundation

/// Workspace folders, tags and source kinds (lib/workspaces). Colours are accent names, icons SF Symbols.
public enum WorkspaceLogic {
    // MARK: Folders

    public static let defaultAccent = "teal"
    /// The colours offered for workspaces and folders.
    public static let accents = ["teal", "mint", "blue", "orange", "pink", "purple", "amber", "crimson", "neutral"]

    public static func isAccent(_ value: String?) -> Bool { value.map { accents.contains($0) } ?? false }

    private static func byId(_ folders: [WorkspaceFolder]) -> [String: WorkspaceFolder] {
        Dictionary(folders.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
    }

    /// Root-first chain of folders down to `folderId`. Safe against cycles.
    public static func folderPath(_ folders: [WorkspaceFolder], _ folderId: String?) -> [WorkspaceFolder] {
        let lookup = byId(folders)
        var path: [WorkspaceFolder] = [], seen: Set<String> = []
        var current = folderId.flatMap { lookup[$0] }
        while let folder = current, seen.insert(folder.id).inserted {
            path.insert(folder, at: 0)
            current = folder.parentId.flatMap { lookup[$0] }
        }
        return path
    }

    /// `folderId` and every folder nested beneath it.
    public static func descendantIds(_ folders: [WorkspaceFolder], _ folderId: String) -> Set<String> {
        var children: [String: [String]] = [:]
        for f in folders { if let p = f.parentId { children[p, default: []].append(f.id) } }
        var result: Set<String> = [], stack = [folderId]
        while let id = stack.popLast() {
            if result.insert(id).inserted { stack.append(contentsOf: children[id] ?? []) }
        }
        return result
    }

    /// Direct children of `parentId` (nil = top level), in display order.
    public static func childFolders(_ folders: [WorkspaceFolder], _ parentId: String?) -> [WorkspaceFolder] {
        folders.filter { $0.parentId == parentId }.stableSorted { a, b in
            a.sortOrder != b.sortOrder ? a.sortOrder - b.sortOrder : compareText(a.name, b.name)
        }
    }

    public struct FolderCounts: Sendable, Hashable {
        public let workspaces, subfolders: Int
        public init(workspaces: Int, subfolders: Int) { self.workspaces = workspaces; self.subfolders = subfolders }
    }

    /// Active workspaces anywhere under a folder, and subfolders directly inside it.
    public static func folderCounts(_ folders: [WorkspaceFolder], workspaces: [Workspace], folderId: String) -> FolderCounts {
        let subtree = descendantIds(folders, folderId)
        return FolderCounts(workspaces: workspaces.filter { $0.archivedAt == nil && $0.folderId.map(subtree.contains) == true }.count,
                            subfolders: folders.filter { $0.parentId == folderId }.count)
    }

    /// The nearest colour set on `folderId` or any folder above it.
    public static func resolveFolderAccent(_ folders: [WorkspaceFolder], _ folderId: String?) -> String? {
        folderPath(folders, folderId).reversed().first { isAccent($0.color) }?.color
    }
    /// The workspace's colour, else its nearest coloured folder, else teal.
    public static func resolveAccent(_ workspace: Workspace, folders: [WorkspaceFolder]) -> String {
        if let color = workspace.color, isAccent(color) { return color }
        return resolveFolderAccent(folders, workspace.folderId) ?? defaultAccent
    }

    public struct MoveTarget: Sendable, Hashable {
        public var id: String?
        public var label: String
        public var depth: Int
        public init(id: String?, label: String, depth: Int) { self.id = id; self.label = label; self.depth = depth }
    }

    /// Everywhere something can move to: the top level, then each folder depth-first. A moving folder
    /// and everything beneath it are left out.
    public static func moveTargets(_ folders: [WorkspaceFolder], moving: String? = nil) -> [MoveTarget] {
        let excluded = moving.map { descendantIds(folders, $0) } ?? []
        var targets = [MoveTarget(id: nil, label: "Top level", depth: 0)]
        var seen: Set<String> = []
        func visit(_ parent: String?, _ depth: Int) {
            for folder in childFolders(folders, parent) where !excluded.contains(folder.id) && seen.insert(folder.id).inserted {
                targets.append(MoveTarget(id: folder.id, label: folder.name, depth: depth))
                visit(folder.id, depth + 1)
            }
        }
        visit(nil, 1)
        return targets
    }

    // MARK: Tags

    private static let maxTagLength = 40
    // "#" only counts at the start or after whitespace, so a URL fragment isn't a tag.
    private static let hashtag = JSRegex(#"(^|\s)#([\p{L}\p{N}_\-]+)"#)

    /// User input as a stored tag, or nil when nothing usable is left.
    public static func normalizeTag(_ raw: String) -> String? {
        var tag = JSRegex("^#+").replacingFirst(raw.jsTrimmed, with: "").lowercased()
        tag = JSRegex(#"\s+"#).replacingAll(tag, with: "-")
        tag = JSRegex(#"[^\p{L}\p{N}_\-]"#).replacingAll(tag, with: "")
        tag = JSRegex("^-+|-+$").replacingAll(tag, with: "").jsSlice(0, maxTagLength)
        // "#1" and "#2024" read as numbering.
        return tag.isEmpty || JSRegex(#"^\p{N}+$"#).test(tag) ? nil : tag
    }

    /// Unique inline #hashtags, in first-seen order.
    public static func extractHashtags(_ text: String) -> [String] {
        mergeTags(hashtag.all(text).compactMap { $0[2].flatMap(normalizeTag) }, [])
    }
    /// Concatenated and de-duplicated; first occurrence wins.
    public static func mergeTags(_ a: [String], _ b: [String]) -> [String] {
        var seen: Set<String> = []
        return (a + b).filter { seen.insert($0).inserted }
    }
    /// Every distinct tag across notes, most used first, ties alphabetical.
    public static func tagSuggestions(_ notes: [WorkspaceNote]) -> [String] {
        var counts: [String: Int] = [:], order: [String] = []
        for tag in notes.flatMap(\.tags) {
            if counts[tag] == nil { order.append(tag) }
            counts[tag, default: 0] += 1
        }
        return order.stableSorted { a, b in counts[a] != counts[b] ? counts[b]! - counts[a]! : compareText(a, b) }
    }

    // MARK: Kinds

    public struct Kind: Sendable, Hashable, Identifiable {
        /// The stored value.
        public let id: String
        public let label, symbol, accent: String
        public init(id: String, label: String, symbol: String, accent: String) {
            self.id = id; self.label = label; self.symbol = symbol; self.accent = accent
        }
    }
    /// In display order.
    public static let sourceKinds = [
        Kind(id: "paper", label: "Paper", symbol: "newspaper", accent: "pink"),
        Kind(id: "data", label: "Data", symbol: "cylinder.split.1x2", accent: "blue"),
        Kind(id: "doc", label: "Doc", symbol: "doc.text", accent: "orange"),
        Kind(id: "other", label: "Link", symbol: "link", accent: "neutral"),
    ]
    public static let noteKinds = [
        Kind(id: "realization", label: "Realization", symbol: "lightbulb", accent: "teal"),
        Kind(id: "discarded", label: "Discarded Source", symbol: "nosign", accent: "crimson"),
        Kind(id: "argument", label: "Argument Angle", symbol: "bolt", accent: "amber"),
        Kind(id: "meeting", label: "Meeting Note", symbol: "person.2", accent: "purple"),
        Kind(id: "note", label: "Note", symbol: "note.text", accent: "neutral"),
    ]
    public static func sourceKind(_ id: String) -> Kind { sourceKinds.first { $0.id == id } ?? sourceKinds[3] }
    public static func noteKind(_ id: String) -> Kind { noteKinds.first { $0.id == id } ?? noteKinds[4] }

    private static let paperHosts = ["doi.org", "nature.com", "science.org", "sciencedirect.com", "springer.com", "wiley.com",
                                     "tandfonline.com", "jstor.org", "arxiv.org", "pubmed.ncbi.nlm.nih.gov", "researchgate.net",
                                     "cambridge.org", "oup.com"]
    private static let dataExtensions = [".csv", ".tsv", ".xlsx", ".xls", ".json", ".geojson", ".shp", ".zip"]
    private static let docExtensions = [".pdf", ".doc", ".docx", ".ppt", ".pptx", ".odt"]

    /// Best guess at a source's kind from its URL; always correctable.
    public static func detectLinkKind(_ url: String) -> String {
        guard let parsed = URLComponents(string: url.jsTrimmed), let scheme = parsed.scheme?.lowercased() else { return "other" }
        var host = (parsed.host ?? "").lowercased()
        if (scheme == "http" || scheme == "https"), host.isEmpty { return "other" }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        let path = parsed.percentEncodedPath.lowercased()
        if paperHosts.contains(where: { host == $0 || host.hasSuffix(".\($0)") }) { return "paper" }
        if docExtensions.contains(where: path.hasSuffix) { return "doc" }
        if dataExtensions.contains(where: path.hasSuffix) { return "data" }
        if host.hasPrefix("data.") || host.contains("data.gov") { return "data" }
        if host.contains("docs.google.com") || host.contains("sharepoint.com") { return "doc" }
        return "other"
    }
}

import Foundation

// Module workspaces (lib/lectures/module-workspace.ts) and the focus timer's limits (lib/timer/validate.ts).

extension WorkspaceLogic {
    /// A module workspace starts with only what lecture prep needs.
    public static let moduleWorkspaceHidden = ["stats", "readings", "log", "time"]

    /// "geog 1081" → "GEOG1081"; nil when it isn't a module code.
    public static func normalizeModuleCode(_ raw: String) -> String? {
        let code = JSRegex(#"\s+"#).replacingAll(raw, with: "").uppercased()
        return JSRegex(#"^[A-Z]{4}\d{4}$"#).test(code) ? code : nil
    }
    public static func isModuleWorkspace(_ workspace: Workspace) -> Bool { workspace.moduleCode?.isEmpty == false }

    public static let timerLabelMax = 200
    public static let timerNoteMax = 2000
    public static let timerClients = ["web", "mac", "shortcut", "phone"]
}

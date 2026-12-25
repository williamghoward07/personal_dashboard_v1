import Foundation
public enum WorkspaceLogic {
    static func detectLinkKind(_ url: String) -> String { "other" }
    static func mergeTags(_ a: [String], _ b: [String]) -> [String] { a + b }
    static func extractHashtags(_ s: String) -> [String] { [] }
}

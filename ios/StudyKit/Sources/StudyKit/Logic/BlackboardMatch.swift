import Foundation

/// Lecture ↔ Blackboard matching (lib/blackboard/match.ts). Never looks at or changes prep state.
public enum BlackboardMatch {
    /// Timetable or title session type → one comparable word ("Online Workshop" → workshop).
    public static func normaliseSessionType(_ type: String?) -> String? {
        guard let type, !type.isEmpty else { return nil }
        var t = JSRegex(#"\s+"#).replacingAll(type.jsTrimmed.lowercased(), with: " ")
        if t.isEmpty { return nil }
        t = JSRegex("^online ").replacingFirst(t, with: "")
        if JSRegex("^field ?(?:work|trips?|class(?:es)?)$").test(t) { return "fieldwork" }
        if t == "exam" || t == "exams" { return "test" }
        if t == "lect" || t == "lec" { return "lecture" }
        if JSRegex("^(?:lecture|tutorial|seminar|workshop|practical|test)s$").test(t) { return t.jsSlice(0, -1) }
        return t
    }
}

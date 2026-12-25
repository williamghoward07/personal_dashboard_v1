import Foundation

// Small helpers shared by the ports of the web logic.

extension Sequence {
    /// JavaScript's `sort`: a comparator returning <0, 0 or >0, and ties keep their order.
    func stableSorted(_ compare: (Element, Element) -> Int) -> [Element] {
        enumerated().sorted {
            let c = compare($0.element, $1.element)
            return c == 0 ? $0.offset < $1.offset : c < 0
        }.map(\.element)
    }
}

func compare<T: Comparable>(_ a: T, _ b: T) -> Int { a < b ? -1 : a > b ? 1 : 0 }

/// `localeCompare` for text the user reads.
func compareText(_ a: String, _ b: String) -> Int { a.localizedStandardCompare(b).rawValue }

/// JavaScript's `Math.round`: halves go up, also below zero.
func jsRound(_ x: Double) -> Int { Int((x + 0.5).rounded(.down)) }

/// JavaScript's `encodeURIComponent`.
func encodeURIComponent(_ s: String) -> String {
    let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
}

/// English date words as the site's `en-GB` formatting writes them ("Sept", not "Sep"),
/// spelled out so they never depend on the device's locale data.
enum EnglishDate {
    static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    static let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September",
                         "October", "November", "December"]

    static func parts(_ key: String) -> (year: Int, month: Int, day: Int, weekday: Int)? {
        guard LondonDay.isKey(key) else { return nil }
        let p = key.split(separator: "-").compactMap { Int($0) }
        return (p[0], p[1], p[2], LondonDay.isoWeekday(key))
    }
    static func weekday(_ isoWeekday: Int) -> String { weekdays[isoWeekday - 1] }
    static func shortWeekday(_ isoWeekday: Int) -> String { String(weekdays[isoWeekday - 1].prefix(3)) }
    static func month(_ m: Int) -> String { months[m - 1] }
    /// "Jan" … "Sep", as the web's own month tables spell them.
    static func abbrev(_ m: Int) -> String { String(months[m - 1].prefix(3)) }
    /// "Jan" … "Sept", as `Intl` with `month: 'short'` spells them.
    static func intlShort(_ m: Int) -> String { m == 9 ? "Sept" : abbrev(m) }
}

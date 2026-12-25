import Foundation

/// The parts of `user_settings` a phone uses, read tolerantly (lib/settings/schema.ts).
public enum SettingsLogic {
    public enum CalendarView: String, Sendable, Hashable, CaseIterable { case month, week, day, routines }

    /// The work list's last tab and filter.
    public struct WorkFilterSetting: Sendable, Hashable {
        public var tab: WorkLogic.Tab
        public var filter: WorkLogic.Filter
        public init(tab: WorkLogic.Tab = .upcoming, filter: WorkLogic.Filter = .init()) { self.tab = tab; self.filter = filter }

        /// The stored `work_filter` value.
        public var json: JSONValue {
            ["tab": .string(tab.rawValue),
             "categories": filter.categories.map { .array($0.map { .string($0.rawValue) }) } ?? "all",
             "modules": filter.modules.map { .array($0.map(JSONValue.string)) } ?? "all"]
        }
    }

    public struct Settings: Sendable, Hashable {
        public var hiddenNavItems, launcherLinkIds: [String]
        public var calendarView: CalendarView
        public var workFilter: WorkFilterSetting
        /// Monday of university week 1; nil = derive it from the timetable.
        public var weekOneStart: String?
        public init(hiddenNavItems: [String] = [], launcherLinkIds: [String] = [], calendarView: CalendarView = .week,
                    workFilter: WorkFilterSetting = .init(), weekOneStart: String? = nil) {
            self.hiddenNavItems = hiddenNavItems; self.launcherLinkIds = launcherLinkIds; self.calendarView = calendarView
            self.workFilter = workFilter; self.weekOneStart = weekOneStart
        }
    }

    public static func parseCalendarView(_ value: String?) -> CalendarView { value.flatMap(CalendarView.init) ?? .week }

    /// An unknown tab falls back to Upcoming, unknown categories are dropped (all unknown → all).
    public static func parseWorkFilter(_ raw: JSONValue?) -> WorkFilterSetting {
        var out = WorkFilterSetting()
        guard let value = raw, value.object != nil else { return out }
        if let tab = value["tab"].string.flatMap(WorkLogic.Tab.init) { out.tab = tab }
        if let list = value["categories"].array {
            var known: [WorkLogic.Category] = []
            for c in list.compactMap({ $0.string.flatMap(WorkLogic.Category.init) }) where !known.contains(c) { known.append(c) }
            if !known.isEmpty || list.isEmpty { out.filter.categories = known }
        }
        if let list = value["modules"].array {
            var codes: [String] = []
            for code in list.compactMap({ $0.string?.jsTrimmed }) where !code.isEmpty && !codes.contains(code) { codes.append(code) }
            out.filter.modules = codes
        }
        return out
    }

    /// A real date snapped to its Monday; anything else → nil.
    public static func parseWeekOneStart(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let key = String(raw.prefix(10))
        return WorkLogic.isDateKey(key) ? LondonDay.monday(of: key) : nil
    }

    /// Defaults when there is no row yet.
    public static func parse(_ row: UserSettingsRow?) -> Settings {
        guard let row else { return Settings() }
        return Settings(hiddenNavItems: row.hiddenNavItems, launcherLinkIds: row.launcherLinkIds,
                        calendarView: parseCalendarView(row.calendarView), workFilter: parseWorkFilter(row.workFilter),
                        weekOneStart: parseWeekOneStart(row.weekOneStart))
    }
}

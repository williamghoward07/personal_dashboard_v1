# iOS conventions (read before touching ios/)

**Commands.** One Xcode or Swift build at a time on this Mac. Always wrap builds like this, in one command:
`until mkdir /tmp/ios-ship-build.lock 2>/dev/null; do sleep 5; done; <build>; rc=$?; rmdir /tmp/ios-ship-build.lock; (exit $rc)`
- Kit tests: `swift test --package-path ios/StudyKit` (add `--filter Name` while working, the whole suite before you finish).
- App: `ios/build.sh` (simulator build) and `ios/build.sh test`. Derived data stays in `ios/build/`.

**StudyKit** (`ios/StudyKit`, Swift 6 mode, iOS 18 + macOS 15, no UI, no third-party packages) is copied into another app, Mem Pal, so its public API matters.
- Everything callers need is `public`, `Sendable`, value types, with a `public init`. Avoid the type names `Item`, `Part`, `Island`.
- `Models/Tables.swift` is generated from the LIVE schema (`Tests/StudyKitTests/Fixtures/schema.json`). The live schema wins over `lib/types.ts` and the migrations: `notes_documents` does not exist, `follow_ups` has `done` and not `completed_at`, `todos` has no `mstodo_checklist_item_id`. Never write a column that isn't in schema.json.
- Models: camelCase of the column (`due_date` → `dueDate`, `description` → `details`). Names that differ from the TypeScript: `DailyGoalHabit` → `Habit`, `DailyGoalHabitCompletion` → `HabitCompletion`, `Task` → `CourseworkTask`, `Module` → `EducationModule`, `Year` → `AcademicYear`, `TimeLog` → `TaskTimeLog`, `Transaction` → `MoneyTransaction`, `RoutineItem` → `RoutineStep`, `WorkspaceSession` → `WorkspaceVisit`, `Bb…` as is.
- Timestamps are ISO strings and days are "YYYY-MM-DD" strings, as in the TypeScript. Parse with `Instant.parse`, write with `Instant.string`, and use `LondonDay` (Core/Dates.swift) for all day maths. Never use `Calendar.current` or `TimeZone.current`.
- Logic lives in `Logic/`, one caseless `enum` namespace per feature (`HabitLogic.schedule(...)`), pure functions, `now` passed in. Port behaviour exactly, including sort order, wording and edge cases; the TypeScript is the reference. `localeCompare` → compare case-insensitively with `localizedStandardCompare` only where the text is user-visible, plain `<` for ISO strings and ids.
- Port the cases of every matching `*.test.ts` to Swift Testing (`import Testing`, `@Test`, `#expect`) in `Tests/StudyKitTests/`. Port cases, not mocks of React hooks. If a ported test fails, fix the Swift, never the expectation.
- Regexes: use `/…/` literals or `try! Regex(…)`; a Regex is not Sendable, so build it inside the function or as a computed property.

**Rules that never bend.** Nothing AI-drafted is written before the user confirms. `tasks` and `education_tasks` stay separate. No dead tables (`habits`, `habit_logs`, `rugby_sessions`, `bible_daily_verses`). Bible: references only, no scripture text, no AI. This repo is PUBLIC: invented fixtures only, no personal data, no keys except the publishable one.

**Style.** Short files that read well, comments only for the why, no speculative options. British English in user-facing text. Do not edit files outside your assignment, and do not commit: the lead commits.

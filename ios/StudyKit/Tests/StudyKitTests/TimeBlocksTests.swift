import Testing
@testable import StudyKit

private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
private typealias I = TimeBlocks.Interval
private func item(_ id: String) -> TimeBlocks.Candidate { .init(id: id, source: .todo, title: id) }
private func busy(_ start: Int, _ end: Int) -> TimeBlocks.Busy { .init(id: "\(start)", title: "b", startMinutes: start, endMinutes: end) }

struct TimeBlocksTests {
    @Test func candidates() {
        let r = TimeBlocks.candidates(todos: [Todo(id: "t1", title: "Write essay")],
                                      educationTasks: [EducationTask(id: "e1", title: "Problem set 3")])
        #expect(r == [.init(id: "t1", source: .todo, title: "Write essay"),
                      .init(id: "e1", source: .educationTask, title: "Problem set 3")])
        #expect(TimeBlocks.candidates(todos: [], educationTasks: []).isEmpty)
    }
    @Test func gaps() {
        let window = I(startMinutes: 420, endMinutes: 1380)
        func free(_ b: [TimeBlocks.Busy]) -> [I] { TimeBlocks.freeGaps(in: window, busy: b) }
        #expect(free([]) == [window])
        #expect(free([busy(600, 660)]) == [I(startMinutes: 420, endMinutes: 600), I(startMinutes: 660, endMinutes: 1380)])
        #expect(free([busy(600, 660), busy(650, 700), busy(700, 720)])
                == [I(startMinutes: 420, endMinutes: 600), I(startMinutes: 720, endMinutes: 1380)])
        #expect(free([busy(0, 500)]) == [I(startMinutes: 500, endMinutes: 1380)])
        #expect(free([busy(0, 100)]) == [window])
        #expect(free([busy(0, 2000)]).isEmpty)
    }
    @Test func placement() {
        var r = TimeBlocks.place([item("a"), item("b")], into: [I(startMinutes: 0, endMinutes: 100)], durationMinutes: 30)
        #expect(r.unplaced.isEmpty)
        #expect(r.placed == [.init(candidate: item("a"), startMinutes: 0, endMinutes: 30, gapEndMinutes: 100),
                             .init(candidate: item("b"), startMinutes: 30, endMinutes: 60, gapEndMinutes: 100)])
        r = TimeBlocks.place([item("a"), item("b")],
                             into: [I(startMinutes: 0, endMinutes: 40), I(startMinutes: 100, endMinutes: 200)], durationMinutes: 30)
        #expect(r.placed.map(\.startMinutes) == [0, 100] && r.placed.map(\.gapEndMinutes) == [40, 200])
        r = TimeBlocks.place([item("a"), item("b"), item("c")], into: [I(startMinutes: 0, endMinutes: 20)], durationMinutes: 30)
        #expect(r.placed.isEmpty && r.unplaced.map(\.id) == ["a", "b", "c"])
        r = TimeBlocks.place([item("a"), item("b")], into: [I(startMinutes: 0, endMinutes: 50)], durationMinutes: 30)
        #expect(r.placed.map(\.candidate.id) == ["a"] && r.unplaced.map(\.id) == ["b"])
    }
    private func plan(_ seed: UInt64) -> TimeBlocks.Placement {
        var rng = Seeded(state: seed)
        return TimeBlocks.plan(window: I(startMinutes: 0, endMinutes: 100), busy: [busy(40, 100)],
                               candidates: [item("a"), item("b"), item("c")], durationMinutes: 20, using: &rng)
    }
    @Test func planning() {
        let r = plan(1)
        #expect(r.placed.count == 2 && r.unplaced.count == 1)
        #expect(r.placed.allSatisfy { $0.endMinutes <= 40 })
        #expect(plan(7) == plan(7))
        var rng = Seeded(state: 3)
        #expect(TimeBlocks.shuffle(Array(0..<20), using: &rng).sorted() == Array(0..<20))
        #expect(TimeBlocks.shuffle([Int](), using: &rng).isEmpty)
    }
    @Test func times() {
        #expect(TimeBlocks.parseHHmm("07:30") == 450)
        #expect(TimeBlocks.parseHHmm("") == nil)
        #expect(TimeBlocks.formatHHmm(450) == "07:30")
        #expect(TimeBlocks.formatHHmm(1470) == "00:30")
        #expect(TimeBlocks.resolveWindow(wake: "07:00", bedtime: "23:00") == I(startMinutes: 420, endMinutes: 1380))
        #expect(TimeBlocks.resolveWindow(wake: "07:00", bedtime: "00:30") == I(startMinutes: 420, endMinutes: 1470))
        #expect(TimeBlocks.resolveWindow(wake: "07:00", bedtime: "07:00") == I(startMinutes: 420, endMinutes: 1860))
        for (m, day, time) in [(1439, 0, "23:59"), (1440, 1, "00:00"), (1470, 1, "00:30")] {
            let r = TimeBlocks.splitDayOffset(m)
            #expect(r.dayOffset == day && r.time == time)
        }
    }
}

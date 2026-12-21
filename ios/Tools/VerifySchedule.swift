// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/PlanSchedule.swift Tools/VerifySchedule.swift -o /tmp/check-schedule && /tmp/check-schedule
import Foundation

@main
struct VerifySchedule {
    static func main() throws {
        let originalZone = NSTimeZone.default
        defer { NSTimeZone.default = originalZone }
        let definitions = try loadSplits()
        let pushPullLegs = definitions.first { $0.id == "ppl" }!
        let five = definitions.first { $0.id == "five" }!
        precondition(pushPullLegs.days.count == 3 && five.days.count == 5)
        for zone in ["Asia/Shanghai", "America/New_York", "Europe/London"] {
            NSTimeZone.default = TimeZone(identifier: zone)!
            precondition(Civil.calendar.timeZone.identifier == zone)
            checkDays()
            if zone == "America/New_York" {
                for (month, date, hours) in [(3, 8, 23), (11, 1, 25)] {
                    let d = day(2026, month, date)
                    precondition(Civil.date(d).timeIntervalSince(Civil.date(d - 1)) == Double(hours * 3_600))
                    let p = plan(pushPullLegs, start: d - 1)
                    precondition(p.agenda(d - 1)?.title == "推 A")
                    precondition(p.agenda(d)?.title == "拉 A")
                    precondition(p.agenda(d + 1)?.title == "腿 A")
                    precondition(p.agenda(d + 2) == .rest)
                }
            }
            checkFixed(pushPullLegs)
            checkRolling(five)
            checkSequence(pushPullLegs)
            try checkRescheduling(five)
            print("Schedule OK · \(zone) · civil days, fixed, rolling, custom, A/B, changes, locks, undo")
        }
    }

    static func loadSplits() throws -> [SplitDefinition] {
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let path = source.appendingPathComponent("../../content/splits.json").standardizedFileURL
        return try JSONDecoder().decode([SplitDefinition].self, from: Data(contentsOf: path))
    }

    static func day(_ y: Int, _ m: Int, _ d: Int) -> Int {
        let instant = Civil.calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
        return Civil.day(instant)
    }

    static func checkDays() {
        precondition(day(2001, 1, 1) == 0)
        precondition(Civil.weekday(-1) == 6 && Civil.monday(-1) == -7)
        precondition(day(2027, 1, 1) - day(2026, 12, 31) == 1)
        precondition(day(2024, 3, 1) - day(2024, 2, 28) == 2)
        precondition(Civil.month(day(2026, 12, 31), offset: 1) == day(2027, 1, 1))
        precondition(Civil.month(day(2027, 1, 1), offset: -1) == day(2026, 12, 1))
        let cal = Civil.calendar
        for d in day(2024, 1, 1)...day(2027, 1, 7) {
            let noon = Civil.date(d)
            let midnight = cal.startOfDay(for: noon)
            let last = cal.startOfDay(for: Civil.date(d + 1)).addingTimeInterval(-1)
            precondition(cal.component(.hour, from: noon) == 12)
            precondition(Civil.day(midnight) == d && Civil.day(noon) == d && Civil.day(last) == d)
            precondition((cal.component(.weekday, from: noon) + 5) % 7 == Civil.weekday(d))
            precondition(Civil.weekday(Civil.monday(d)) == 0 && Civil.monday(d) + Civil.weekday(d) == d)
        }
    }

    static func plan(_ split: SplitDefinition, start: Int) -> CoachPlan {
        let days = split.days.map { part in
            RoutineDay(name: part.name, a: part.a.map { PlannedMove(exerciseID: $0) },
                       b: part.b.map { PlannedMove(exerciseID: $0) })
        }
        return CoachPlan(name: split.name, splitID: split.id, start: start, weeks: 4,
                         alternate: true, days: days)
    }

    static func checkFixed(_ split: SplitDefinition) {
        let monday = day(2026, 12, 28)
        precondition(Civil.weekday(monday) == 0)
        var p = plan(split, start: monday)
        p.rhythm = .fixed
        p.weekdays = [0, 1, 3, 5]
        let expected = ["推 A", "拉 A", "休息日", "腿 A", "休息日", "推 B", "休息日",
                        "拉 B", "腿 B", "休息日", "推 A", "休息日", "拉 A", "休息日"]
        precondition((0..<14).compactMap { p.agenda(monday + $0)?.title } == expected)
        precondition(p.agenda(monday + 5)?.moves == p.days[0].b)
        precondition(p.last == monday + 27 && p.agenda(monday - 1) == nil && p.agenda(monday + 28) == nil)
        // Start midweek on each possible weekday. The first actual training day is always A1.
        for offset in 0..<7 {
            p.start = monday + offset
            var completed = 0
            for d in p.start...p.last! {
                if p.weekdays.contains(Civil.weekday(d)) {
                    let routine = p.days[completed % 3]
                    let moves = (completed % 6 < 3) ? routine.a : routine.b
                    precondition(p.agenda(d)?.moves == moves)
                    completed += 1
                } else { precondition(p.agenda(d) == .rest) }
            }
            precondition(completed == 16)
        }
        p.weekdays = []
        precondition(p.issue != nil)
    }

    static func checkRolling(_ split: SplitDefinition) {
        var p = plan(split, start: day(2026, 12, 30))
        p.on = 5
        p.off = 2
        let expected = ["胸 A", "背 A", "肩 A", "手臂 A", "腿 A", "休息日", "休息日",
                        "胸 B", "背 B", "肩 B", "手臂 B", "腿 B", "休息日", "休息日", "胸 A"]
        precondition((0..<15).compactMap { p.agenda(p.start + $0)?.title } == expected)
        p.weeks = 0
        precondition(p.last == nil && p.agenda(p.start + 70_000)?.moves == p.days[0].a)
        for (on, off) in [(1, 1), (2, 1), (3, 1), (5, 2), (4, 0)] {
            p.on = on
            p.off = off
            var d = p.start
            var seen = 0
            for _ in 0..<12 {
                for _ in 0..<on {
                    let expected = p.days[seen % 5].moves(seen % 10 >= 5)
                    precondition(p.agenda(d)?.moves == expected)
                    d += 1
                    seen += 1
                }
                for _ in 0..<off {
                    precondition(p.agenda(d) == .rest)
                    d += 1
                }
            }
        }
    }

    static func checkSequence(_ split: SplitDefinition) {
        var p = plan(split, start: day(2024, 2, 27))
        p.rhythm = .sequence
        let rest = RoutineDay(name: "休", rest: true)
        p.days = [rest, p.days[2], p.days[0], rest.duplicate(), p.days[1]]
        let expected = ["休息日", "腿 A", "推 A", "休息日", "拉 A",
                        "休息日", "腿 B", "推 B", "休息日", "拉 B", "休息日", "腿 A"]
        precondition((0..<12).compactMap { p.agenda(p.start + $0)?.title } == expected)
        precondition(p.issue == nil)
        p.days[1].b = []
        precondition(p.issue != nil)
        p.alternate = false
        precondition(p.issue == nil && p.agenda(p.start + 6)?.title == "腿")
        p.days = [rest]
        precondition(p.issue != nil && p.agenda(p.start) == nil)
    }

    static func checkRescheduling(_ split: SplitDefinition) throws {
        let start = day(2026, 12, 25)
        var p = plan(split, start: start)
        let initial = p
        var expected = (start...p.last!).map { p.agenda($0)! }
        var snapshots: [[Agenda]] = [expected]
        let locked: Set<Int> = [start + 3, start + 4, start + 12]
        let changes = [
            Adjustment(operation: .insert, day: start + 1, locked: locked, label: "顺延"),
            Adjustment(operation: .override, day: start + 2,
                       slots: [start + 2: Agenda(title: "已跳过", kind: .skipped)], label: "跳过"),
            Adjustment(operation: .swap, day: start + 2, target: start + 8, label: "互换"),
            Adjustment(operation: .override, day: start + 5,
                       slots: [start + 5: Agenda(title: "单日", moves: [PlannedMove(exerciseID: "plank")])],
                       label: "仅调整当天"),
            Adjustment(operation: .insert, day: start + 6, locked: locked, label: "再次顺延"),
            Adjustment(operation: .insert, day: start + 29, locked: locked, label: "末日顺延")
        ]
        // Independent reference: physically move the slots in order, skipping locked dates.
        for change in changes {
            let i = change.day - start
            switch change.operation {
            case .insert:
                var carry = Agenda.rest
                for j in i..<expected.count where !change.locked.contains(start + j) {
                    swap(&carry, &expected[j])
                }
                expected.append(carry)
            case .override:
                expected[i] = change.slots[change.day]!
            case .swap:
                expected.swapAt(i, change.target! - start)
            }
            p.changes.append(change)
            snapshots.append(expected)
            precondition(p.last == start + expected.count - 1 && p.agenda(p.last! + 1) == nil)
            precondition((start...p.last!).map { p.agenda($0)! } == expected)
            precondition(locked.allSatisfy { p.agenda($0) == initial.agenda($0) })
        }
        let saved = try JSONEncoder().encode(p)
        let decoded = try JSONDecoder().decode(CoachPlan.self, from: saved)
        precondition(decoded == p)
        let copy = decoded.copy(starting: start + 100)
        precondition(copy.id != p.id && copy.changes.isEmpty && copy.agenda(copy.start) == initial.agenda(start))
        p = decoded
        while !p.changes.isEmpty {
            p.changes.removeLast()
            snapshots.removeLast()
            precondition((start...p.last!).map { p.agenda($0)! } == snapshots.last!)
        }
        precondition(p == initial)
    }
}

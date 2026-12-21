import Foundation

/// Civil-day identifiers keep weekday recurrences intact across travel and DST.
enum Civil {
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        return cal
    }

    static func day(_ date: Date) -> Int {
        let cal = calendar
        let epoch = cal.date(from: DateComponents(year: 2001, month: 1, day: 1))!
        return cal.dateComponents([.day], from: epoch, to: cal.startOfDay(for: date)).day!
    }

    static func date(_ day: Int) -> Date {
        let cal = calendar
        let noon = cal.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: 12))!
        return cal.date(byAdding: .day, value: day, to: noon)!
    }

    static var today: Int { day(.now) }
    static let labels = ["一","二","三","四","五","六","日"]
    static func weekday(_ day: Int) -> Int { (day % 7 + 7) % 7 }
    static func monday(_ day: Int) -> Int { day - weekday(day) }

    static func month(_ day: Int, offset: Int = 0) -> Int {
        let cal = calendar
        let first = cal.date(from: cal.dateComponents([.year,.month], from: date(day)))!
        return self.day(cal.date(byAdding: .month, value: offset, to: first)!)
    }

    static func label(_ day: Int, year: Bool = false) -> String {
        let d = calendar.dateComponents([.year,.month,.day], from: date(day))
        return (year ? "\(d.year!)年" : "") + "\(d.month!)月\(d.day!)日"
    }
}

struct SplitDefinition: Decodable, Identifiable {
    struct Part: Decodable {
        let name: String
        let regions: [String]
        let a, b: [String]
    }
    let id, name, summary: String
    let days: [Part]
}

struct PlannedMove: Identifiable, Codable, Equatable {
    var id = UUID()
    var exerciseID: String
    var sets = 3
    var reps = 10
    var weight = 0.0
    var rest = 90
    var kind = "常规"
    var alternateID: String?
    var dose: String { "\(sets) 组 × \(reps) " + (exerciseID == "plank" ? "秒" : "次") }
}

struct RoutineDay: Identifiable, Equatable, Codable {
    var id = UUID()
    var name: String
    var rest = false
    var a: [PlannedMove] = []
    var b: [PlannedMove] = []
    func moves(_ second: Bool) -> [PlannedMove] { second ? b : a }
    func duplicate() -> Self {
        var copy = self
        copy.id = UUID()
        return copy
    }
}

struct Agenda: Equatable, Codable {
    enum Kind: String, Codable { case training, rest, skipped }
    var title: String
    var moves: [PlannedMove] = []
    var kind = Kind.training
    static let rest = Agenda(title: "休息日", kind: .rest)
    var training: Bool { kind == .training }
}

struct Adjustment: Equatable, Codable {
    enum Operation: String, Codable { case insert, swap, override }
    var operation: Operation
    var day: Int
    var target: Int?
    var slots: [Int:Agenda] = [:]
    var locked: Set<Int> = []
    var label: String
}

struct CoachPlan: Identifiable, Codable, Equatable {
    enum Rhythm: String, CaseIterable, Codable {
        case fixed = "固定每周", rolling = "练休循环", sequence = "自定日序"
    }
    var id = UUID()
    var name: String
    var splitID: String
    var goal = "增肌"
    var minutes = 60
    var start = Civil.today
    var weeks = 8
    var rhythm = Rhythm.rolling
    var weekdays: Set<Int> = [0,2,4]
    var on = 3
    var off = 1
    var alternate = false
    var days: [RoutineDay]
    var changes: [Adjustment] = []

    var last: Int? {
        guard weeks > 0 else { return nil }
        var end = start + (7 * weeks) - 1
        for change in changes where change.operation == .insert {
            repeat { end += 1 } while change.locked.contains(end)
        }
        return end
    }
    var trainingDays: [RoutineDay] { days.filter { !$0.rest } }
    var cadence: String {
        switch rhythm {
        case .fixed: return "每周" + weekdays.sorted().map { Civil.labels[$0] }.joined(separator:"、")
        case .rolling: return off == 0 ? "连续训练" : "练 \(on) 休 \(off)"
        case .sequence: return "\(days.count) 天循环"
        }
    }
    var descriptor: String {
        [cadence, weeks == 0 ? "长期" : "\(weeks) 周", alternate ? "A/B 轮换" : nil].compactMap { $0 }.joined(separator: " · ")
    }
    var issue: String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "请填写计划名称" }
        if rhythm == .fixed && weekdays.isEmpty { return "请至少选择一个训练日" }
        if trainingDays.isEmpty { return "请添加至少一个训练日" }
        for day in trainingDays {
            if day.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return "请填写训练日名称" }
            if day.a.isEmpty { return "请为「\(day.name)」添加动作" }
            if alternate && day.b.isEmpty { return "请为「\(day.name) B」添加动作" }
        }
        return nil
    }

    /// Map back through explicit changes in reverse order. Unbounded plans
    /// have no materialized end date, and rest slots do not advance A/B.
    func agenda(_ date: Int) -> Agenda? {
        guard date >= start, date <= (last ?? .max) else { return nil }
        var cursor = date
        for change in changes.reversed() {
            switch change.operation {
            case .override:
                if let slot = change.slots[cursor] { return slot }
            case .swap:
                guard let target = change.target else { continue }
                if cursor == change.day { cursor = target }
                else if cursor == target { cursor = change.day }
            case .insert:
                if cursor < change.day || change.locked.contains(cursor) { continue }
                if cursor == change.day { return .rest }
                repeat { cursor -= 1 } while change.locked.contains(cursor)
            }
        }
        let delta = cursor - start
        let list = trainingDays
        guard delta >= 0, !list.isEmpty, weeks == 0 || delta < weeks*7 else { return nil }
        let count: Int
        switch rhythm {
        case .fixed:
            guard weekdays.contains(Civil.weekday(cursor)) else { return .rest }
            count = delta / 7 * weekdays.count + (0..<(delta % 7)).filter {
                weekdays.contains(Civil.weekday(start + $0))
            }.count
        case .rolling:
            let stride = max(1,on+off)
            guard delta % stride < on else { return .rest }
            count = delta / stride * on + delta % stride
        case .sequence:
            let index = delta % days.count
            guard !days[index].rest else { return .rest }
            count = delta / days.count * list.count + days.prefix(index).filter { !$0.rest }.count
        }
        let day = list[count % list.count]
        let second = alternate && (count / list.count) % 2 == 1
        return Agenda(title: day.name + (alternate ? (second ? " B" : " A") : ""), moves: day.moves(second))
    }

    func copy(starting date: Int) -> Self {
        var other = self
        other.id = UUID()
        other.start = date
        other.name += " 副本"
        other.changes = []
        return other
    }

    func samePattern(as p: Self) -> Bool {
        start == p.start && weeks == p.weeks && rhythm == p.rhythm && weekdays == p.weekdays
            && on == p.on && off == p.off && alternate == p.alternate && days.map(\.rest) == p.days.map(\.rest)
    }
}

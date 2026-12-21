import Foundation

/// The log owns its sets. Later changes to a plan never mutate a saved session.
struct TrainingSet: Codable, Identifiable, Equatable {
    static let kinds = ["常规", "热身", "递减", "超级组"]
    var id = UUID()
    var weight: Double
    var reps: Int
    var kind: String
    var rpe: Double?
    var rir: Int?
    var completedAt: Date?
    var completed: Bool { completedAt != nil }

    var effort: String? {
        if let rpe { return "RPE " + trainingNumber(rpe) }
        if let rir { return "RIR \(rir)" }
        return nil
    }

    func display(timed: Bool) -> String {
        if timed { return "\(reps) 秒" }
        return weight > 0 ? "\(trainingNumber(weight)) × \(reps)" : "\(reps) 次"
    }

    func copyForNextSet() -> Self {
        TrainingSet(weight: weight, reps: reps, kind: kind)
    }
}

struct TrainingMove: Codable, Identifiable, Equatable {
    var id = UUID()
    var exerciseID: String
    var sets: [TrainingSet]
    var restSeconds: Int
    var alternateID: String?
    // Partial replacements retain their position in a superset.
    var originalID: UUID?
    var slot: UUID { originalID ?? id }
    var timed: Bool { exerciseID == "plank" }
    var completedCount: Int { sets.filter(\.completed).count }
    var pending: Int? { sets.firstIndex(where: { !$0.completed }) }

    init(exerciseID: String, sets: Int, reps: Int, weight: Double, restSeconds: Int,
         kind: String = "常规", alternateID: String? = nil) {
        self.exerciseID = exerciseID
        self.alternateID = alternateID
        self.restSeconds = min(3_600, max(0, restSeconds))
        self.sets = (0..<max(1, sets)).map { _ in
            TrainingSet(weight: max(0, weight), reps: max(1, reps),
                        kind: TrainingSet.kinds.contains(kind) ? kind : "常规")
        }
    }

    init(_ move: PlannedMove, history: [TrainingSession]) {
        self.init(exerciseID: move.exerciseID, sets: move.sets, reps: move.reps, weight: move.weight,
                  restSeconds: move.rest, kind: move.kind, alternateID: move.alternateID)
        if move.weight == 0 && !timed { suggestLoad(from: history) }
    }

    mutating func suggestLoad(from history: [TrainingSession]) {
        let prior = TrainingSession.lastSets(of: exerciseID, in: history)
        guard !prior.isEmpty else { return }
        for i in sets.indices where !sets[i].completed && !timed {
            if let previous = previousSet(at:i,from:prior) {
                sets[i].weight = previous.weight
            }
        }
    }

    func previousSet(at i: Int, from prior: [TrainingSet]) -> TrainingSet? {
        guard sets.indices.contains(i) else { return nil }
        let similar = prior.filter { $0.kind == sets[i].kind }
        if sets[i].kind == "热身" && similar.isEmpty { return nil }
        let candidates = similar.isEmpty ? prior.filter { $0.kind != "热身" } : similar
        let ordinal = sets[..<i].filter { $0.kind == sets[i].kind }.count
        return candidates.dropFirst(ordinal).first ?? candidates.last
    }
}

struct TrainingSession: Codable, Identifiable, Equatable {
    let id: UUID
    let planID: UUID?
    let scheduledDate: Date
    private let plannedDay: Int?
    private var savedDay: Int?
    private var savedMinute: Int?
    var scheduleDay: Int { plannedDay ?? Civil.day(scheduledDate) }
    var logDay: Int { savedDay ?? Civil.day(finishedAt ?? startedAt) }
    var logLabel: String {
        let minute = savedMinute ?? Self.minute(finishedAt ?? startedAt)
        return Civil.label(logDay,year:true) + String(format:"  %02d:%02d",minute/60,minute%60)
    }
    private static func minute(_ date: Date) -> Int {
        let c = Civil.calendar.dateComponents([.hour,.minute],from:date)
        return (c.hour ?? 0)*60 + (c.minute ?? 0)
    }
    let title: String
    let startedAt: Date
    let originalMoves: [PlannedMove]
    var moves: [TrainingMove]
    var finishedAt: Date?
    var notes = ""
    var selectedID: UUID?
    var restUntil: Date?
    private(set) var pausedAt: Date?
    private var pausedSeconds: TimeInterval = 0
    private var restSourceID: UUID?

    init(planID: UUID?, scheduledDate: Date, title: String, moves: [PlannedMove],
         history: [TrainingSession], now: Date = .now) {
        id = UUID()
        self.planID = planID
        self.scheduledDate = scheduledDate
        self.plannedDay = Civil.day(scheduledDate)
        self.title = title
        self.startedAt = now
        self.originalMoves = moves
        self.moves = moves.map { TrainingMove($0, history: history) }
        self.selectedID = self.moves.first?.id
    }

    static func lastSets(of exerciseID: String, in history: [TrainingSession]) -> [TrainingSet] {
        history.compactMap { session -> (Date, [TrainingSet])? in
            guard let date = session.finishedAt else { return nil }
            let sets = session.moves.filter { $0.exerciseID == exerciseID }.flatMap(\.sets).filter(\.completed)
            return sets.isEmpty ? nil : (date, sets)
        }.max(by: { $0.0 < $1.0 })?.1 ?? []
    }

    var completedCount: Int { moves.reduce(0) { $0 + $1.completedCount } }
    var totalCount: Int { moves.reduce(0) { $0 + $1.sets.count } }
    var volume: Double {
        moves.filter { !$0.timed }.flatMap(\.sets).filter(\.completed).reduce(0.0) {
            $0 + $1.weight * Double($1.reps)
        }
    }
    var elapsed: TimeInterval { elapsed(at: .now) }
    var paused: Bool { pausedAt != nil }
    var selectedIndex: Int? {
        moves.firstIndex(where: { $0.id == selectedID }) ?? moves.indices.first
    }
    var complete: Bool { completedCount > 0 && completedCount == totalCount }

    func elapsed(at now: Date) -> TimeInterval {
        max(0, (pausedAt ?? finishedAt ?? now).timeIntervalSince(startedAt) - pausedSeconds)
    }

    mutating func pause(at now: Date = .now) {
        guard !paused, finishedAt == nil else { return }
        pausedAt = now
    }

    mutating func resume(at now: Date = .now) {
        guard let pausedAt, finishedAt == nil else { return }
        pausedSeconds += max(0, now.timeIntervalSince(pausedAt))
        self.pausedAt = nil
    }

    mutating func end(at now: Date = .now) {
        guard finishedAt == nil, completedCount > 0 else { return }
        resume(at: now)
        finishedAt = now
        savedDay = Civil.day(now)
        savedMinute = Self.minute(now)
        clearRest()
    }

    mutating func clearRest() {
        restUntil = nil
        restSourceID = nil
    }

    mutating func adjustRest(by seconds: Int, now: Date = .now) {
        guard let restUntil, restUntil > now else { return }
        let next = restUntil.addingTimeInterval(TimeInterval(seconds))
        if next > now { self.restUntil = next } else { clearRest() }
    }

    /// Super sets form non-overlapping adjacent pairs, even if both moves are tagged.
    func pair(for index: Int) -> Int? {
        guard moves.indices.contains(index) else { return nil }
        var seen: Set<UUID> = []
        let slots = moves.map(\.slot).filter { seen.insert($0).inserted }
        let linked = Set(moves.filter { $0.sets.contains { $0.kind == "超级组" } }.map(\.slot))
        var i = 0
        while i + 1 < slots.count {
            if linked.contains(slots[i]) {
                if moves[index].slot == slots[i] || moves[index].slot == slots[i + 1] {
                    let other = moves[index].slot == slots[i] ? slots[i + 1] : slots[i]
                    return moves.indices.first { moves[$0].slot == other && moves[$0].pending != nil }
                        ?? moves.indices.last { moves[$0].slot == other }
                }
                i += 2
            } else { i += 1 }
        }
        return nil
    }

    private func rounds(at index: Int) -> Int {
        moves.filter { $0.slot == moves[index].slot }.reduce(0) { $0 + $1.completedCount }
    }

    mutating func editSet(moveID: UUID, setID: UUID, value: TrainingSet?, copyDose: Bool) {
        guard finishedAt == nil, let i = moves.firstIndex(where: { $0.id == moveID }),
              let j = moves[i].sets.firstIndex(where: { $0.id == setID }) else { return }
        guard let value else {
            if !moves[i].sets[j].completed, moves[i].sets.count > 1 {
                moves[i].sets.remove(at: j)
                if complete { clearRest() }
            }
            return
        }
        moves[i].sets[j] = value
        if copyDose {
            for row in (j+1)..<moves[i].sets.count {
                guard !moves[i].sets[row].completed, moves[i].sets[row].kind == value.kind else { continue }
                moves[i].sets[row].weight = value.weight
                moves[i].sets[row].reps = value.reps
            }
        }
    }

    mutating func toggleSet(at index: Int, set: Int, now: Date = .now) {
        guard finishedAt == nil, !paused, moves.indices.contains(index),
              moves[index].sets.indices.contains(set) else { return }
        if moves[index].sets[set].completed {
            moves[index].sets[set].completedAt = nil
            selectedID = moves[index].id
            if restSourceID == moves[index].sets[set].id { clearRest() }
            return
        }
        moves[index].sets[set].completedAt = now
        clearRest()
        if complete { return }
        let current = moves[index]
        let partner = pair(for: index)
        if let partner, moves[partner].pending != nil, rounds(at: partner) < rounds(at: index) {
            selectedID = moves[partner].id
            return
        }
        if let partner, moves[partner].pending != nil, partner < index {
            selectedID = moves[partner].id
        } else if let next = current.pending {
            selectedID = current.id
            if current.sets[next].kind == "递减" { return }
        } else {
            let remaining = moves.indices.filter { moves[$0].pending != nil }
            if let next = remaining.first(where: { $0 > index }) ?? remaining.first {
                selectedID = moves[next].id
            }
        }
        if current.restSeconds > 0 {
            restUntil = now.addingTimeInterval(TimeInterval(current.restSeconds))
            restSourceID = current.sets[set].id
        }
    }

    mutating func add(_ exerciseID: String, history: [TrainingSession]) {
        guard finishedAt == nil else { return }
        var move = TrainingMove(exerciseID: exerciseID, sets: 3, reps: exerciseID == "plank" ? 30 : 10,
                                weight: 0, restSeconds: 90)
        move.suggestLoad(from: history)
        selectedID = move.id
        moves.append(move)
    }

    /// A substitution carries over the count of remaining sets, never the load of another exercise.
    mutating func substitute(_ exerciseID: String, at index: Int, history: [TrainingSession]) {
        guard finishedAt == nil, moves.indices.contains(index) else { return }
        let old = moves[index]
        let remaining = old.sets.filter { !$0.completed }
        guard old.exerciseID != exerciseID, !remaining.isEmpty else { return }
        var next = TrainingMove(exerciseID: exerciseID, sets: 1, reps: 1, weight: 0,
                                restSeconds: old.restSeconds, alternateID: old.exerciseID)
        next.originalID = old.slot
        next.sets = remaining.map {
            TrainingSet(weight: 0, reps: old.timed == next.timed ? $0.reps : (next.timed ? 30 : 10),
                        kind: $0.kind)
        }
        next.suggestLoad(from: history)
        selectedID = next.id
        if remaining.count == old.sets.count {
            moves[index] = next
        } else {
            moves[index].sets.removeAll { !$0.completed }
            moves.insert(next, at: index + 1)
        }
    }
}

func trainingNumber(_ value: Double) -> String {
    value.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
}

func trainingTime(_ seconds: TimeInterval) -> String {
    let value = Int(max(0, seconds))
    if value >= 3_600 {
        return String(format: "%d:%02d:%02d", value / 3_600, value / 60 % 60, value % 60)
    }
    return String(format: "%02d:%02d", value / 60, value % 60)
}

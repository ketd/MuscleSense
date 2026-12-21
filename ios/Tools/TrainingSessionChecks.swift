// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/{PlanSchedule,TrainingSession}.swift Tools/TrainingSessionChecks.swift -o /tmp/check-session && /tmp/check-session
import Foundation

@main
struct TrainingSessionChecks {
    static let start = Date(timeIntervalSinceReferenceDate: 86_390)
    static func time(_ offset: Int) -> Date { start.addingTimeInterval(Double(offset)) }

    static func session(_ moves: [PlannedMove], history: [TrainingSession] = []) -> TrainingSession {
        TrainingSession(planID: moves.isEmpty ? nil : UUID(), scheduledDate: Civil.date(Civil.day(start)),
                        title: "校验", moves: moves, history: history, now: start)
    }

    static func restored(_ value: TrainingSession) throws -> TrainingSession {
        let data = try JSONEncoder().encode(value)
        let copy = try JSONDecoder().decode(TrainingSession.self, from: data)
        precondition(copy == value)
        return copy
    }

    static func main() throws {
        var free = session([])
        free.end(at: time(1))
        precondition(!free.complete && free.finishedAt == nil && free.selectedIndex == nil)
        free.add("plank", history: [])
        precondition(free.moves[0].timed && free.moves[0].sets[0].reps == 30)
        free.toggleSet(at: 0, set: 0, now: time(5))
        precondition(free.restUntil == time(95))
        free.adjustRest(by: 15, now: time(12))
        free = try restored(free)
        precondition(free.restUntil == time(110))
        free.adjustRest(by: -15, now: time(15))
        free.pause(at: time(20))
        free.pause(at: time(30))
        free.toggleSet(at: 0, set: 1, now: time(33))
        free = try restored(free)
        precondition(free.elapsed(at: time(60)) == 20 && free.completedCount == 1 && free.restUntil == time(95))
        free.resume(at: time(65))
        free.toggleSet(at: 0, set: 0, now: time(70))
        precondition(free.completedCount == 0 && free.restUntil == nil && free.elapsed(at: time(70)) == 25)
        free.toggleSet(at: 0, set: 1, now: time(75))
        free.adjustRest(by: -15, now: time(155))
        precondition(free.restUntil == nil)
        free.pause(at: time(160))
        free.end(at: time(200))
        precondition(free.finishedAt == time(200) && !free.paused && free.elapsed == 115 && free.volume == 0)

        let press = PlannedMove(exerciseID: "flat-press", sets: 4, reps: 8, weight: 30,
                                rest: 60, alternateID: "incline-press")
        var log = session([press])
        let move = log.moves[0]
        log.moves[0].sets[2].kind = "递减"
        log.toggleSet(at: 0, set: 3, now: time(10))
        var first = move.sets[0]
        first.weight = 32.5
        first.reps = 9
        first.rpe = 7.5
        log.editSet(moveID: move.id, setID: first.id, value: first, copyDose: true)
        precondition(log.moves[0].sets.map(\.weight) == [32.5, 32.5, 30, 30])
        precondition(log.moves[0].sets.map(\.reps) == [9, 9, 8, 8])
        precondition(log.moves[0].sets[1].effort == nil)
        log.toggleSet(at: 0, set: 0, now: time(20))
        log.editSet(moveID: move.id, setID: first.id, value: nil, copyDose: false)
        precondition(log.completedCount == 2 && log.totalCount == 4 && log.restUntil == time(80))
        log.moves[0].sets[1].rir = 2
        log.toggleSet(at: 0, set: 1, now: time(45))
        precondition(log.restUntil == nil && log.moves[0].sets[1].effort == "RIR 2")
        log.notes = "离线保存"
        log.end(at: time(100))
        log = try restored(log)
        precondition(log.volume == 825 && !log.complete && log.completedCount == 3)
        precondition(log.originalMoves == [press] && log.moves[0].sets[0].rpe == 7.5)
        let snapshot = log
        log.end(at: time(101))
        log.toggleSet(at: 0, set: 0, now: time(102))
        log.add("plank", history: [])
        log.substitute("plank", at: 0, history: [])
        precondition(log == snapshot)

        let noLoad = PlannedMove(exerciseID: press.exerciseID, sets: 4)
        var earlier = session([noLoad])
        earlier.moves[0].sets[0].weight = 5
        earlier.toggleSet(at: 0, set: 0, now: time(1))
        earlier.end(at: time(5))
        let history = [earlier, free, log]
        let prepared = session([noLoad, press, PlannedMove(exerciseID: press.exerciseID, kind: "热身")], history: history)
        precondition(prepared.moves[0].sets.map(\.weight) == [32.5, 32.5, 30, 30])
        precondition(prepared.moves[0].sets.allSatisfy { $0.reps == 10 && !$0.completed && $0.effort == nil })
        precondition(prepared.moves[1].sets[0].weight == 30 && prepared.moves[2].sets[0].weight == 0)
        precondition(TrainingSession.lastSets(of: press.exerciseID, in: history).count == 3)

        var swapped = session([press])
        swapped.toggleSet(at: 0, set: 0, now: time(10))
        swapped.substitute("plank", at: 0, history: history)
        swapped = try restored(swapped)
        precondition(swapped.selectedIndex == 1 && swapped.completedCount == 1 && swapped.totalCount == 4)
        precondition(swapped.moves[0].sets.count == 1 && swapped.volume == 240 && swapped.originalMoves == [press])
        precondition(swapped.moves[1].sets.allSatisfy { $0.reps == 30 && $0.weight == 0 })
        swapped.substitute(press.exerciseID, at: 1, history: history)
        precondition(swapped.moves.count == 2 && swapped.moves[1].sets[0].weight == 32.5)
        precondition(swapped.moves[1].sets[0].reps == 10)

        let pairA = PlannedMove(exerciseID: "flat-press", sets: 2, kind: "超级组")
        let pairB = PlannedMove(exerciseID: "plank", sets: 2, rest: 45)
        var paired = session([pairA, pairB])
        precondition(paired.pair(for: 0) == 1 && paired.pair(for: 1) == 0)
        paired.toggleSet(at: 0, set: 0, now: time(10))
        precondition(paired.selectedIndex == 1 && paired.restUntil == nil)
        paired.toggleSet(at: 1, set: 0, now: time(20))
        precondition(paired.selectedIndex == 0 && paired.restUntil == time(65))
        paired.substitute("incline-press", at: 0, history: [])
        paired = try restored(paired)
        precondition(paired.pair(for: 1) == 2 && paired.pair(for: 2) == 1)
        paired.toggleSet(at: 1, set: 0, now: time(80))
        precondition(paired.selectedIndex == 2 && paired.restUntil == nil)
        paired.toggleSet(at: 2, set: 1, now: time(100))
        precondition(paired.complete && paired.restUntil == nil)
        let zone = NSTimeZone.default
        defer { NSTimeZone.default = zone }
        NSTimeZone.default = TimeZone(identifier:"America/New_York")!
        let noon = Civil.date(9496)
        var traveling = TrainingSession(planID:UUID(),scheduledDate:noon,title:"跨区",moves:[press],history:[],now:noon)
        traveling.toggleSet(at:0,set:0,now:noon)
        traveling.end(at:noon)
        NSTimeZone.default = TimeZone(identifier:"Asia/Shanghai")!
        traveling = try restored(traveling)
        precondition(traveling.scheduleDay == 9496 && traveling.logDay == 9496)
        var previous = [first,first]
        previous[0].kind = "热身"
        previous[0].weight = 10
        precondition(move.previousSet(at:0,from:previous)?.weight == first.weight)
        print("TrainingSession OK · persistence, timers, effort, load, volume, replacement, supersets, drop sets")
    }
}

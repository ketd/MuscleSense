// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/{Exercise,PlanSchedule,TrainingSession,CoachStore}.swift Tools/CoachStoreChecks.swift -o /tmp/check-store && /tmp/check-store
import Foundation

@main
struct CoachStoreChecks {
    @MainActor static func main() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:dir) }
        let target = dir.appending(path:"plan.json")
        let base = URL(filePath:FileManager.default.currentDirectoryPath).deletingLastPathComponent().appending(path:"content")
        let exercises = try JSONDecoder().decode([Exercise].self,from:Data(contentsOf:base.appending(path:"exercises.json")))
        let recipes = try JSONDecoder().decode([SplitDefinition].self,from:Data(contentsOf:base.appending(path:"splits.json")))
        var prefs = TrainingProfile()
        let today = Civil.today
        var p = CoachPlan(name:"三分化",splitID:"ppl",start:today,alternate:true,days:[])
        for split in recipes where !split.days.isEmpty {
            p.generate(split,profile:prefs,exercises:exercises)
            precondition(p.issue == nil && p.days.allSatisfy { $0.a.count == 5 && $0.b.count == 5 })
            prefs.excluded = ["flat-press","plank"]
            prefs.limited = true
            p.generate(split,profile:prefs,exercises:exercises)
            for move in p.days.flatMap({ $0.a+$0.b }) {
                precondition(exercises.contains { $0.id == move.exerciseID && prefs.allows($0) })
            }
            prefs = TrainingProfile()
        }
        let recipe = recipes.first { $0.id == "ppl" }!
        p.generate(recipe,profile:prefs,exercises:exercises)
        let first = CoachStore(url:target)
        precondition(first.save(p))
        first.launch(day:today)
        var session = first.activeSession!
        session.toggleSet(at:0,set:0)
        first.activeSession = session
        first.adjust(Adjustment(operation:.insert,day:today,label:"禁止移动已开始的训练"))
        precondition(first.active?.changes.isEmpty == true)
        let reopened = CoachStore(url:target)
        precondition(reopened.activeSession == session)
        session.end()

        // Simulate an unavailable backing directory while completing a session.
        let backup = dir.appendingPathExtension("backup")
        try FileManager.default.moveItem(at:dir,to:backup)
        try Data().write(to:dir)
        precondition(!reopened.finishSession(session))
        precondition(reopened.activeSession != nil && reopened.history.isEmpty && reopened.storageWarning != nil)
        try FileManager.default.removeItem(at:dir)
        try FileManager.default.moveItem(at:backup,to:dir)
        precondition(reopened.finishSession(session) && !reopened.finishSession(session))
        precondition(reopened.storageWarning == nil)
        p.days[0].a.removeFirst()
        precondition(reopened.save(p))
        precondition(reopened.agenda(today)?.moves == session.originalMoves)
        reopened.adjust(Adjustment(operation:.insert,day:today+1,label:"顺延"))
        precondition(reopened.agenda(today+1)?.kind == .rest)
        reopened.undo()
        precondition(reopened.agenda(today+1) == p.agenda(today+1))
        let another = p.copy(starting:today)
        precondition(reopened.save(another) && reopened.plans.count == 2)
        reopened.adjust(Adjustment(operation:.swap,day:today,target:today+1,label:"互换"))
        reopened.launch(day:today+1)
        reopened.undo()
        precondition(reopened.active?.changes.count == 1 && reopened.error != nil)
        reopened.activeSession = nil
        reopened.undo()
        precondition(reopened.active?.changes.isEmpty == true)
        reopened.remove(p.id)
        let final = CoachStore(url:target)
        precondition(final.active?.id == another.id && final.history == [session] && final.activeSession == nil)
        let invalid = Data("invalid-data".utf8)
        try invalid.write(to:target)
        let failed = CoachStore(url:target)
        precondition(!failed.save(p))
        let unchanged = try Data(contentsOf:target)
        precondition(unchanged == invalid)
        print("CoachStore OK · preferences, session recovery, disk failure, locks, plans, history, corruption")
    }
}

// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/{Exercise,PlanSchedule,TrainingSession,CoachStore,BodyData,BodyStore}.swift Tools/BodyStoreChecks.swift -o /tmp/body-store && /tmp/body-store
import Foundation

@main
struct BodyStoreChecks {
    @MainActor static func main() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? fm.removeItem(at:dir) }
        let metrics = URL(filePath:fm.currentDirectoryPath).deletingLastPathComponent().appending(path:"content/metrics.json")
        let store = BodyStore(directory:dir,dictionary:metrics)
        precondition(store.metrics.count == 78 && store.records.isEmpty)
        // An old 0.7 profile has no birthday, targets or activity.
        var profile = try JSONDecoder().decode(TrainingProfile.self,from:JSONEncoder().encode(TrainingProfile()))
        precondition(profile.birthday == nil && profile.goalWeight == nil && profile.infoError == nil)
        profile.gender = "男"; profile.height = "180"; profile.birthday = "1994-03-02"; profile.activity = "1.5"
        let snapshot = profile.bodyInputs(on:"2024-03-01")
        precondition(snapshot.age == 29)
        var row = BodyRecord(date:"2024-03-01",source:"体测中心",note:"报告",values:[
            "weight":81,"fatPct":20,"waist":90,"hip":100,"tScore":-0.3,"zScore":0,"自定义:项目A[分]":42
        ],inputs:snapshot)
        let derived = row.calculated
        precondition(derived["rmr"] == 1795 && derived["tdee"] == 2692.5)
        precondition(derived["bmi"] == 25 && derived["whtr"] == 0.5 && derived["whr"] == 0.9)
        precondition(derived["fatMass"] == 16.2 && derived["ffm"] == 64.8)
        let example = BodyFile(data:Data("attachment".utf8),ext:"pdf")
        try store.save(row,fileData:example)
        let link = store.file(store.records.first!.attachment)!
        let original = try Data(contentsOf:link)
        precondition(original == example.data && store.file("../../other.pdf") == nil)
        profile.height = "160"
        let reopened = BodyStore(directory:dir,dictionary:metrics)
        precondition(reopened.records.first!.calculated == derived)
        var second = row
        second.values["weight"] = 79
        second.values["bmi"] = 22
        second.id = UUID()
        precondition(second.calculated["bmi"] == nil && second.reading("bmi") == 22)
        let added = try reopened.insert([row,second,second])
        precondition(added == 1 && reopened.records.count == 2)
        precondition(reopened.latest("weight")?.values["weight"] == 79)
        row.source = "改名"
        do { _ = try reopened.insert([row]);preconditionFailure() } catch {}
        second.values["weight"] = .nan
        do { try reopened.save(second);preconditionFailure() } catch {}
        try reopened.remove(row.id)
        precondition(!fm.fileExists(atPath:link.path) && reopened.records.count == 1)
        var edited = reopened.records[0]
        edited.inputs?.age = 17
        precondition(edited.calculated["rmr"] == nil && edited.calculated["tdee"] == nil)
        try reopened.save(edited)
        let path = dir.appending(path:"measurements-v1.json")
        let bad = Data("corrupt".utf8)
        try bad.write(to:path)
        let failure = BodyStore(directory:dir,dictionary:metrics)
        precondition(failure.unavailable != nil)
        do { try failure.save(row);preconditionFailure() } catch {}
        let unchanged = try Data(contentsOf:path)
        precondition(unchanged == bad)
        print("BodyStore OK · snapshots, same-day imports, corruption, overrides, attachments, bounds")
    }
}

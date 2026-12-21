// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/{BodyData,HealthMapping}.swift Tools/HealthMappingChecks.swift -o /tmp/health-check && /tmp/health-check
import Foundation

@main
struct HealthMappingChecks {
    static func main() throws {
        let url = URL(filePath:FileManager.default.currentDirectoryPath)
            .deletingLastPathComponent().appending(path:"content/metrics.json")
        let metrics = try JSONDecoder().decode([BodyMetric].self,from:Data(contentsOf:url))
        let index = Dictionary(uniqueKeysWithValues:metrics.map { ($0.id,$0) })
        let stamp = ISO8601DateFormatter().date(from:"2026-01-02T02:03:04Z")!
        let tz = TimeZone(identifier:"America/New_York")!
        func sample(_ id:String,_ value:Double,_ source:String = "示例") -> HealthPoint {
            HealthPoint(date:stamp,zone:tz,origin:source,field:id,value:value)
        }
        let preview = HealthPreview.matching([sample("weight",75),sample("fatPct",19.6),
            sample("height",176,"示例B")],previous:[],metrics:index,today:"2026-01-02")
        precondition(preview.rows.count == 2 && preview.invalid == 0 && preview.duplicate == 0)
        precondition(preview.rows[0].date == "2026-01-01" && preview.rows[0].source.contains("示例"))
        precondition(preview.rows[0].values == ["weight":75,"fatPct":19.6])
        let partial = HealthPreview.matching([sample("weight",75.00000000001),sample("height",176),
            sample("weight",74),sample("weight",74,"其他"),sample("fatPct",101),sample("fatPct",0),
            sample("height",.nan)],previous:preview.rows,metrics:index,today:"2026-01-02")
        precondition(partial.rows.compactMap { $0.values["weight"] } == [74])
        precondition(partial.rows.compactMap { $0.values["fatPct"] } == [0])
        precondition(partial.duplicate == 3 && partial.invalid == 2)
        let future = HealthPreview.matching([sample("height",177)],previous:[],metrics:index,today:"2025-01-01")
        precondition(future.invalid == 1 && future.rows.isEmpty)
        let limited = HealthPreview.matching((1...501).map { sample("weight",Double($0)) },previous:[],metrics:index,today:"2026-01-02")
        precondition(limited.rows.count == 500 && limited.truncated)

        let id = UUID()
        let end = stamp.addingTimeInterval(120)
        let valid = HealthWorkout(id:id,start:stamp,end:end,active:100,count:3,now:end)!
        precondition(valid.active == 100 && valid.start == stamp && valid.end == end)
        precondition(valid.key == HealthWorkout(id:id,start:stamp,end:end,active:100,count:3,now:end)!.key)
        precondition(HealthWorkout(id:id,start:stamp,end:end,active:100,count:0,now:end) == nil)
        precondition(HealthWorkout(id:id,start:stamp,end:nil,active:100,count:3,now:end) == nil)
        precondition(HealthWorkout(id:id,start:stamp,end:end,active:121,count:3,now:end) == nil)
        precondition(HealthWorkout(id:id,start:stamp,end:end,active:100,count:3,now:stamp) == nil)
        print("HealthMapping OK · capture date, source, deduplication, partial grants, invalid values, limits and workout ID")
    }
}

import SwiftUI

private struct PersonalBest: Identifiable {
    var id:String
    var name:String
    var set:TrainingSet
    var day:Int
    var date:String
    var timed:Bool
    var ratio:Double?
    var estimate:Double?
}

struct TrainingProgress: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    @Environment(BodyStore.self) private var bodyStore
    @State private var month = false
    @State private var offset = 0
    @State private var muscleID: Int?

    private var period: Range<Int> {
        if month {
            return Civil.month(coach.today,offset:offset)..<Civil.month(coach.today,offset:offset+1)
        }
        let start = Civil.monday(coach.today)+7*offset
        return start..<(start+7)
    }

    private var sessions:[TrainingSession] { coach.history.filter { period.contains($0.logDay) } }
    private var regions:[(String,Int)] {
        var counts:[String:Int] = [:]
        for s in sessions {
            for m in s.moves {
                guard let e = library.exercises.first(where:{ $0.id == m.exerciseID }) else { continue }
                let work = m.sets.filter { $0.completed && $0.kind != "热身" }.count
                if work>0 { counts[e.region,default:0] += work }
            }
        }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
    }
    private var muscleCounts:[Int:Int] {
        var result:[Int:Int] = [:]
        for session in sessions {
            for move in session.moves {
                guard let exercise = library.exercises.first(where:{ $0.id == move.exerciseID }) else { continue }
                let amount = move.sets.filter { $0.completed && $0.kind != "热身" }.count
                if amount > 0 {
                    for muscle in Set(exercise.primaryIds) { result[muscle,default:0] += amount }
                }
            }
        }
        return result
    }

    @ViewBuilder private var heatMap: some View {
        let counts = muscleCounts
        if !counts.isEmpty {
            Section {
                HStack {
                    if let muscle = library.muscles.first(where:{ $0.id == muscleID }) {
                        Text("\(muscle.name) · \(counts[muscle.id] ?? 0) 组").font(.subheadline.bold())
                    } else { Text("主练肌群分布").font(.headline) }
                    Spacer()
                    ModelPicker()
                }
                MuscleAtlas(trainingCounts:counts) { muscleID = $0 }.frame(height:318)
            } footer: {
                Text("按每组的主练肌肉分别计数。橙红色表示组数达到本期最高项的一半或以上，金色表示其他已训练的肌肉。")
            }
        }
    }

    private var bests:[PersonalBest] {
        var best:[String:PersonalBest] = [:]
        for s in coach.history {
            let date = BodyDate.string(Civil.date(s.logDay))
            let weight = bodyStore.records.first { $0.date == date && $0.values["weight"] != nil }?.values["weight"]
            for move in s.moves {
                guard let exercise = library.exercises.first(where:{ $0.id == move.exerciseID }) else { continue }
                for row in move.sets where row.completed && row.kind != "热身" {
                    let prior = best[move.exerciseID]?.set
                    let higher = prior.map { row.weight > $0.weight || (row.weight == $0.weight && row.reps > $0.reps) } ?? true
                    guard higher else { continue }
                    let loaded = !move.timed && row.weight > 0 && !exercise.id.contains("assisted")
                    let ratio = loaded ? weight.flatMap { $0>0 ? row.weight/$0 : nil } : nil
                    let estimate = loaded && (2...10).contains(row.reps) && (row.rpe == 10 || row.rir == 0)
                        ? row.weight*(1+Double(row.reps)/30) : nil
                    best[move.exerciseID] = PersonalBest(id:move.exerciseID,name:exercise.name,set:row,day:s.logDay,
                        date:date,timed:move.timed,ratio:ratio,estimate:estimate)
                }
            }
        }
        return best.values.sorted { $0.date == $1.date ? $0.id < $1.id : $0.date > $1.date }
    }

    var body: some View {
        List {
            Section {
                Picker("统计周期",selection:$month) { Text("按周").tag(false); Text("按月").tag(true) }
                    .pickerStyle(.segmented).onChange(of:month) { _,_ in offset = 0 }
                HStack {
                    Button { offset -= 1 } label: { Image(systemName:"chevron.left") }
                    Spacer()
                    Text(Civil.label(period.lowerBound,year:true)+" – "+Civil.label(period.upperBound-1)).font(.subheadline.bold())
                    Spacer()
                    Button { offset += 1 } label: { Image(systemName:"chevron.right") }.disabled(offset >= 0)
                }.buttonStyle(.borderless)
                LabeledContent("训练天数",value:"\(Set(sessions.map(\.logDay)).count) 天 · \(sessions.count) 次")
                LabeledContent("训练总时长",value:trainingTime(sessions.reduce(0) { $0+$1.elapsed }))
                LabeledContent("完成组 / 训练中安排的组",value:"\(sessions.reduce(0) { $0+$1.completedCount }) / \(sessions.reduce(0) { $0+$1.totalCount })")
                LabeledContent("训练容量",value:bodyNumber(sessions.reduce(0) { $0+$1.volume },digits:1)+" kg·次")
                if let plan = coach.active {
                    let scheduled = period.filter { $0 <= coach.today && coach.agenda($0)?.training == true }
                    let done = scheduled.filter { coach.record($0,planID:plan.id)?.complete == true }.count
                    if !scheduled.isEmpty {
                        LabeledContent("到期课程完成率",value:"\(done*100/scheduled.count)% · \(done)/\(scheduled.count) 次")
                    }
                }
            } footer: { Text("完成率按当前计划中已到期且全部完成的训练日计算。容量为完成组的记录重量乘次数之和，不计计时动作。") }
            heatMap
            Section {
                let groups = regions
                if groups.isEmpty { Text("这段时间暂无已完成的正式组").foregroundStyle(Color.muted) }
                ForEach(groups,id:\.0) { item in
                    HStack {
                        Text(item.0).frame(width:52,alignment:.leading)
                        ProgressView(value:Double(item.1),total:Double(groups.first?.1 ?? 1)).tint(Color.muscle)
                        Text("\(item.1) 组").monospacedDigit().frame(width:66,alignment:.trailing)
                    }
                }
            } header: { Text("各部位训练量") }
            footer: { Text("每组只归入动作的主练部位，热身组不计入。") }
            Section {
                let list = bests
                if list.isEmpty { Text("保存训练后在这里查看最佳表现。").foregroundStyle(Color.muted) }
                ForEach(list) { best in
                    VStack(alignment:.leading,spacing:6) {
                        LabeledContent(best.name,value:best.set.display(timed:best.timed)).font(.headline)
                        Text(best.date).font(.caption).foregroundStyle(Color.muted)
                        if let ratio = best.ratio { Text("记录负重 / 当日体重  \(bodyNumber(ratio,digits:2)) 倍").font(.subheadline) }
                        if let estimate = best.estimate { Text("估算 1RM  \(bodyNumber(estimate,digits:1)) kg").font(.subheadline) }
                    }
                }
            } header: { Text("个人纪录 · 全部时间") }
            footer: { Text("按非热身组的最高记录重量、同重量最高次数排序。自重与计时动作按次数或秒数。仅对标记 RPE 10 或 RIR 0 的 2 至 10 次负重纪录用 Epley 公式估算 1RM。器械和动作之间不宜直接比较。") }
        }.navigationTitle("训练进步").navigationBarTitleDisplayMode(.inline)
    }
}

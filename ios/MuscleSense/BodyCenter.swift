import SwiftUI
import Charts
import QuickLook

private let highlights = ["weight","fatPct","muscle"]

struct BodyOverview: View {
    @Environment(BodyStore.self) private var store
    var body: some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Image(systemName:"waveform.path.ecg").foregroundStyle(Color.muscle)
                Text("身体数据").font(.headline)
                Spacer()
                Text(store.records.isEmpty ? "记录与导入" : "\(store.records.count) 份记录").font(.footnote)
                Image(systemName:"chevron.right").font(.caption.bold())
            }
            if store.records.isEmpty {
                Text("跟踪体重、围度和体成分，也可导入体测表格或保存报告原件。")
                    .font(.subheadline).foregroundStyle(Color.white.opacity(0.82)).lineSpacing(4)
            } else {
                BodyLatest()
            }
        }.padding(18).frame(maxWidth:.infinity,alignment:.leading)
            .foregroundStyle(.white).background(Color.ink,in:RoundedRectangle(cornerRadius:22))
    }
}

struct BodyLatest: View {
    @Environment(BodyStore.self) private var store
    var body: some View {
        let keys = (highlights + store.allMetrics.map(\.id).filter { !highlights.contains($0) })
            .filter { store.latest($0) != nil }
        HStack(alignment:.top,spacing:8) {
            ForEach(Array(keys.prefix(3)),id:\.self) { key in
                if let m = store.metric(key), let row = store.latest(key),let v = row.values[key] {
                    VStack(alignment:.leading,spacing:6) {
                        Text(m.name).font(.caption).opacity(0.8)
                        HStack(alignment:.firstTextBaseline,spacing:3) {
                            Text(bodyNumber(v)).font(.system(size:24,weight:.bold,design:.rounded))
                            Text(m.suffix).font(.caption)
                        }.lineLimit(1).minimumScaleFactor(0.55)
                        Text(row.date).font(.caption2.monospacedDigit()).opacity(0.72)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }
        }
    }
}

struct CoachBodySummary: View {
    @Environment(BodyStore.self) private var store
    @Environment(CoachStore.self) private var coach
    var body: some View {
        let latest = ["weight","fatPct","waist"].filter { store.latest($0) != nil }
        if !latest.isEmpty {
            NavigationLink { BodyCenter() } label: {
                VStack(alignment:.leading,spacing:10) {
                    HStack {
                        Label("最近测量",systemImage:"waveform.path.ecg").font(.headline)
                        Spacer()
                        Image(systemName:"chevron.right").font(.caption)
                    }
                    ForEach(latest,id:\.self) { key in
                        if let m = store.metric(key),let row = store.latest(key),let value = row.values[key] {
                            let goal = key == "weight" ? coach.profile.goalWeight : key == "fatPct" ? coach.profile.goalFat : nil
                            HStack {
                                Text(m.name)
                                Text(bodyNumber(value)+m.suffix).bold()
                                Spacer()
                                if let goal, !goal.isEmpty { Text("目标 "+goal+m.suffix).foregroundStyle(Color.muscle) }
                                else { Text(row.date).foregroundStyle(Color.muted) }
                            }.font(.subheadline)
                        }
                    }
                }.coachPanel()
            }.buttonStyle(.plain)
        }
    }
}

struct BodyCenter: View {
    @Environment(BodyStore.self) private var store
    @Environment(CoachStore.self) private var coach
    @State private var draft: BodyRecord?
    @State private var importing = false
    @State private var notice: String?
    @State private var historySearch = ""

    var body: some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:16) {
                if let issue = store.unavailable { Text(issue).foregroundStyle(.red) }
                if store.records.isEmpty,let w = bodyValue(coach.profile.weight),w>0 {
                    let data = BodyRecord(date:BodyDate.today,source:"训练档案",note:"",values:["weight":w],inputs:coach.profile.bodyInputs(on:BodyDate.today))
                    VStack(alignment:.leading,spacing:12) {
                        Text("档案体重  \(bodyNumber(w)) kg").font(.title3.bold())
                        ForEach(store.metrics.filter { data.calculated[$0.id] != nil }) { m in
                            if let value = data.calculated[m.id] {
                                LabeledContent(m.name,value:bodyNumber(value,digits:2)+" "+m.suffix).font(.subheadline)
                            }
                        }
                        Text("按当前档案推算，未写入测量历史。").font(.footnote).foregroundStyle(Color.muted)
                        Button("带入今日测量",systemImage:"arrow.down.doc") {
                            var draft = data
                            if let h = bodyValue(coach.profile.height) { draft.values["height"] = h }
                            draft.inputs = nil
                            self.draft = draft
                        }.disabled(store.unavailable != nil)
                    }.coachPanel()
                } else if store.records.isEmpty {
                    VStack(alignment:.leading,spacing:12) {
                        Image(systemName:"chart.xyaxis.line").font(.largeTitle).foregroundStyle(Color.muscle)
                        Text("记录第一次测量").font(.title2.bold())
                        Text("体重、围度、健身房体测或医院报告都能分次记录。只填有数据的项目即可。")
                            .font(.subheadline).lineSpacing(4).foregroundStyle(Color.muted)
                    }.coachPanel()
                }
                HStack(spacing:12) {
                    Button {
                        draft = BodyRecord(date:BodyDate.today,source:"手动测量",note:"",values:[:])
                    } label: { Label("记一次",systemImage:"plus").coachButton() }.accessibilityIdentifier("newReading")
                    Button { importing = true } label: {
                        Label("导入数据",systemImage:"square.and.arrow.down").coachButton(.ink)
                    }.accessibilityIdentifier("importBody")
                }.buttonStyle(.plain).disabled(store.unavailable != nil)
                if let notice {
                    HStack {
                        Label(notice,systemImage:"checkmark.circle.fill").foregroundStyle(.teal)
                        Spacer()
                        Button { self.notice = nil } label: { Image(systemName:"xmark") }
                    }.font(.subheadline)
                }
                if !store.records.isEmpty {
                    BodyTrends()
                    HStack {
                        Text("测量历史").font(.title3.bold())
                        Spacer()
                        Text("\(store.records.count) 份").font(.subheadline).foregroundStyle(Color.muted)
                    }
                    if store.records.count > 4 || !historySearch.isEmpty {
                        TextField("按日期、来源或备注查找",text:$historySearch).textFieldStyle(.roundedBorder)
                    }
                    ForEach(store.records.filter { row in
                        historySearch.isEmpty || [row.date,row.source,row.note].contains { $0.localizedStandardContains(historySearch) }
                    }) { row in
                        NavigationLink { BodyDetail(id:row.id) } label: {
                            BodyRecordLine(record:row).coachPanel()
                        }.buttonStyle(.plain).accessibilityIdentifier("bodyRecord")
                    }
                } else {
                    VStack(alignment:.leading,spacing:12) {
                        Label("从 3D 人体选围度",systemImage:"figure.arms.open").font(.headline)
                        Text("点「记一次」即可在模型上选择要测量的部位，左右两侧可以分别记录。").font(.subheadline).foregroundStyle(Color.muted)
                        Divider()
                        Label("保留报告原件",systemImage:"doc.richtext").font(.headline)
                        Text("记录时可附一份 PDF 或照片。表格、复制的报告文字可从「导入数据」预览。").font(.subheadline).foregroundStyle(Color.muted)
                    }.coachPanel()
                }
                Label("体测记录和原件仅存本机。删除应用前请另存，导出的表格不含附件。",systemImage:"lock")
                    .font(.footnote).foregroundStyle(Color.muted)
            }.padding(18)
        }.background(Color.paper).navigationTitle("身体数据").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.primaryAction) { BodyExport() }
            }
            .sheet(item:$draft) { BodyEditor(record:$0) }
            .sheet(isPresented:$importing) { BodyImportView { count in notice = "已导入 \(count) 份体测记录" } }
    }
}

struct BodyRecordLine: View {
    @Environment(BodyStore.self) private var store
    let record:BodyRecord
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text(record.date).font(.headline.monospacedDigit())
                if record.attachment != nil { Image(systemName:"paperclip").foregroundStyle(Color.muscle) }
                Spacer()
                Text(record.source).font(.subheadline).lineLimit(1).foregroundStyle(Color.muted)
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.muted)
            }
            Text(store.items(record).prefix(3).compactMap { m in
                record.values[m.id].map { m.name+" "+bodyNumber($0, digits:5)+m.suffix }
            }.joined(separator:"   ")).font(.subheadline).lineLimit(2).multilineTextAlignment(.leading)
            if record.values.count > 3 { Text("共 \(record.values.count) 项").font(.caption).foregroundStyle(Color.muted) }
        }
    }
}

private struct BodyTrends: View {
    @Environment(BodyStore.self) private var store
    @Environment(CoachStore.self) private var coach
    @State private var selection:String?
    @State private var span = 0
    @State private var origin:String?
    private var available:[BodyMetric] {
        let fields = Set(store.records.flatMap { row in Array(row.values.keys)+Array(row.calculated.keys) })
        return store.allMetrics.filter { fields.contains($0.id) }
    }
    private var key:String {
        if let selection,available.contains(where:{ $0.id == selection }) { return selection }
        let all = available.map(\.id)
        return highlights.first(where:all.contains) ?? all.first ?? "weight"
    }
    private var sources:[String] { Set(store.records.map(\.source)).sorted() }
    var body: some View {
        if let metric = store.metric(key) {
            let bound = span == 0 ? "" : BodyDate.string(BodyDate.calendar.date(byAdding:.day,value:1-span,to:Date.now)!)
            let filtered = store.records.filter {
                $0.date >= bound && (origin == nil || $0.source == origin) && $0.reading(metric.id) != nil
            }
            VStack(alignment:.leading,spacing:14) {
                HStack {
                    Menu {
                        ForEach(store.groups+["自定义"],id:\.self) { group in
                            let options = available.filter { $0.group == group }
                            if !options.isEmpty {
                                Section(group) {
                                    ForEach(options) { m in Button(m.name) { selection = m.id } }
                                }
                            }
                        }
                    } label: {
                        HStack { Text(metric.name).font(.headline); Image(systemName:"chevron.down").font(.caption.bold()) }
                    }.accessibilityIdentifier("trendMetric")
                    Spacer()
                    Menu {
                        Button("全部来源") { origin = nil }
                        ForEach(sources,id:\.self) { s in Button(s.isEmpty ? "未注明" : s) { origin = s } }
                    } label: { Label(origin ?? "全部来源",systemImage:"line.3.horizontal.decrease").font(.caption).lineLimit(1) }
                }
                Picker("显示范围",selection:$span) {
                    Text("30 天").tag(30); Text("90 天").tag(90); Text("全部").tag(0)
                }.pickerStyle(.segmented)
                if let newest = filtered.first,let v = newest.reading(metric.id) {
                    HStack(alignment:.firstTextBaseline) {
                        Text(bodyNumber(v,digits:5)).font(.system(size:32,weight:.bold,design:.rounded))
                        Text(metric.suffix).font(.subheadline)
                        Spacer()
                        if let initial = filtered.last?.reading(metric.id),filtered.count > 1 {
                            Text("较首条 " + (v > initial ? "+" : "") + bodyNumber(v-initial,digits:5))
                                .font(.subheadline).foregroundStyle(Color.muted)
                        }
                    }
                    Text(newest.date + (newest.values[metric.id] == nil ? " · 推算" : " · "+newest.source))
                        .font(.caption).foregroundStyle(Color.muted)
                    if filtered.count > 1 {
                        BodyChart(records:Array(filtered.reversed()),metric:metric)
                    } else {
                        Text("再记录一次即可对比变化").font(.subheadline).foregroundStyle(Color.muted)
                    }
                    let goal = key == "weight" ? coach.profile.goalWeight : key == "fatPct" ? coach.profile.goalFat : nil
                    if let goal,let target = bodyValue(goal) {
                        Text("目标 \(goal)\(metric.suffix)  ·  相差 \(bodyNumber(abs(v-target)))\(key == "fatPct" ? " 个百分点" : metric.suffix)")
                            .font(.subheadline.bold()).foregroundStyle(Color.muscle)
                    }
                    if filtered.contains(where:{ $0.values[key] == nil }) {
                        Text("空心点为推算结果。不同仪器或测量方法请分来源查看。").font(.caption).foregroundStyle(Color.muted)
                    }
                } else {
                    Text("所选时段或来源没有这项数据").font(.subheadline).foregroundStyle(Color.muted)
                }
            }.coachPanel().onChange(of:sources) { _,items in if let origin,!items.contains(origin) { self.origin = nil } }
        }
    }
}

private struct BodyChart: View {
    let records:[BodyRecord]
    let metric:BodyMetric
    var body:some View {
        Chart(records) { r in
            if let date = BodyDate.date(r.date), let reading = r.reading(metric.id) {
                LineMark(x:.value("日期",date),y:.value(metric.name,reading)).foregroundStyle(Color.muscle)
                PointMark(x:.value("日期",date),y:.value(metric.name,reading)).symbolSize(42).foregroundStyle(Color.muscle)
                if r.values[metric.id] == nil {
                    PointMark(x:.value("日期",date),y:.value(metric.name,reading)).symbolSize(15).foregroundStyle(.white)
                }
            }
        }
        .chartYScale(domain:.automatic(includesZero:false))
        .chartXScale(range:.plotDimension(padding:10))
        .chartXAxis {
            AxisMarks(values:.automatic(desiredCount:3)) { tick in
                if let date = tick.as(Date.self) {
                    AxisValueLabel {
                        Text(String(BodyDate.string(date).suffix(5))).font(.caption2.monospacedDigit())
                    }
                }
            }
        }
        .frame(height:155)
    }
}

struct BodyDetail: View {
    @Environment(BodyStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id:UUID
    @State private var editing:BodyRecord?
    @State private var deleting = false
    @State private var error:String?
    @State private var preview:URL?
    var body: some View {
        if let row = store.records.first(where:{ $0.id == id }) {
            List {
                Section {
                    LabeledContent("日期",value:row.date)
                    LabeledContent("来源",value:row.source)
                    if !row.note.isEmpty { Text(row.note) }
                    if let url = store.file(row.attachment) { Button("查看报告原件",systemImage:"doc.richtext") { preview = url } }
                }
                BodyValueRows(record:row)
                Button("删除此记录",role:.destructive) { deleting = true }
                if let error { Text(error).foregroundStyle(.red) }
            }.navigationTitle("测量详情").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.primaryAction) { Button("编辑") { editing = row }.accessibilityIdentifier("editReading") } }
                .sheet(item:$editing) { BodyEditor(record:$0) }
                .quickLookPreview($preview)
                .alert("删除这份记录和所附原件？",isPresented:$deleting) {
                    Button("删除",role:.destructive) {
                        do { try store.remove(id); dismiss() } catch { self.error = error.localizedDescription }
                    }
                    Button("取消",role:.cancel) {}
                }
        }
    }
}

struct BodyValueRows: View {
    @Environment(BodyStore.self) private var store
    let record:BodyRecord
    var body: some View {
        let items = store.items(record)
        ForEach(store.groups+["自定义"],id:\.self) { group in
            let matches = items.filter { $0.group == group }
            if !matches.isEmpty {
                Section(group) {
                    ForEach(matches) { metric in
                        if let v = record.values[metric.id] {
                            LabeledContent(metric.name,value:bodyNumber(v,digits:8)+" "+metric.suffix)
                        }
                    }
                }
            }
        }
        let estimates = record.calculated
        if !estimates.isEmpty {
            Section {
                ForEach(store.metrics.filter { estimates[$0.id] != nil }) { m in
                    LabeledContent(m.name,value:bodyNumber(estimates[m.id]!,digits:2)+" "+m.suffix)
                }
            } header: { Text("根据本次数据推算") }
            footer: {
                VStack(alignment:.leading,spacing:6) {
                    if record.values["height"] == nil,let h = record.inputs?.height { Text("沿用记录时的档案身高 \(bodyNumber(h)) cm。") }
                    if estimates["rmr"] != nil { Text("静息代谢按 Mifflin–St Jeor 公式估算，仅对 19 至 78 岁且资料齐全时显示。") }
                    if estimates["tdee"] != nil,let factor = record.inputs?.activity { Text("每日总消耗按静息代谢 × 活动系数 \(bodyNumber(factor)) 估算。") }
                    Text("推算仅供记录参考，不提供检验解读或诊断。")
                }
            }
        }
    }
}

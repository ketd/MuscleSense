import SwiftUI
import HealthKit

private enum HealthField: String, CaseIterable, Identifiable {
    case weight, height, fatPct
    var id: String { rawValue }
    var name: String {
        switch self {
        case .weight: "体重"
        case .height: "身高"
        case .fatPct: "体脂率"
        }
    }
    var identifier: HKQuantityTypeIdentifier {
        switch self {
        case .weight: .bodyMass
        case .height: .height
        case .fatPct: .bodyFatPercentage
        }
    }
    var type: HKQuantityType { HKQuantityType(identifier) }
    func value(_ quantity:HKQuantity) -> Double {
        switch self {
        case .weight: quantity.doubleValue(for:.gramUnit(with:.kilo))
        case .height: quantity.doubleValue(for:.meterUnit(with:.centi))
        // HKUnit.percent expresses 20% as 0.2. The app stores 20.
        case .fatPct: quantity.doubleValue(for:.percent()) * 100
        }
    }
}

private enum HealthBridgeError: Error {
    case notAllowed
}

private final class AppleHealthClient {
    private let store = HKHealthStore()

    func read(fields:Set<HealthField>,days:Int) async throws -> (samples:[HealthPoint],limited:Bool) {
        try await store.requestAuthorization(toShare:[],read:Set(fields.map { $0.type as HKObjectType }))
        let now = Date()
        let calendar = Calendar(identifier:.gregorian)
        let start = calendar.date(byAdding:.day,value:1-days,to:calendar.startOfDay(for:now))!
        let predicate = HKQuery.predicateForSamples(withStart:start,end:now,options:.strictStartDate)
        var samples:[HealthPoint] = []
        var limited = false
        for field in fields {
            try Task.checkCancellation()
            let query = HKSampleQueryDescriptor(predicates:[.quantitySample(type:field.type,predicate:predicate)],
                sortDescriptors:[SortDescriptor(\.startDate,order:.reverse)],limit:2001)
            let rows = try await query.result(for:store)
            if rows.count>2000 { limited = true }
            for row in rows.prefix(2000) {
                let timeZone = (row.metadata?[HKMetadataKeyTimeZone] as? String).flatMap { TimeZone(identifier:$0) }
                samples.append(HealthPoint(date:row.startDate,zone:timeZone,origin:row.sourceRevision.source.name,
                                           field:field.id,value:field.value(row.quantity)))
            }
        }
        return (samples,limited)
    }

    func authorizeWriting() async throws {
        let type = HKObjectType.workoutType()
        try await store.requestAuthorization(toShare:[type],read:[])
        guard store.authorizationStatus(for:type) == .sharingAuthorized else { throw HealthBridgeError.notAllowed }
    }

    func write(_ workout: HealthWorkout) async throws {
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        let builder = HKWorkoutBuilder(healthStore:store,configuration:config,device:nil)
        do {
            try await builder.beginCollection(at:workout.start)
            // We know total active seconds, not the exact original pause intervals.
            // Keep actual timestamps and store active seconds separately. No invented pauses or calories.
            try await builder.addMetadata([
                HKMetadataKeySyncIdentifier: workout.key,
                HKMetadataKeySyncVersion: NSNumber(value:1),
                HKMetadataKeyWasUserEntered: true,
                "com.musclesense.app.activeSeconds": NSNumber(value:workout.active)
            ])
            try await builder.endCollection(at:workout.end)
            try Task.checkCancellation()
            // A successful save may return nil while protected health data is locked.
            _ = try await builder.finishWorkout()
        } catch {
            builder.discardWorkout()
            throw error
        }
    }
}

struct HealthBridgeView: View {
    @Environment(CoachStore.self) private var coach
    @Environment(BodyStore.self) private var bodyStore
    @State private var sharing = false
    @State private var days = 30
    @State private var fields = Set(HealthField.allCases)
    @State private var preview:[BodyRecord] = []
    @State private var selection = Set<UUID>()
    @State private var message = ""
    @State private var confirm = false
    @State private var job:Task<Void,Never>?
    private var busy:Bool { job != nil }
    private var workouts:[HealthWorkout] {
        coach.history.compactMap {
            HealthWorkout(id:$0.id,start:$0.startedAt,end:$0.finishedAt,active:$0.elapsed,count:$0.completedCount)
        }
    }

    var body:some View {
        List {
            Section {
                Label("Apple 健康",systemImage:"heart.fill").font(.title3.bold()).foregroundStyle(Color.muscle)
                Text("由你选择并确认。只在本页按需同步，无需开启后台读取。").font(.subheadline).foregroundStyle(Color.muted)
            }
            if HKHealthStore.isHealthDataAvailable() {
                Section {
                    Picker("同步方向",selection:$sharing) {
                        Text("读取体测").tag(false)
                        Text("写入训练").tag(true)
                    }.pickerStyle(.segmented).disabled(busy).onChange(of:sharing) { reset() }
                }
                if !sharing { options }
                if busy { ProgressView("正在同步…") }
                if !message.isEmpty { Text(message).font(.subheadline).foregroundStyle(Color.muted) }
                if sharing { workoutList }
                else if !preview.isEmpty { previewList }
            } else {
                Text("此设备无法使用 Apple 健康。你仍可以手动记录和导入体测报告。").foregroundStyle(Color.muted)
            }
            Section("权限与隐私") {
                Text("读取的记录仅在确认后存入本机身体数据。写入时仅发送选中的力量训练时段和有效时长，不写入训练笔记、体测报告和摄像头画面。")
                Text("可前往「健康」中的个人资料，进入「App 与服务」管理肌感的权限。撤销授权不会移除已同步的副本，需要时请分别在两边删除。")
            }.font(.footnote).foregroundStyle(Color.muted)
        }
        .navigationTitle("健康同步").navigationBarTitleDisplayMode(.inline)
        .onDisappear { job?.cancel();job=nil;reset() }
        .alert("写入 \(selection.count) 条力量训练？",isPresented:$confirm) {
            Button("取消",role:.cancel) {}
            Button("确认写入") { write() }
        } message: {
            Text("系统按起止时间记录训练，可能包含暂停时段。有效时长作为附加信息保存。若手表也在记录，请避免重复。")
        }
    }

    private var options:some View {
        Section {
            ForEach(HealthField.allCases) { field in
                Toggle(field.name,isOn:Binding(get:{ fields.contains(field) },set:{ on in
                    if on { fields.insert(field) } else { fields.remove(field) }
                    reset()
                })).disabled(busy)
            }
            Picker("读取范围",selection:$days) {
                Text("近 7 天").tag(7)
                Text("近 30 天").tag(30)
            }.disabled(busy).onChange(of:days) { reset() }
            Button("授权并预览",systemImage:"arrow.down.circle") { read() }
                .disabled(busy || fields.isEmpty || bodyStore.unavailable != nil)
                .accessibilityIdentifier("healthRead")
            if let note = bodyStore.unavailable { Text(note).foregroundStyle(.red) }
        } header: { Text("选择读取项目") }
        footer: { Text("同日相同读数自动跳过。Apple 健康仅返回你允许读取的数据。") }
    }

    private var previewList:some View {
        Section {
            HStack {
                Button(selection.count == preview.count ? "取消全选" : "全选") {
                    selection = selection.count == preview.count ? [] : Set(preview.map(\.id))
                }
                Spacer()
                Button("确认导入 \(selection.count) 条") {
                    do {
                        let count = try bodyStore.insert(preview.filter { selection.contains($0.id) })
                        reset();message = "已导入 \(count) 条，可在身体数据查看。"
                    } catch { message=error.localizedDescription }
                }.disabled(selection.isEmpty)
            }.buttonStyle(.borderless)
            ForEach(preview) { row in
                Button { toggle(row.id) } label: {
                    HStack(alignment:.top,spacing:12) {
                        check(row.id)
                        VStack(alignment:.leading,spacing:5) {
                            Text(row.date + " · " + row.note).font(.subheadline.bold())
                            Text(row.source).font(.caption).foregroundStyle(Color.muted)
                            ForEach(bodyStore.items(row)) { field in
                                if let value = row.values[field.id] {
                                    LabeledContent(field.name,value:bodyNumber(value)+" "+field.suffix).font(.subheadline)
                                }
                            }
                        }
                    }.padding(.vertical,4)
                }.buttonStyle(.plain)
            }
        } header: { Text("待导入 \(preview.count) 条") }
    }

    private var workoutList:some View {
        let items = workouts
        return Section {
            if items.isEmpty { Text("完成至少一组、有效时长满一秒并保存后，可在此选择训练。").font(.subheadline) }
            else {
                Button("写入选中训练（\(selection.count)）",systemImage:"arrow.up.circle") { confirm=true }
                    .disabled(selection.isEmpty || busy)
                ForEach(items) { row in
                    Button { toggle(row.id) } label: {
                        HStack {
                            check(row.id)
                            VStack(alignment:.leading,spacing:5) {
                                Text(coach.history.first(where:{ $0.id == row.id })?.title ?? "力量训练").font(.headline)
                                Text(row.start.formatted(date:.abbreviated,time:.shortened)+" · "+trainingTime(row.active))
                                    .font(.caption).foregroundStyle(Color.muted)
                            }
                        }.padding(.vertical,4)
                    }.buttonStyle(.plain).disabled(busy)
                }
            }
        } header: { Text("已结束的训练") }
        footer: { Text("每次最多 50 条。同一训练使用同一同步编号，失败后可重试。系统只收到「力量训练」类型，不会收到自定义标题。") }
    }

    private func check(_ id:UUID) -> some View {
        Image(systemName:selection.contains(id) ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(selection.contains(id) ? Color.muscle : Color.muted).font(.title3)
    }
    private func toggle(_ id:UUID) {
        if selection.contains(id) { selection.remove(id) }
        else if sharing && selection.count >= 50 { message="每次最多选择 50 条" }
        else { selection.insert(id) }
    }
    private func reset() { message="";selection=[];preview=[] }

    private func read() {
        reset()
        job = Task {
            defer { job=nil }
            do {
                let response = try await AppleHealthClient().read(fields:fields,days:days)
                guard !Task.isCancelled else { return }
                let result = HealthPreview.matching(response.samples,previous:bodyStore.records,metrics:bodyStore.index)
                preview = result.rows.map { row in
                    var prepared = row
                    prepared.inputs = coach.profile.bodyInputs(on:row.date)
                    return prepared
                }
                selection = Set(preview.map(\.id))
                var notes:[String] = []
                if response.samples.isEmpty { notes.append("没有可读记录，请核对所选时间范围和健康权限。") }
                if result.duplicate>0 { notes.append("跳过 \(result.duplicate) 项同日相同读数。") }
                if result.invalid>0 { notes.append("跳过 \(result.invalid) 项日期或数值异常的读数。") }
                if result.truncated { notes.append("仅显示最近 500 条，导入后可再次读取。") }
                if response.limited { notes.append("单项最多读取最近 2000 条。") }
                message=notes.joined()
            } catch { message="未能读取，请检查 Apple 健康授权、设备解锁状态与应用签名权限。" }
        }
    }

    private func write() {
        let chosen = workouts.filter { selection.contains($0.id) }
        guard (1...50).contains(chosen.count) else { return }
        message=""
        job = Task {
            defer { job=nil }
            do {
                let client = AppleHealthClient()
                try await client.authorizeWriting()
                for row in chosen {
                    try Task.checkCancellation()
                    try await client.write(row)
                    selection.remove(row.id)
                }
                message = "已向系统提交 \(chosen.count) 条力量训练。同一同步编号只保留一份。"
            } catch HealthBridgeError.notAllowed {
                message="尚未获准写入训练，请在 Apple 健康中管理权限。"
            } catch {
                message="还有 \(selection.count) 条未确认写入，请检查系统权限后重试。"
            }
        }
    }
}

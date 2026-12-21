import SwiftUI

struct WeekSelection: View {
    @Binding var days: Set<Int>
    var body: some View {
        HStack(spacing:5) {
            ForEach(0..<7,id:\.self) { index in
                Button {
                    if !days.insert(index).inserted { days.remove(index) }
                } label: {
                    Text(Civil.labels[index]).font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:38)
                        .foregroundStyle(days.contains(index) ? Color.white : Color.ink)
                        .background(days.contains(index) ? Color.muscle : Color.paper,in:Capsule())
                }.buttonStyle(.plain).accessibilityLabel("周" + Civil.labels[index])
                    .accessibilityAddTraits(days.contains(index) ? .isSelected : [])
            }
        }
    }
}

struct PlanEditor: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State var plan: CoachPlan
    @State private var day: RoutineDay?
    @State private var pending: SplitDefinition?
    @State private var confirmRebuild = false
    @State private var enable = true
    @State private var changed = false
    private var template: SplitDefinition? { coach.splits.first { $0.id == plan.splitID } }
    private var current: CoachPlan? { coach.plans.first { $0.id == plan.id } }
    private var rebuild: Bool { current.map { !$0.changes.isEmpty && !plan.samePattern(as:$0) } ?? false }
    private var preview: CoachPlan {
        var p = plan
        if rebuild { p.changes = [] }
        return p
    }

    var body: some View {
        NavigationStack {
            Form {
                if let issue = plan.issue {
                    Label(issue,systemImage:"exclamationmark.circle").foregroundStyle(Color.red).font(.subheadline)
                }
                basics
                frequency
                routineList
                checks
            }
            .navigationTitle(current == nil ? "创建计划" : "编辑计划").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("保存") {
                        if rebuild { confirmRebuild = true } else { commit() }
                    }.disabled(plan.issue != nil).accessibilityIdentifier("savePlan")
                }
            }
        }
        .storageStatus(coach)
        .interactiveDismissDisabled()
        .onAppear {
            if let current { changed = true; enable = coach.active?.id == current.id }
            else {
                let ids = Set(plan.days.map(\.id))
                if coach.plans.contains(where:{ original in original.days.contains { ids.contains($0.id) } }) { changed = true }
            }
        }
        .sheet(item:$day) { item in
            RoutineEditor(day:item,alternate:plan.alternate) { revised in
                if let index = plan.days.firstIndex(where:{ $0.id == revised.id }) { plan.days[index] = revised }
                else { plan.days.append(revised) }
                changed = true
            }
        }
        .alert("重新生成训练日？",isPresented:Binding(get:{ pending != nil },set:{ if !$0 { pending = nil } })) {
            Button("重新生成",role:.destructive) { if let pending { replace(pending) } }
            Button("取消",role:.cancel) {}
        } message: { Text("将按当前时长和训练偏好重新选动作，替换本次编辑中的训练日。") }
        .alert("重新排期？",isPresented:$confirmRebuild) {
            Button("重新排期",role:.destructive) { commit() }
            Button("取消",role:.cancel) {}
        } message: { Text("排期方式已更改，会清除这套计划的单日调整。正在训练的内容和已完成记录都会保留。") }
    }

    private func commit() {
        guard coach.save(preview,activate:enable) else { return }
        if enable { coach.tab = plan.start > coach.today ? 3 : 0 }
        dismiss()
    }

    private func replace(_ split: SplitDefinition) {
        let other = plan.splitID != split.id
        if other {
            plan.name = split.name+" · "+plan.goal
            plan.on = [1,2,3,5].contains(split.days.count) ? split.days.count : 3
            plan.off = split.days.count == 5 ? 2 : 1
        }
        plan.generate(split,profile:coach.profile,exercises:library.exercises)
        changed = false
    }

    private var basics: some View {
        Section {
            TextField("计划名称",text:$plan.name).font(.headline)
            Menu {
                ForEach(coach.splits) { split in
                    Button(split.name) {
                        guard split.id != plan.splitID else { return }
                        if changed { pending = split } else { replace(split) }
                    }
                }
            } label: { LabeledContent("分化",value:template?.name ?? "自定义") }
                .accessibilityIdentifier("planSplit")
            Picker("目标",selection:$plan.goal) { ForEach(TrainingProfile.goals,id:\.self) { Text($0) } }
                .onChange(of:plan.goal) { old,new in
                    if let template, plan.name == template.name+" · "+old { plan.name = template.name+" · "+new }
                }
            Picker("单次时长",selection:$plan.minutes) {
                ForEach(TrainingProfile.durations,id:\.self) { n in Text("\(n) 分钟").tag(n) }
            }.onChange(of:plan.minutes) { _,_ in
                if !changed, let template, !template.days.isEmpty { replace(template) }
            }
            DatePicker("开始日期",selection:Binding(get:{ Civil.date(plan.start) },set:{ plan.start = Civil.day($0) }),displayedComponents:.date)
            Picker("周期",selection:$plan.weeks) {
                ForEach([4,8,12,0],id:\.self) { n in Text(n == 0 ? "长期" : "\(n) 周").tag(n) }
            }
            if coach.active?.id != plan.id { Toggle("保存后启用",isOn:$enable) }
        } footer: {
            if changed { Text("时长调整会保留已编辑的动作。需要重新选动作时，在下方重新生成。") }
        }
    }

    private var frequency: some View {
        Section {
            Picker("排期",selection:$plan.rhythm) {
                ForEach(CoachPlan.Rhythm.allCases,id:\.self) { Text($0.rawValue) }
            }.pickerStyle(.segmented).accessibilityIdentifier("rhythm")
            switch plan.rhythm {
            case .fixed: WeekSelection(days:$plan.weekdays)
            case .rolling:
                Stepper("连续训练 \(plan.on) 天",value:$plan.on,in:1...14)
                Stepper("接着休息 \(plan.off) 天",value:$plan.off,in:0...14)
            case .sequence: Text("依照下方顺序循环，包含手动添加的休息日。").font(.subheadline)
            }
            Toggle("A/B 轮换",isOn:$plan.alternate).accessibilityIdentifier("alternate")
            if plan.rhythm != .sequence && plan.days.contains(where:\.rest) {
                Text("当前排期忽略手动休息日，切换回自定日序即可恢复。").font(.footnote)
            }
        } header: { Text("训练频率") }
        footer: { Text(plan.alternate ? "完整练完一轮 A 后切换到 B，再切回 A。休息日不占轮次。" : "训练日按顺序轮转，跨周继续。") }
    }

    private var routineList: some View {
        Section {
            ForEach(plan.days) { routine in
                if routine.rest {
                    Label("休息日",systemImage:"moon").foregroundStyle(Color.muted)
                } else {
                    Button { day = routine } label: {
                        HStack {
                            Text(routine.name).font(.headline).foregroundStyle(Color.ink)
                            Spacer()
                            Text(plan.alternate ? "A \(routine.a.count)  ·  B \(routine.b.count)" : "\(routine.a.count) 个动作")
                                .foregroundStyle(routine.a.isEmpty || (plan.alternate && routine.b.isEmpty) ? Color.red : Color.muted)
                            Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.muted)
                        }.padding(.vertical,3)
                    }.accessibilityIdentifier("day-"+routine.name)
                        .contextMenu {
                            Button("复制训练日") { plan.days.append(routine.duplicate()); changed = true }
                        }
                }
            }.onDelete { plan.days.remove(atOffsets:$0); changed = true }
                .onMove { plan.days.move(fromOffsets:$0,toOffset:$1); changed = true }
            Button("添加训练日",systemImage:"plus") { day = RoutineDay(name:"训练日 \(plan.trainingDays.count+1)") }
            if plan.rhythm == .sequence {
                Button("添加休息日",systemImage:"moon") { plan.days.append(RoutineDay(name:"休息日",rest:true)); changed = true }
            }
            if let template, !template.days.isEmpty {
                Button("按偏好重新生成",systemImage:"arrow.clockwise") { pending = template }
            }
        } header: {
            HStack { Text("训练日与动作"); Spacer(); EditButton().textCase(nil) }
        } footer: { Text("轻点训练日可编辑动作和组数，左滑删除，点编辑排序。") }
    }

    @ViewBuilder private var checks: some View {
        if plan.issue == nil {
            let p = preview
            Section("排期预览 · 前 7 天") {
                ForEach(p.start..<(p.start+7),id:\.self) { n in
                    LabeledContent(Civil.label(n)+"  周"+Civil.labels[Civil.weekday(n)],value:p.agenda(n)?.title ?? "—")
                }
            }
        }
        let hints = preview.review(exercises:library.exercises,profile:coach.profile)
        Section {
            if hints.isEmpty && plan.issue == nil { Label("基础检查通过",systemImage:"checkmark.circle").foregroundStyle(.teal) }
            PlanHints(hints:hints)
        } header: { Text("计划检查") }
        footer: { Text("本地检查器械、动作和排期。组数、次数和时长均为可调整的示例值。") }
    }
}

struct RoutineEditor: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(CoachStore.self) private var coach
    @Environment(\.dismiss) private var dismiss
    @State var day: RoutineDay
    let alternate: Bool
    let save: (RoutineDay) -> Void
    @State private var second = false
    @State private var edit: PlannedMove?
    @State private var choose = false
    @State private var copying = false

    private var moves: [PlannedMove] {
        get { day.moves(second) }
        nonmutating set { if second { day.b = newValue } else { day.a = newValue } }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("训练日名称",text:$day.name)
                    if alternate {
                        Picker("轮次",selection:$second) { Text("A 轮").tag(false); Text("B 轮").tag(true) }.pickerStyle(.segmented)
                        if second { Button("将 A 轮复制到 B 轮") { copying = true } }
                    }
                }
                Section {
                    ForEach(moves) { move in
                        if let e = library.exercises.first(where:{ $0.id == move.exerciseID }) {
                            Button { edit = move } label: {
                                MoveLine(exercise:e,move:move).foregroundStyle(Color.ink)
                            }
                        }
                    }.onDelete { moves.remove(atOffsets:$0) }.onMove { moves.move(fromOffsets:$0,toOffset:$1) }
                    Button("添加动作",systemImage:"plus") { choose = true }.accessibilityIdentifier("addMove")
                } header: { HStack { Text("动作顺序"); Spacer(); EditButton() } }
                footer: { Text("点动作设置组数、重量、组间休息和备用动作。左滑可删除。") }
            }
            .navigationTitle("编辑训练日").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("完成") { save(day); dismiss() }
                        .disabled(day.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || day.a.isEmpty || (alternate && day.b.isEmpty))
                        .accessibilityIdentifier("saveRoutine")
                }
            }
        }
        .interactiveDismissDisabled()
        .alert("替换 B 轮所有动作？",isPresented:$copying) {
            Button("复制") { day.b = day.a }
            Button("取消",role:.cancel) {}
        }
        .sheet(item:$edit) { move in
            PlannedMoveEditor(move:move) { revised in
                if let index = moves.firstIndex(where:{ $0.id == revised.id }) { moves[index] = revised }
            }
        }
        .sheet(isPresented:$choose) {
            MovementPicker { e in
                moves.append(PlannedMove(exerciseID:e.id,sets:coach.profile.level == "入门" ? 2 : 3,reps:e.id == "plank" ? 30 : 10))
            }
        }
    }
}

struct PlannedMoveEditor: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State var move: PlannedMove
    let save: (PlannedMove) -> Void
    @State private var backup = false
    @State private var choosing = false
    private var timed: Bool { move.exerciseID == "plank" }
    var body: some View {
        NavigationStack {
            Form {
                if let e = library.exercises.first(where:{ $0.id == move.exerciseID }) {
                    Section {
                        NavigationLink { ExerciseDetail(exercise:e) } label: { Label(e.name,systemImage:"cube") }
                        Button("更换动作") { backup = false; choosing = true }
                    }
                }
                Section {
                    Picker("组型",selection:$move.kind) { ForEach(TrainingSet.kinds,id:\.self) { Text($0) } }
                    Stepper("\(move.sets) 组",value:$move.sets,in:1...30)
                    Stepper("\(move.reps) " + (timed ? "秒" : "次"),value:$move.reps,in:1...(timed ? 3600 : 500))
                    if !timed {
                        HStack {
                            Text("重量（kg）")
                            TextField("未设置",value:$move.weight,format:.number).multilineTextAlignment(.trailing).keyboardType(.decimalPad)
                        }
                    }
                    Stepper("组间休息 \(move.rest) 秒",value:$move.rest,in:0...900,step:15)
                } footer: {
                    Text(move.kind == "超级组" ? "与下一行动作交替进行。请确认顺序。" : "重量为 0 表示未指定，训练时可带入上次记录。")
                }
                Section("器械占用时") {
                    Button { backup = true; choosing = true } label: {
                        LabeledContent("备用动作",value:library.exercises.first(where:{ $0.id == move.alternateID })?.name ?? "选择")
                    }
                    if move.alternateID != nil { Button("清除备用动作") { move.alternateID = nil } }
                }
            }
            .navigationTitle("动作设置").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("完成") { save(move); dismiss() }.disabled(!move.weight.isFinite || move.weight < 0 || move.weight > 5000)
                }
            }
        }
        .sheet(isPresented:$choosing) {
            MovementPicker(excluding:move.exerciseID) { item in
                if backup { move.alternateID = item.id }
                else {
                    if timed != (item.id == "plank") { move.reps = item.id == "plank" ? 30 : 10 }
                    move.exerciseID = item.id
                    move.weight = 0
                    move.alternateID = nil
                }
            }
        }
    }
}

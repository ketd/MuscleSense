import SwiftUI

struct SessionExercisePicker: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    let move: TrainingMove?
    let select: (String) -> Void
    @State private var search = ""
    @State private var showOtherEquipment = false

    private var matches: [Exercise] {
        let original = library.exercises.first { $0.id == move?.exerciseID }
        func rank(_ item: Exercise) -> Int {
            if item.id == move?.alternateID { return 0 }
            if let original, !Set(original.primaryIds).isDisjoint(with: item.primaryIds) { return 1 }
            if item.region == original?.region { return 2 }
            return library.saved.contains(item.id) ? 3 : 4
        }
        return library.results(query: search, region: nil).filter { item in
            item.id != move?.exerciseID && !coach.profile.excluded.contains(item.id)
                && (showOtherEquipment || coach.profile.allows(item))
        }.sorted { rank($0) < rank($1) }
    }

    var body: some View {
        NavigationStack {
            List {
                if let move {
                    let count = move.sets.count - move.completedCount
                    Text("只替换本次剩余的 \(count) 组。已完成的组保留，重量按新动作的历史记录填写。")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if coach.profile.limited {
                    Toggle("也显示其他器械的动作", isOn: $showOtherEquipment)
                }
                let items = matches
                if items.isEmpty {
                    ContentUnavailableView("无匹配动作", systemImage: "magnifyingglass",
                                           description: Text("试试其他关键词，或检查器械和避开动作设置。"))
                }
                ForEach(items) { exercise in
                    Button {
                        select(exercise.id)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            exercise.preview(for: library.model).resizable().scaledToFit()
                                .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 5) {
                                Text(exercise.name).font(.headline)
                                Text("\(exercise.muscle) · \(exercise.equipment)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if exercise.id == move?.alternateID {
                                Text("备用").font(.caption.bold()).foregroundStyle(Color.muscle)
                            }
                            Image(systemName: move == nil ? "plus.circle" : "arrow.triangle.2.circlepath")
                                .foregroundStyle(Color.muscle)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("sessionPick-" + exercise.id)
                }
            }
            .searchable(text: $search, prompt: "动作、肌群或器械")
            .navigationTitle(move == nil ? "添加动作" : "替换动作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
        }
        .tint(Color.muscle)
    }
}

struct SessionQueue: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let session = coach.activeSession {
                    Section {
                        ForEach(session.moves) { move in
                            let item = library.exercises.first { $0.id == move.exerciseID }
                            Button {
                                coach.activeSession?.selectedID = move.id
                                dismiss()
                            } label: {
                                HStack {
                                    Image(systemName: session.selectedID == move.id ? "largecircle.fill.circle" : "circle")
                                        .foregroundStyle(session.selectedID == move.id ? Color.muscle : .secondary)
                                    Text(item?.name ?? move.exerciseID).font(.body.weight(.medium))
                                    Spacer(minLength: 5)
                                    Text("\(move.completedCount)/\(move.sets.count)")
                                        .monospacedDigit().foregroundStyle(.secondary)
                                }
                                .frame(minHeight: 40).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .deleteDisabled(move.completedCount > 0)
                        }
                        .onMove { source, destination in
                            coach.activeSession?.moves.move(fromOffsets: source, toOffset: destination)
                        }
                        .onDelete { indices in
                            guard var current = coach.activeSession,
                                  indices.allSatisfy({ current.moves[$0].completedCount == 0 }) else { return }
                            current.moves.remove(atOffsets: indices)
                            if !current.moves.contains(where: { $0.id == current.selectedID }) {
                                current.selectedID = current.moves.first { $0.pending != nil }?.id ?? current.moves.first?.id
                            }
                            if current.complete { current.clearRest() }
                            coach.activeSession = current
                            if current.moves.isEmpty { dismiss() }
                        }
                    } footer: {
                        Text("轻点切换动作，拖动右侧手柄排序。已有完成组的动作会保留。")
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("本次动作").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
        .tint(Color.muscle)
    }
}

struct SessionSetEditor: View {
    @Environment(\.dismiss) private var dismiss
    let move: TrainingMove
    let save: (TrainingSet?, Bool) -> Void
    @State private var set: TrainingSet
    @State private var weight: String
    @State private var reps: String
    @State private var mode: String
    @State private var rpe: Double
    @State private var rir: Int
    @State private var copyDose = false

    init(move: TrainingMove, set: TrainingSet, save: @escaping (TrainingSet?, Bool) -> Void) {
        self.move = move
        self.save = save
        _set = State(initialValue: set)
        _weight = State(initialValue: trainingNumber(set.weight))
        _reps = State(initialValue: String(set.reps))
        _mode = State(initialValue: set.rpe != nil ? "RPE" : set.rir != nil ? "RIR" : "不记录")
        _rpe = State(initialValue: set.rpe ?? 8)
        _rir = State(initialValue: set.rir ?? 2)
    }

    private var parsedWeight: Double? {
        if move.timed { return 0 }
        guard let amount = Double(weight.replacingOccurrences(of: ",", with: ".")),
              (0...9_999).contains(amount) else { return nil }
        return (amount * 100).rounded() / 100
    }

    private var parsedReps: Int? {
        guard let count = Int(reps), (1...9_999).contains(count) else { return nil }
        return count
    }

    private func commit() {
        guard let parsedWeight, let parsedReps else { return }
        set.weight = parsedWeight
        set.reps = parsedReps
        set.rpe = mode == "RPE" ? rpe : nil
        set.rir = mode == "RIR" ? rir : nil
        save(set, copyDose)
        dismiss()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if !move.timed {
                        HStack {
                            Text("重量 (kg)")
                            TextField("0", text: $weight).keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing).monospacedDigit()
                                .accessibilityIdentifier("sessionWeight")
                            Stepper("调整重量", value: Binding(get: { parsedWeight ?? 0 },
                                                          set: { weight = trainingNumber($0) }),
                                    in: 0...9_999, step: 2.5).labelsHidden()
                        }
                    }
                    HStack {
                        Text(move.timed ? "时长 (秒)" : "次数")
                        TextField("1", text: $reps).keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing).monospacedDigit()
                            .accessibilityIdentifier("sessionReps")
                        Stepper("调整数量", value: Binding(get: { parsedReps ?? 1 }, set: { reps = String($0) }),
                                in: 1...9_999).labelsHidden()
                    }
                    if let i = move.sets.firstIndex(where: { $0.id == set.id }),
                       move.sets.dropFirst(i + 1).contains(where: { !$0.completed && $0.kind == set.kind }) {
                        Toggle(move.timed ? "时长同步到后续同类未完成组" : "重量和次数同步到后续同类未完成组", isOn: $copyDose)
                            .font(.subheadline).accessibilityIdentifier("sessionCopyDose")
                    }
                } footer: {
                    if parsedWeight == nil || parsedReps == nil {
                        Text(move.timed ? "请输入 1–9999 秒。" : "请输入 0–9999 kg 和 1–9999 次。")
                            .foregroundStyle(.red)
                    } else if !move.timed {
                        Text("徒手或未记录负重时填 0。重量保留两位小数。")
                    }
                }
                Section {
                    Picker("组类型", selection: $set.kind) {
                        ForEach(TrainingSet.kinds, id: \.self) { type in Text(type).tag(type) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("组类型")
                } footer: {
                    if set.kind == "超级组" { Text("与相邻动作交替完成，两项做完一轮再休息。") }
                    if set.kind == "递减" { Text("下一组为递减组时自动跳过休息，重量可自行调整。") }
                }
                Section {
                    Picker("训练难度", selection: $mode) {
                        ForEach(["不记录", "RPE", "RIR"], id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    if mode == "RPE" {
                        Stepper("RPE   " + trainingNumber(rpe), value: $rpe, in: 1...10, step: 0.5)
                    } else if mode == "RIR" {
                        Stepper("RIR   \(rir) 次", value: $rir, in: 0...30)
                    }
                } header: {
                    Text("训练难度")
                } footer: {
                    if mode == "RPE" { Text("用 1 到 10 分记录本组主观难度，分数越高越吃力。") }
                    if mode == "RIR" { Text("记录做完这一组后，估计还能完成几次。") }
                }
                if !set.completed && move.sets.count > 1 {
                    Button("删除这组", role: .destructive) { save(nil, false); dismiss() }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("编辑本组").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: commit).disabled(parsedWeight == nil || parsedReps == nil)
                        .accessibilityIdentifier("sessionSaveSet")
                }
            }
        }
        .tint(Color.muscle)
    }
}

struct SessionRestEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var seconds: Int
    let save: (Int) -> Void

    init(value: Int, save: @escaping (Int) -> Void) {
        _seconds = State(initialValue: value)
        self.save = save
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(seconds == 0 ? "不休息" : "\(seconds) 秒", value: $seconds, in: 0...3_600, step: 5)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))]) {
                        ForEach([0, 30, 60, 90, 120, 180], id: \.self) { option in
                            Button(option == 0 ? "关闭" : "\(option) 秒") { seconds = option }
                                .buttonStyle(.bordered).tint(seconds == option ? Color.muscle : Color.secondary)
                        }
                    }
                } footer: {
                    Text("从下次完成组起生效，仅调整本次训练中的这个动作。")
                }
            }
            .navigationTitle("组间休息").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("保存") { save(seconds); dismiss() } }
            }
        }
        .presentationDetents([.medium, .large]).tint(Color.muscle)
    }
}

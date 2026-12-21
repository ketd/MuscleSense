import SwiftUI
import UserNotifications

private enum SessionSheet: Identifiable {
    case add
    case substitute(UUID)
    case record(UUID, UUID)
    case queue
    case options(UUID)
    case notes
    case finish

    var id: String {
        switch self {
        case .add: "add"
        case .substitute(let id): "substitute-\(id)"
        case .record(_, let id): "record-\(id)"
        case .queue: "queue"
        case .options(let id): "options-\(id)"
        case .notes: "notes"
        case .finish: "finish"
        }
    }
}

/// Only one workout may be live. Its alarm is independent of scheduled training reminders.
@MainActor
private enum RestAlarm {
    static let identifier = "session-rest.deadline"
    static func sync(_ deadline: Date?, enabled: Bool) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-isolatedCoach") { return }
        #endif
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard enabled, let deadline, deadline.timeIntervalSinceNow >= 1 else { return }
        let message = UNMutableNotificationContent()
        message.title = "组间休息结束"
        message.body = "准备好后，继续下一组。"
        message.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, deadline.timeIntervalSinceNow),
                                                        repeats: false)
        center.add(UNNotificationRequest(identifier: identifier, content: message, trigger: trigger),
                   withCompletionHandler: nil)
    }
}

struct TrainingSessionView: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @AppStorage("trainingRestReminders") private var reminders = false
    @State private var sheet: SessionSheet?
    @State private var summary: TrainingSession?
    @State private var discard = false
    @State private var showAlarmError = false

    private func update(_ change: (inout TrainingSession) -> Void) {
        guard var current = coach.activeSession else { return }
        change(&current)
        coach.activeSession = current
    }

    var body: some View {
        NavigationStack {
            if let summary {
                TrainingSessionDetail(session: summary, justFinished: true)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("完成") { dismiss() }.accessibilityIdentifier("sessionClose")
                        }
                    }
            } else if let current = coach.activeSession {
                run(current)
                    .navigationTitle(current.title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { controls(current) }
                    .sheet(item: $sheet) { content in
                        if let session = coach.activeSession {
                            sessionSheet(content, session)
                        }
                    }
                    .confirmationDialog("放弃本次训练？已记录的组将被清除。", isPresented: $discard,
                                        titleVisibility: .visible) {
                        Button("放弃训练", role: .destructive) {
                            RestAlarm.sync(nil, enabled: false)
                            coach.activeSession = nil
                            if coach.activeSession == nil { dismiss() }
                        }
                        Button("继续训练", role: .cancel) {}
                    }
                    .alert("未能开启休息提醒", isPresented: $showAlarmError) {
                        Button("好", role: .cancel) {}
                    } message: { Text("可以在系统设置中允许肌感发送通知。应用内倒计时仍可使用。") }
            }
        }
        .storageStatus(coach)
        .interactiveDismissDisabled()
        .tint(Color.muscle)
        .onChange(of: coach.activeSession?.restUntil, initial: true) { _, value in
            RestAlarm.sync(value, enabled: reminders)
        }
        .onChange(of: reminders) { _, enabled in
            RestAlarm.sync(coach.activeSession?.restUntil, enabled: enabled)
        }
        .onChange(of: phase) { _, value in
            if value == .active, let deadline = coach.activeSession?.restUntil, deadline <= Date() {
                update { $0.clearRest() }
            }
        }
    }

    @ToolbarContentBuilder
    private func controls(_ current: TrainingSession) -> some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button {
                update { $0.pause() }
                dismiss()
            } label: { Image(systemName: "chevron.down") }
                .tint(.ink)
                .accessibilityLabel("暂停并收起")
                .accessibilityIdentifier("sessionMinimize")
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                Button("训练笔记", systemImage: "square.and.pencil") { sheet = .notes }
                Button(reminders ? "关闭休息通知" : "开启休息通知",
                       systemImage: reminders ? "bell.slash" : "bell") {
                    if reminders { reminders = false } else { requestRestAlarm() }
                }
                Button("放弃本次训练", systemImage: "trash", role: .destructive) { discard = true }
            } label: { Image(systemName: "ellipsis.circle") }
                .tint(.ink)
                .accessibilityLabel("训练选项")
            Button("结束") { sheet = .finish }
                .fontWeight(.semibold)
                .disabled(current.completedCount == 0)
                .accessibilityIdentifier("sessionFinish")
        }
    }

    private func requestRestAlarm() {
        Task {
            do {
                let accepted = try await UNUserNotificationCenter.current()
                    .requestAuthorization(options: [.alert, .sound])
                reminders = accepted
                showAlarmError = !accepted
            } catch { showAlarmError = true }
        }
    }

    private func run(_ session: TrainingSession) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    headline(session)
                        .id("sessionStart")
                    if let index = session.selectedIndex {
                        let move = session.moves[index]
                        moveBar(session, index)
                        if let exercise = library.exercises.first(where: { $0.id == move.exerciseID }) {
                            SessionExerciseCard(exercise: exercise)
                                .id(move.id)
                        }
                        setList(session, move, index)
                        HStack(spacing: 24) {
                            Button("添加动作", systemImage: "plus.circle") { sheet = .add }
                                .accessibilityIdentifier("sessionAdd")
                            Spacer()
                            Button("替换动作", systemImage: "arrow.left.arrow.right") {
                                sheet = .substitute(move.id)
                            }
                            .disabled(move.pending == nil)
                            .accessibilityIdentifier("sessionReplace")
                        }
                        .font(.subheadline.weight(.medium)).frame(minHeight: 44).tint(.ink)
                    } else {
                        ContentUnavailableView("添加第一个动作", systemImage: "dumbbell",
                                               description: Text("从动作库选择今天想练的动作，组数和重量可以随时调整。"))
                            .padding(.vertical, 34)
                    }
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 20)
                .frame(maxWidth: 650).frame(maxWidth: .infinity)
            }
            .onChange(of: session.selectedID) { _, _ in scroll.scrollTo("sessionStart", anchor: .top) }
        }
        .foregroundStyle(Color.ink)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer(session)
        }
    }

    private func headline(_ session: TrainingSession) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                TimelineView(.periodic(from: .now, by: 1)) { clock in
                    Label(trainingTime(session.elapsed(at: clock.date)), systemImage: "timer")
                        .font(.title3.weight(.semibold)).monospacedDigit()
                }
                Button {
                    update { $0.paused ? $0.resume() : $0.pause() }
                } label: {
                    Image(systemName: session.paused ? "play.fill" : "pause.fill")
                        .font(.footnote.bold()).frame(width: 32, height: 32)
                        .background(Color.paper, in: Circle()).frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(session.paused ? "继续计时" : "暂停计时")
                .accessibilityIdentifier("sessionPause")
                Spacer()
                if session.paused {
                    Text("计时已暂停").foregroundStyle(Color.muted).font(.subheadline)
                } else if !session.moves.isEmpty {
                    Text("已完成 \(session.completedCount) / \(session.totalCount) 组")
                        .font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(Color.muted)
                }
            }
            if session.totalCount > 0 {
                ProgressView(value: Double(session.completedCount), total: Double(session.totalCount))
                    .tint(Color.muscle)
            }
        }
    }

    private func moveBar(_ session: TrainingSession, _ index: Int) -> some View {
        HStack(spacing: 6) {
            Button {
                sheet = .queue
            } label: {
                Label("动作 \(index + 1) / \(session.moves.count)", systemImage: "list.bullet")
                    .font(.subheadline.bold()).monospacedDigit()
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("sessionQueue")
            Spacer()
            ForEach([-1, 1], id: \.self) { step in
                let target = index + step
                Button {
                    guard session.moves.indices.contains(target) else { return }
                    update { $0.selectedID = session.moves[target].id }
                } label: {
                    Image(systemName: step > 0 ? "chevron.right" : "chevron.left")
                        .font(.subheadline.bold()).frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .disabled(!session.moves.indices.contains(target))
                .accessibilityLabel(step > 0 ? "下个动作" : "上个动作")
            }
        }
        .tint(.ink)
    }

    private func setList(_ session: TrainingSession, _ move: TrainingMove, _ index: Int) -> some View {
        let last = TrainingSession.lastSets(of: move.exerciseID, in: coach.history)
        return VStack(spacing: 8) {
            HStack {
                Text("本次记录").font(.headline)
                Spacer()
                Button {
                    sheet = .options(move.id)
                } label: {
                    Label(move.restSeconds == 0 ? "不休息" : "组间 \(move.restSeconds) 秒",
                          systemImage: "timer")
                        .font(.subheadline).frame(minHeight: 44)
                }
                .accessibilityIdentifier("sessionRestSetting")
            }
            if let pair = session.pair(for: index),
               let partner = library.exercises.first(where: { $0.id == session.moves[pair].exerciseID }) {
                Text("超级组 · 与\(partner.name)交替，每轮结束后休息")
                    .font(.footnote).foregroundStyle(Color.muted).frame(maxWidth: .infinity, alignment: .leading)
            } else if move.sets.contains(where: { $0.kind == "超级组" }) {
                Text("后方没有可配对的动作，添加动作或调整清单顺序。")
                    .font(.footnote).foregroundStyle(Color.muted).frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 4) {
                Text("组").frame(width: 46)
                Text("上次").frame(maxWidth: .infinity)
                Text(move.timed ? "计时" : "公斤").frame(maxWidth: .infinity)
                Text(move.timed ? "秒" : "次数").frame(maxWidth: .infinity)
                Text("完成").frame(width: 44)
            }
            .padding(.horizontal, 4).font(.caption.weight(.medium)).foregroundStyle(Color.muted)
            ForEach(Array(move.sets.enumerated()), id: \.element.id) { row, set in
                let prior = move.previousSet(at:row,from:last)
                TrainingSetLine(row: row, set: set, timed: move.timed, previous: prior,
                                current: move.pending == row, paused: session.paused) {
                    sheet = .record(move.id, set.id)
                } toggle: {
                    update { $0.toggleSet(at: index, set: row) }
                }
            }
            Button {
                update { item in
                    let previous = item.moves[index].sets.last
                    item.moves[index].sets.append(previous?.copyForNextSet() ??
                        TrainingSet(weight: 0, reps: move.timed ? 30 : 10, kind: "常规"))
                }
            } label: {
                Label("加一组", systemImage: "plus").font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 44).background(Color.paper, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("sessionAddSet")
            Text("点数值改重量、\(move.timed ? "时长" : "次数")和难度，点已完成的勾可撤回。")
                .font(.caption).foregroundStyle(Color.muted).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func footer(_ session: TrainingSession) -> some View {
        VStack(spacing: 9) {
            if let end = session.restUntil {
                SessionRestBar(end: end) { delta in
                    update { if let delta { $0.adjustRest(by: delta) } else { $0.clearRest() } }
                }
            }
            if session.paused {
                sessionPrimary("继续训练", "play.fill", id: "sessionResume") { update { $0.resume() } }
            } else if let index = session.selectedIndex {
                if let row = session.moves[index].pending {
                    sessionPrimary("完成第 \(row + 1) 组", "checkmark", id: "sessionComplete") {
                        update { $0.toggleSet(at: index, set: row) }
                    }
                } else if let next = session.moves.first(where: { $0.pending != nil }) {
                    sessionPrimary("继续未完成动作", "arrow.right", id: "sessionNext") {
                        update { $0.selectedID = next.id }
                    }
                } else {
                    sessionPrimary("结束并回顾", "flag.checkered", id: "sessionReview") { sheet = .finish }
                }
            } else {
                sessionPrimary("添加动作", "plus", id: "sessionAdd") { sheet = .add }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 10).frame(maxWidth: 650)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    @ViewBuilder
    private func sessionSheet(_ sheet: SessionSheet, _ session: TrainingSession) -> some View {
        switch sheet {
        case .add:
            SessionExercisePicker(move: nil) { id in
                update { $0.add(id, history: coach.history) }
            }
        case .substitute(let moveID):
            if let index = session.moves.firstIndex(where: { $0.id == moveID }) {
                SessionExercisePicker(move: session.moves[index]) { id in
                    update { $0.substitute(id, at: index, history: coach.history) }
                }
            }
        case .queue:
            SessionQueue()
        case .record(let moveID, let setID):
            if let move = session.moves.first(where: { $0.id == moveID }),
               let set = move.sets.first(where: { $0.id == setID }) {
                SessionSetEditor(move: move, set: set) { newSet, copyDose in
                    update { $0.editSet(moveID: moveID, setID: setID, value: newSet, copyDose: copyDose) }
                }
            }
        case .options(let moveID):
            if let i = session.moves.firstIndex(where: { $0.id == moveID }) {
                SessionRestEditor(value: session.moves[i].restSeconds) { value in
                    update { $0.moves[i].restSeconds = value }
                }
            }
        case .notes, .finish:
            let finish = sheet.id == "finish"
            SessionRecap(session: session, finish: finish) { notes in
                guard var current = coach.activeSession else { return false }
                current.notes = notes
                if finish {
                    current.end()
                    guard current.finishedAt != nil, coach.finishSession(current) else { return false }
                    summary = current
                    return true
                }
                coach.activeSession = current
                return coach.storageWarning == nil
            }
        }
    }
}

private struct SessionExerciseCard: View {
    @Environment(ExerciseLibrary.self) private var library
    let exercise: Exercise
    @State private var expanded = false
    @State private var playback = DemoPlayback()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                exercise.preview(for: library.model).resizable().scaledToFit()
                    .frame(width: 80, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 7) {
                    Text(exercise.name).font(.title3.bold())
                    Text("\(exercise.muscle) · \(exercise.equipment)")
                        .font(.footnote).foregroundStyle(Color.muted)
                }
                Spacer(minLength: 0)
                Button {
                    expanded.toggle()
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: expanded ? "chevron.up" : "cube")
                        Text(expanded ? "收起" : "3D 演示").font(.caption.weight(.semibold))
                    }
                    .frame(minWidth: 62, minHeight: 58)
                    .background(Color.muscle.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color(red: 0.71, green: 0.22, blue: 0.04))
                .accessibilityIdentifier("session3D")
            }
            NavigationLink { PoseCoach(initial:exercise.id,fromSession:true) } label: {
                Label("录制与纠正",systemImage:"video").font(.subheadline.bold())
            }.accessibilityIdentifier("sessionPose")
            if expanded {
                HStack {
                    NavigationLink {
                        ExerciseDetail(exercise: exercise)
                    } label: {
                        Label("动作详解", systemImage: "book")
                    }
                    .font(.subheadline.bold())
                    Spacer()
                    ModelPicker()
                }
                MotionPlayer(name: exercise.motionName(for: library.model), playback: $playback)
            }
            Text(exercise.cue)
                .font(.subheadline.weight(.medium)).lineSpacing(4)
                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
                .background(Color(red: 1, green: 0.945, blue: 0.918), in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

private struct TrainingSetLine: View {
    let row: Int
    let set: TrainingSet
    let timed: Bool
    let previous: TrainingSet?
    let current: Bool
    let paused: Bool
    let edit: () -> Void
    let toggle: () -> Void

    private var priorText: String {
        guard let previous else { return "—" }
        return previous.display(timed: timed)
    }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: edit) {
                HStack(spacing: 4) {
                    VStack(spacing: 2) {
                        Text("\(row + 1)").font(.callout.bold())
                        if set.kind != "常规" { Text(set.kind).font(.caption2) }
                    }
                    .frame(width: 46)
                    Text(priorText).foregroundStyle(Color.muted).font(.caption)
                        .frame(maxWidth: .infinity).minimumScaleFactor(0.7)
                    Group {
                        if timed { Image(systemName: "timer") }
                        else { Text(trainingNumber(set.weight)) }
                    }
                    .frame(maxWidth: .infinity)
                    Text("\(set.reps)").frame(maxWidth: .infinity)
                }
                .font(.body.weight(.medium)).monospacedDigit()
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("编辑第 \(row + 1) 组，" + set.display(timed: timed))
            .accessibilityIdentifier("sessionSet-\(row)")
            Button(action: toggle) {
                Image(systemName: set.completed ? "checkmark.circle.fill" : "circle")
                    .font(.title2).foregroundStyle(set.completed ? Color.green : Color.muted.opacity(0.62))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(paused)
            .accessibilityLabel((set.completed ? "撤回" : "完成") + "第 \(row + 1) 组")
            .accessibilityIdentifier("sessionCheck-\(row)")
        }
        .padding(4)
        .background(set.completed ? Color.green.opacity(0.07) : (current ? Color.muscle.opacity(0.09) : Color.paper),
                    in: RoundedRectangle(cornerRadius: 12))
        .overlay(alignment: .bottomLeading) {
            if let effort = set.effort {
                Text(effort).font(.system(size: 10, weight: .medium)).foregroundStyle(Color.muted)
                    .padding(.leading, 60).padding(.bottom, 4)
            }
        }
    }
}

private struct SessionRestBar: View {
    let end: Date
    let adjust: (Int?) -> Void
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { clock in
            let left = max(0, ceil(end.timeIntervalSince(clock.date)))
            HStack(spacing: 11) {
                Label(left > 0 ? "休息 " + trainingTime(left) : "休息结束", systemImage: "timer")
                    .font(.headline).monospacedDigit()
                Spacer()
                ForEach([-15, 15], id: \.self) { value in
                    Button(value > 0 ? "+15" : "−15") { adjust(value) }
                        .font(.subheadline.weight(.medium))
                        .frame(minWidth: 44, minHeight: 42)
                        .disabled(left <= 0)
                }
                Button(left > 0 ? "跳过" : "关闭") { adjust(nil) }
                    .font(.subheadline.bold())
                    .frame(minWidth: 44, minHeight: 42)
                    .accessibilityIdentifier("sessionSkipRest")
            }
            .foregroundStyle(Color.ink)
            .accessibilityIdentifier("sessionRest")
            .sensoryFeedback(.success, trigger: left == 0)
        }
    }
}

func sessionPrimary(_ title: String, _ icon: String, id: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        Label(title, systemImage: icon)
            .font(.headline).foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Color.muscle, in: RoundedRectangle(cornerRadius: 16))
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier(id)
}

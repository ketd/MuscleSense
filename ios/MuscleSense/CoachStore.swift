import Foundation
import Observation
import UserNotifications

struct TrainingProfile: Codable, Equatable {
    var nickname = ""
    var gender = "不填写"
    var age = ""
    var birthday: String?
    var goalWeight: String?
    var goalFat: String?
    var activity: String?
    var height = ""
    var weight = ""
    var level = "入门"
    var goal = "增肌"
    var location = "健身房"
    var minutes = 60
    var availableDays: Set<Int> = [0, 2, 4]
    var limited = false
    var equipment: Set<String> = []
    var excluded: Set<String> = []
    var regions: Set<String> = []
    var focus: Set<Int> = []
    var restrictions = ""
    var remind = false
    var hour = 18
    var minute = 30

    func allows(_ e: Exercise) -> Bool {
        if excluded.contains(e.id) { return false }
        return !limited || e.equipmentNames.allSatisfy { $0 == "徒手" || equipment.contains($0) }
    }

    func picks(_ ids: [String], from all: [Exercise], limit: Int) -> [PlannedMove] {
        let usable = all.filter(allows)
        var used = Set<String>()
        var list: [Exercise] = []
        for id in ids {
            guard let source = all.first(where: { $0.id == id }) else { continue }
            if allows(source) && !used.contains(id) {
                list.append(source)
                used.insert(id)
            } else {
                let matches = usable.filter { !used.contains($0.id) && !Set($0.primaryIds).isDisjoint(with: source.primaryIds) }
                if let replacement = matches.first(where: { !ids.contains($0.id) }) ?? matches.first {
                    list.append(replacement)
                    used.insert(replacement.id)
                }
            }
        }
        func score(_ move: Exercise) -> Int {
            (regions.contains(move.region) ? 1 : 0) + (!focus.isDisjoint(with: move.primaryIds) ? 2 : 0)
        }
        return list.sorted { score($0) > score($1) }.prefix(limit).map { e in
            let alt = usable.first { !used.contains($0.id) && !Set(e.primaryIds).isDisjoint(with: $0.primaryIds) }
            return PlannedMove(exerciseID: e.id, sets: level == "入门" ? 2 : 3,
                               reps: e.id == "plank" ? 30 : 10, alternateID: alt?.id)
        }
    }

    static let goals = ["增肌","减脂","力量","塑形","体能","自定义"]
    static let durations = [30,45,60,90]
}

extension CoachPlan {
    var limit: Int { minutes == 30 ? 3 : minutes == 45 ? 4 : 5 }

    mutating func generate(_ split: SplitDefinition, profile: TrainingProfile, exercises: [Exercise]) {
        splitID = split.id
        if split.days.isEmpty {
            days = [RoutineDay(name:"训练日 1")]
            rhythm = .sequence
            return
        }
        let count = limit
        days = split.days.map { part in
            RoutineDay(name: part.name, a: profile.picks(part.a, from: exercises, limit: count),
                       b: profile.picks(part.b, from: exercises, limit: count))
        }
    }

    func review(exercises: [Exercise], profile: TrainingProfile) -> [String] {
        let index = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })
        var hints: [String] = []
        let routines = trainingDays.flatMap { day in alternate ? [day.a,day.b] : [day.a] }
        let unavailable = Set(routines.flatMap { $0 }.compactMap { m -> String? in
            guard let exercise = index[m.exerciseID], !profile.allows(exercise) else { return nil }
            return exercise.name
        })
        if !unavailable.isEmpty { hints.append("以下动作与档案设置冲突，建议替换为可用动作。" + unavailable.sorted().joined(separator: "、")) }
        if splitID != "custom", routines.contains(where: { $0.count < limit }) {
            hints.append("部分训练日的可用动作不足。可在当天补选动作，或调整器械范围。")
        }
        if routines.contains(where: { $0.last?.kind == "超级组" && $0.dropLast().last?.kind != "超级组" }) {
            hints.append("有超级组排在最后，请把配对动作放到它的下一行。")
        }
        if routines.contains(where: { moves in
            moves.enumerated().reduce(0) { partial,pair in
                partial + max(0,pair.element.sets - (pair.offset == moves.count-1 ? 1 : 0)) * pair.element.rest
            } > minutes*60
        }) { hints.append("有训练日的休息时长合计已超过时间预算，可调整组数或组间休息。") }
        let count = routines.map { $0.reduce(0) { $0 + $1.sets } }.max() ?? 0
        if count > minutes / 2 { hints.append("单日最多 \(count) 组。时间预算为 \(minutes) 分钟，可核对休息时长或精简动作。") }
        var last = Set<Int>()
        for d in start..<(start+14) {
            let current = Set((agenda(d)?.moves ?? []).flatMap { index[$0.exerciseID]?.primaryIds ?? [] })
            if !last.isDisjoint(with: current) {
                hints.append("第 \(d-start) 和第 \(d-start+1) 天有相同主练肌群，可交换训练日或插入休息。")
                break
            }
            last = current
        }
        let covered = Set(routines.flatMap { $0 }.compactMap { index[$0.exerciseID]?.region })
        let absent = profile.regions.subtracting(covered)
        if !absent.isEmpty { hints.append("当前计划尚未覆盖" + absent.sorted().joined(separator: "、")) }
        return hints
    }
}

struct CoachState: Codable {
    var profile = TrainingProfile()
    var configured: Bool?
    var plans: [CoachPlan] = []
    var activeID: UUID?
    var activeSession: TrainingSession?
    var history: [TrainingSession] = []
}

@Observable @MainActor final class CoachStore {
    private var state = CoachState()
    private(set) var storageWarning: String?
    let splits: [SplitDefinition]
    private let file: URL
    private var readOnly = false
    var error: String?
    var today = Civil.today
    var selectedDay = Civil.today
    var tab = 0
    var presentSession = false
    var editingPlan: CoachPlan?
    var showProfile = false
    var active: CoachPlan? { plans.first { $0.id == state.activeID } }
    var plans: [CoachPlan] { state.plans }
    var profile: TrainingProfile { state.profile }
    var history: [TrainingSession] { state.history }
    var activeSession: TrainingSession? {
        get { state.activeSession }
        set {
            let reschedule = state.activeSession?.id != newValue?.id
            var next = state
            next.activeSession = newValue
            guard commit(next) else { return }
            if reschedule && profile.remind { scheduleNotices() }
        }
    }
    private var reminderTask: Task<Void,Never>?

    init(url: URL? = nil) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let args = ProcessInfo.processInfo.arguments
        var filename = "coach-v1.json"
        #if DEBUG
        if args.contains("-isolatedCoach") { filename = "uitest-coach.json" }
        #endif
        file = url ?? base.appending(path: filename)
        if let resource = Bundle.main.url(forResource: "splits", withExtension: "json", subdirectory: "content"),
           let bytes = try? Data(contentsOf: resource), let recipes = try? JSONDecoder().decode([SplitDefinition].self, from: bytes) {
            splits = recipes
        } else { splits = [] }
        #if DEBUG
        if args.contains("-isolatedCoach") && args.contains("-resetCoach") && url == nil {
            try? FileManager.default.removeItem(at: file)
        }
        if args.contains("-showCatalog") { tab = 1 }
        #endif
        if FileManager.default.fileExists(atPath: file.path) {
            do {
                let loaded = try JSONDecoder().decode(CoachState.self, from: Data(contentsOf: file))
                state = loaded
            } catch {
                readOnly = true
                self.storageWarning = "暂时无法读取训练记录。原始文件已保留，当前为只读模式。"
            }
        }
    }

    /// Commit only after the new complete snapshot has been written atomically.
    @discardableResult private func commit(_ next: CoachState) -> Bool {
        guard !readOnly else { return false }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: file, options: [.atomic,.completeFileProtectionUntilFirstUserAuthentication])
            state = next
            storageWarning = nil
            return true
        } catch {
            storageWarning = "更改未保存。请检查设备剩余空间后重试。"
            return false
        }
    }

    func refresh() {
        if today != Civil.today {
            if selectedDay == today { selectedDay = Civil.today }
            today = Civil.today
        }
        if profile.remind { scheduleNotices() }
    }

    func makePlan(_ split: SplitDefinition, library: ExerciseLibrary, start: Int? = nil) -> CoachPlan {
        var p = CoachPlan(name: split.name + " · " + profile.goal, splitID: split.id, goal: profile.goal,
                          minutes: profile.minutes, start: start ?? today, weekdays: profile.availableDays, days: [])
        p.on = [1,2,3,5].contains(split.days.count) ? split.days.count : 3
        p.off = split.days.count == 5 ? 2 : 1
        if state.configured == true && !profile.availableDays.isEmpty { p.rhythm = .fixed }
        p.generate(split, profile: profile, exercises: library.exercises)
        return p
    }

    @discardableResult func save(_ plan: CoachPlan, activate: Bool = true) -> Bool {
        guard plan.issue == nil else { return false }
        var change = state
        if let i = plans.firstIndex(where: { $0.id == plan.id }) { change.plans[i] = plan }
        else { change.plans.append(plan) }
        if activate { change.activeID = plan.id }
        guard commit(change) else { return false }
        if activate { selectedDay = max(plan.start, today) }
        if profile.remind { scheduleNotices() }
        return true
    }

    func remove(_ id: UUID) {
        guard activeSession?.planID != id else { error = "请先完成或结束这套计划中正在进行的训练。"; return }
        var updated = state
        updated.plans.removeAll { $0.id == id }
        if updated.activeID == id { updated.activeID = nil }
        guard commit(updated) else { return }
        if profile.remind { scheduleNotices() }
    }

    func activate(_ id: UUID?) {
        var next = state
        next.activeID = id
        guard commit(next) else { return }
        selectedDay = today
        if profile.remind { scheduleNotices() }
    }

    func records(on day: Int) -> [TrainingSession] {
        history.filter { $0.logDay == day }
    }

    func record(_ day: Int, planID: UUID) -> TrainingSession? {
        history.first { $0.planID == planID && $0.scheduleDay == day }
    }

    func session(_ d: Int) -> TrainingSession? {
        guard let plan = active else { return nil }
        if let now = activeSession, now.planID == plan.id, now.scheduleDay == d { return now }
        return record(d, planID: plan.id)
    }

    func agenda(_ day: Int) -> Agenda? {
        if let s = session(day) { return Agenda(title: s.title, moves: s.originalMoves) }
        return active?.agenda(day)
    }

    func adjust(_ change: Adjustment) {
        guard var plan = active else { return }
        var operation = change
        let frozen = (history + [activeSession].compactMap { $0 }).filter { $0.planID == plan.id }
        operation.locked = Set(frozen.map { $0.scheduleDay })
        var touched = Set(operation.slots.keys)
        touched.insert(change.day)
        if let other = change.target { touched.insert(other) }
        guard operation.locked.isDisjoint(with: touched), touched.allSatisfy({ plan.agenda($0) != nil }) else {
            error = "请选择计划范围内、尚未开始的日期。"; return
        }
        plan.changes.append(operation)
        save(plan, activate: false)
    }

    func undo() {
        guard let p = active, !p.changes.isEmpty else { return }
        var proposal = p
        proposal.changes.removeLast()
        // Undoing one side of a swap must never reintroduce the same workout elsewhere.
        let frozen = (history + [activeSession].compactMap { $0 }).filter { $0.planID == p.id }
        guard frozen.allSatisfy({ proposal.agenda($0.scheduleDay) == p.agenda($0.scheduleDay) }) else {
            error = "这次调整涉及已经开始的训练，无法撤销。"
            return
        }
        save(proposal, activate:false)
    }

    func launch(day: Int? = nil) {
        if activeSession != nil { presentSession = true; return }
        let slot = day.flatMap { agenda($0) }
        if let day {
            guard session(day) == nil, slot?.training == true else { return }
        }
        activeSession = TrainingSession(planID: day == nil ? nil : active?.id,
            scheduledDate: Civil.date(day ?? today), title: slot?.title ?? "自由训练",
            moves: slot?.moves ?? [], history: history)
        presentSession = activeSession != nil
    }

    func finishSession(_ session: TrainingSession) -> Bool {
        guard session.id == activeSession?.id, session.finishedAt != nil, session.completedCount > 0 else { return false }
        var next = state
        next.activeSession = nil
        next.history.insert(session, at:0)
        guard commit(next) else { return false }
        if profile.remind { scheduleNotices() }
        return true
    }

    func saveProfile(_ profile: TrainingProfile) -> Bool {
        var updated = state
        updated.profile = profile
        updated.configured = true
        guard commit(updated) else { return false }
        scheduleNotices()
        return true
    }

    private func scheduleNotices() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-isolatedCoach") { return }
        #endif
        reminderTask?.cancel()
        reminderTask = Task {
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests()
            guard !Task.isCancelled else { return }
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix("coach-day.") })
            guard profile.remind else { return }
            guard (try? await center.requestAuthorization(options:[.alert,.sound])) == true else {
                if !Task.isCancelled {
                    var next = state
                    next.profile.remind = false
                    commit(next)
                    error = "训练提醒未开启，请在系统设置中允许通知。"
                }
                return
            }
            guard active != nil else { return }
            for day in today..<(today+30) {
                guard !Task.isCancelled else { return }
                guard session(day) == nil, let slot = agenda(day), slot.training else { continue }
                var time = Civil.calendar.dateComponents([.year,.month,.day], from: Civil.date(day))
                time.hour = profile.hour; time.minute = profile.minute
                guard let at = Civil.calendar.date(from: time), at > .now else { continue }
                let note = UNMutableNotificationContent()
                note.title = "今日训练 · " + slot.title
                note.body = "\(slot.moves.count) 个动作，打开肌感查看安排。"
                note.sound = .default
                let request = UNNotificationRequest(identifier:"coach-day.\(day)", content: note,
                                                     trigger:UNCalendarNotificationTrigger(dateMatching:time,repeats:false))
                try? await center.add(request)
            }
        }
    }
}

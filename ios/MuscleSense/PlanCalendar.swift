import SwiftUI

struct CalendarTile: View {
    @Environment(CoachStore.self) private var coach
    let day: Int
    let selected: Bool
    var compact = false

    private var status: (String,Color) {
        if let s = coach.session(day) {
            if s.finishedAt == nil { return ("进行",.indigo) }
            return s.complete ? ("已练",.teal) : ("部分",.indigo)
        }
        if !coach.records(on:day).isEmpty { return ("记录",.teal) }
        guard let item = coach.agenda(day) else { return ("",.clear) }
        if item.kind == .skipped { return ("跳过",.muted) }
        if !item.training { return ("休",.muted) }
        if day < coach.today { return ("未练",.red) }
        let round = item.title.hasSuffix(" A") || item.title.hasSuffix(" B") ? String(item.title.suffix(1)) : ""
        return (String(item.title.prefix(round.isEmpty ? 2 : 1))+round,.muscle)
    }

    var body: some View {
        let detail = status
        VStack(spacing:compact ? 6 : 3) {
            if compact {
                Text(Civil.labels[Civil.weekday(day)]).font(.caption).foregroundStyle(selected ? Color.white : Color.muted)
            }
            Text(String(Civil.calendar.component(.day,from:Civil.date(day))))
                .font(.system(size:compact ? 19 : 16,weight:.semibold,design:.rounded))
            if compact {
                Circle().fill(detail.0.isEmpty ? .clear : selected ? .white : detail.1).frame(width:5,height:5)
            } else {
                Text(detail.0.isEmpty ? " " : detail.0).font(.system(size:11,weight:.medium)).lineLimit(1)
                    .foregroundStyle(selected ? Color.white : detail.1)
            }
        }.foregroundStyle(selected ? Color.white : day == coach.today ? Color.muscle : Color.ink)
            .frame(maxWidth:.infinity,minHeight:compact ? 72 : 47)
            .background(selected ? Color.muscle : day == coach.today ? Color.muscle.opacity(0.09) : .clear,in:RoundedRectangle(cornerRadius:14))
            .contentShape(Rectangle())
            .accessibilityElement(children:.ignore).accessibilityLabel(Civil.label(day)+" "+detail.0)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct PlanCalendar: View {
    @Environment(CoachStore.self) private var coach
    private var month: Int { Civil.month(coach.selectedDay) }
    private var display: String {
        let c = Civil.calendar.dateComponents([.year,.month],from:Civil.date(month))
        return "\(c.year!)年\(c.month!)月"
    }

    var body: some View {
        CoachPage {
            PageTitle(title:display) {
                HStack(spacing:4) {
                    Button { coach.selectedDay = Civil.month(month,offset:-1) } label: {
                        Image(systemName:"chevron.left").frame(width:38,height:42)
                    }.accessibilityLabel("上个月")
                    Button("今天") { coach.selectedDay = coach.today }.padding(.horizontal,6)
                    Button { coach.selectedDay = Civil.month(month,offset:1) } label: {
                        Image(systemName:"chevron.right").frame(width:38,height:42)
                    }.accessibilityLabel("下个月")
                }
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:5) {
                ForEach(Civil.labels,id:\.self) { Text($0).font(.caption).foregroundStyle(Color.muted).padding(.bottom,4) }
                ForEach(Civil.monday(month)..<Civil.month(month,offset:1),id:\.self) { day in
                    if day < month { Color.clear.frame(height:47) }
                    else {
                        Button { coach.selectedDay = day } label: {
                            CalendarTile(day:day,selected:day == coach.selectedDay)
                        }.buttonStyle(.plain).accessibilityIdentifier("calendar-\(day)")
                            .draggable(String(day))
                            .dropDestination(for:String.self) { strings,_ in
                                guard let value = strings.first, let from = Int(value), from != day else { return false }
                                coach.adjust(Adjustment(operation:.swap,day:from,target:day,label:"互换日期"))
                                return true
                            }
                    }
                }
            }.padding(.vertical,14).padding(.horizontal,10).background(.white,in:RoundedRectangle(cornerRadius:20))
            if let p = coach.active {
                HStack {
                    Text(p.changes.last.map { "最近调整 · "+$0.label } ?? "长按并拖动日期可以互换安排")
                        .foregroundStyle(Color.muted)
                    Spacer()
                    if !p.changes.isEmpty {
                        Button { coach.undo() } label: { Label("撤销",systemImage:"arrow.uturn.backward") }
                            .foregroundStyle(Color.muscle).accessibilityIdentifier("undoChange")
                    }
                }.font(.footnote)
            }
            ResumeTraining()
            AgendaSection(day:coach.selectedDay,calendar:true).id(coach.selectedDay)
            if coach.active == nil {
                Button { coach.tab = 2 } label: { Text("选择训练计划").coachButton() }
            }
        }
    }
}

struct AgendaSection: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    let day: Int
    var calendar = false
    @State private var edit: RoutineDay?
    @State private var target = Civil.today
    @State private var exchange = false
    private var slot: Agenda? { coach.agenda(day) }
    private var scheduled: TrainingSession? { coach.session(day) }

    private var subtitle: String {
        guard let plan = coach.active else { return "日程" }
        if slot == nil { return plan.name }
        return plan.name + "  /  第 \(max(1,(day-plan.start)/7+1)) 周"
    }

    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(calendar ? Civil.label(day) + " · 周" + Civil.labels[Civil.weekday(day)] : subtitle)
                    .foregroundStyle(Color.muted).font(.subheadline.weight(.medium))
                Spacer()
                if let slot, scheduled == nil, coach.active?.agenda(day) != nil {
                    adjustmentMenu(slot)
                }
            }
            if let s = scheduled, s.finishedAt != nil {
                HistoryRow(session:s)
            } else if let slot {
                HStack(alignment:.firstTextBaseline) {
                    Text(slot.title).font(.system(size:29,weight:.bold))
                    Spacer()
                    if slot.training {
                        Text("\(slot.moves.count) 个动作 · \(slot.moves.reduce(0) { $0+$1.sets }) 组")
                            .font(.subheadline).foregroundStyle(Color.muted)
                    }
                }
                if calendar { Text(subtitle).font(.footnote).foregroundStyle(Color.muted) }
            } else {
                Text("没有训练安排").font(.title3.bold())
                if let plan = coach.active {
                    Text(day < plan.start ? "计划从 \(Civil.label(plan.start,year:true)) 开始" : "本期计划已结束")
                        .font(.subheadline).foregroundStyle(Color.muted)
                }
            }
            if coach.activeSession == nil {
                if slot?.training == true && scheduled == nil {
                    Button { coach.launch(day:day) } label: {
                        Label(day == coach.today ? "开始训练" : day < coach.today ? "现在补练" : "提前训练",systemImage:"play.fill").coachButton()
                    }.buttonStyle(.plain).accessibilityIdentifier("startWorkout")
                    if day != coach.today {
                        Text("本次训练关联所选日程，记录按实际结束日期保存。").font(.footnote).foregroundStyle(Color.muted)
                    }
                }
                if day == coach.today {
                    Button { coach.launch() } label: {
                        Label("自由训练",systemImage:"plus").font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:30)
                    }.buttonStyle(.plain).accessibilityIdentifier("freeTraining")
                }
            }
        }.coachPanel()
        .sheet(item:$edit) { routine in
            RoutineEditor(day:routine,alternate:false) { revised in
                let new = Agenda(title:revised.name,moves:revised.a)
                coach.adjust(Adjustment(operation:.override,day:day,slots:[day:new],label:"修改 \(Civil.label(day))"))
            }
        }
        .sheet(isPresented:$exchange) { exchangePicker }
        Records(day:day)
        if let slot, slot.training && scheduled == nil {
            Text("动作清单").font(.title3.bold())
            VStack(spacing:14) {
                ForEach(slot.moves) { move in
                    if let e = library.exercises.first(where:{ $0.id == move.exerciseID }) {
                        if move.id != slot.moves.first?.id { Divider() }
                        NavigationLink { ExerciseDetail(exercise:e) } label: {
                            MoveLine(exercise:e,move:move)
                        }.buttonStyle(.plain)
                    }
                }
            }.coachPanel()
        }
    }

    private func adjustmentMenu(_ slot: Agenda) -> some View {
        Menu {
            Button("仅编辑当天",systemImage:"pencil") {
                edit = RoutineDay(name:slot.training ? slot.title : "临时训练",a:slot.moves)
            }
            if slot.training && slot.moves.count > 3 {
                Button("精简为前三个动作",systemImage:"clock") {
                    edit = RoutineDay(name:slot.title+" · 精简",a:Array(slot.moves.prefix(3)))
                }
            }
            Button("与其他日期互换",systemImage:"arrow.left.arrow.right") { target = day+1; exchange = true }
            Button("休息一天，后续顺延",systemImage:"arrow.right") {
                coach.adjust(Adjustment(operation:.insert,day:day,label:"顺延一天"))
            }
            if slot.training {
                Button("跳过当天",systemImage:"forward.end") {
                    let skip = Agenda(title:slot.title+" · 已跳过",kind:.skipped)
                    coach.adjust(Adjustment(operation:.override,day:day,slots:[day:skip],label:"跳过 \(Civil.label(day))"))
                }
            }
            if slot.kind != .rest {
                Button("当天改为休息",systemImage:"moon") {
                    coach.adjust(Adjustment(operation:.override,day:day,slots:[day:.rest],label:"当天休息"))
                }
            }
            if let previous = coach.agenda(day-7), previous.training {
                Button("复制上周同一天",systemImage:"doc.on.doc") {
                    edit = RoutineDay(name:previous.title,a:previous.moves)
                }
            }
        } label: {
            Label("调整",systemImage:"slider.horizontal.3").font(.subheadline.bold()).foregroundStyle(Color.muscle)
        }.accessibilityIdentifier("adjustDay")
    }

    private var exchangePicker: some View {
        NavigationStack {
            Form {
                DatePicker("互换到",selection:Binding(get:{ Civil.date(target) },set:{ target = Civil.day($0) }),displayedComponents:.date)
                    .datePickerStyle(.graphical)
                let destination = coach.agenda(target)?.title ?? "不在计划内"
                Text("\(Civil.label(day))  ↔  \(Civil.label(target))   \(destination)")
            }.navigationTitle("互换日期").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("取消") { exchange = false } }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("互换") {
                            coach.adjust(Adjustment(operation:.swap,day:day,target:target,label:"互换日期"))
                            exchange = false
                        }.disabled(day == target || coach.active?.agenda(target) == nil || coach.session(target) != nil)
                    }
                }
        }.presentationDetents([.large])
    }
}

struct MoveLine: View {
    @Environment(ExerciseLibrary.self) private var library
    let exercise: Exercise
    let move: PlannedMove
    var body: some View {
        HStack(spacing:12) {
            exercise.preview(for:library.model).resizable().scaledToFit().frame(width:58,height:58)
                .background(Color.paper,in:RoundedRectangle(cornerRadius:12)).clipShape(RoundedRectangle(cornerRadius:12))
            VStack(alignment:.leading,spacing:5) {
                Text(exercise.name).font(.headline)
                Text(move.dose + (move.weight > 0 ? " · \(trainingNumber(move.weight)) kg" : "") +
                     (move.kind == "常规" ? "" : " · " + move.kind)).font(.subheadline).foregroundStyle(Color.muted)
            }
            Spacer(minLength:4)
            Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.muted)
        }.contentShape(Rectangle())
    }
}

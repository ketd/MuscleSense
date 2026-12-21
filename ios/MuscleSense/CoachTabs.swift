import SwiftUI

struct CoachTabs: View {
    @Environment(CoachStore.self) private var coach
    @Environment(\.scenePhase) private var phase

    var body: some View {
        @Bindable var coach = coach
        TabView(selection: $coach.tab) {
            NavigationStack { TodayView() }.tabItem { Label("今日",systemImage:"sun.max.fill") }.tag(0)
            NavigationStack { CatalogView().tint(Color.ink) }.tabItem { Label("训练",systemImage:"dumbbell.fill") }.tag(1)
            NavigationStack { CoachHub() }.tabItem { Label("私教",systemImage:"figure.strengthtraining.traditional") }.tag(2)
            NavigationStack { PlanCalendar() }.tabItem { Label("日历",systemImage:"calendar") }.tag(3)
            NavigationStack { MyTraining() }.tabItem { Label("我的",systemImage:"person.fill") }.tag(4)
        }
        .storageStatus(coach)
        .sheet(item: $coach.editingPlan) { PlanEditor(plan: $0) }
        .sheet(isPresented: $coach.showProfile) { ProfileEditor(profile: coach.profile) }
        .fullScreenCover(isPresented: $coach.presentSession) { TrainingSessionView() }
        .alert("肌感", isPresented: Binding(get: { coach.error != nil }, set: { if !$0 { coach.error = nil } })) {
            Button("知道了", role: .cancel) { coach.error = nil }
        } message: { Text(coach.error ?? "") }
        .onChange(of: phase, initial:true) { _, state in if state == .active { coach.refresh() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in coach.refresh() }
    }
}

extension View {
    func storageStatus(_ coach: CoachStore) -> some View {
        safeAreaInset(edge:.top,spacing:0) {
            if let warning = coach.storageWarning {
                Label(warning,systemImage:"exclamationmark.triangle.fill").font(.footnote.bold())
                    .foregroundStyle(.white).padding(10).frame(maxWidth:.infinity).background(.red)
            }
        }
    }
    func coachPanel() -> some View {
        self.padding(18).frame(maxWidth:.infinity,alignment:.leading)
            .background(.white, in:RoundedRectangle(cornerRadius:22, style:.continuous))
    }
    func coachButton(_ color: Color = .muscle) -> some View {
        self.font(.headline).foregroundStyle(.white).padding(.horizontal,10).frame(maxWidth:.infinity,minHeight:50)
            .background(color,in:RoundedRectangle(cornerRadius:15))
    }
}

struct CoachPage<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) { content }
                .padding(.horizontal,18).padding(.top,10).padding(.bottom,24)
        }
        .background(Color.paper).foregroundStyle(Color.ink)
        .toolbar(.hidden,for:.navigationBar)
    }
}

struct PageTitle<Accessory: View>: View {
    let title: String
    @ViewBuilder var accessory: Accessory
    var body: some View {
        HStack {
            Text(title).font(.system(size:28,weight:.bold)).accessibilityAddTraits(.isHeader)
            Spacer()
            accessory.font(.subheadline.weight(.medium)).buttonStyle(.plain)
        }.frame(minHeight:44)
    }
}

struct TodayView: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    var body: some View {
        CoachPage {
            PageTitle(title:"今日") {
                Button { coach.selectedDay = coach.today; coach.tab = 3 } label: {
                    Label(Civil.label(coach.today) + "  周" + Civil.labels[Civil.weekday(coach.today)], systemImage:"calendar")
                }
            }
            HStack(spacing:4) {
                ForEach(0..<7,id:\.self) { n in
                    let day = Civil.monday(coach.today) + n
                    Button { coach.selectedDay = day; coach.tab = 3 } label: {
                        CalendarTile(day:day, selected:day == coach.today, compact:true)
                    }.buttonStyle(.plain)
                }
            }
            ResumeTraining()
            if let plan = coach.active {
                AgendaSection(day:coach.today)
                if coach.agenda(coach.today)?.training != true || coach.session(coach.today) != nil {
                    if let next = (1...28).map({ coach.today + $0 }).first(where: { coach.agenda($0)?.training == true && coach.session($0) == nil }) {
                        Button { coach.selectedDay = next; coach.tab = 3 } label: {
                            HStack {
                                Text("下次训练").foregroundStyle(Color.muted)
                                Spacer()
                                Text(Civil.label(next)+" · "+(coach.agenda(next)?.title ?? "")).bold()
                                Image(systemName:"chevron.right").font(.caption.bold())
                            }.coachPanel()
                        }.buttonStyle(.plain)
                    }
                }
                Button { coach.editingPlan = plan } label: {
                    Label("编辑计划",systemImage:"slider.horizontal.3").font(.subheadline.bold())
                }.frame(maxWidth:.infinity)
            } else {
                welcome
                Records(day: coach.today)
                HStack {
                    Text("从分化开始").font(.title3.bold())
                    Spacer()
                    Button("全部模板") { coach.tab = 2 }.font(.subheadline).foregroundStyle(Color.muscle)
                }
                TemplateList(splits:["ppl","five","custom"].compactMap { id in coach.splits.first { $0.id == id } })
            }
        }
    }

    private var welcome: some View {
        VStack(alignment:.leading,spacing:14) {
            VStack(alignment:.leading,spacing:12) {
                Label("肌感私教",systemImage:"figure.strengthtraining.traditional")
                    .foregroundStyle(Color.muscle).font(.subheadline.bold())
                Text("定制训练计划").font(.system(size:25,weight:.bold))
                Text("按部位安排练休\n跟着 3D 示范练习").font(.subheadline).lineSpacing(4).foregroundStyle(Color.muted)
            }
            .frame(maxWidth:.infinity,minHeight:155,alignment:.leading)
            .background(alignment:.trailing) {
                Image("muscle_chest" + (library.model == .female ? "_female" : ""))
                    .resizable().scaledToFit().frame(maxWidth:152)
                    .mask(LinearGradient(colors:[.clear,.white,.white],startPoint:.leading,endPoint:.trailing))
                    .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.white,location:0.13),
                                                .init(color:.white,location:0.77),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
                    .accessibilityHidden(true)
            }
            HStack(spacing:10) {
                Button {
                    if let ppl = coach.splits.first(where:{ $0.id == "ppl" }) { coach.editingPlan = coach.makePlan(ppl, library:library) }
                } label: { Label("创建计划",systemImage:"plus").coachButton() }.accessibilityIdentifier("createPlan")
                if coach.activeSession == nil {
                    Button { coach.launch() } label: { Text("自由训练").coachButton(.ink) }.accessibilityIdentifier("freeTraining")
                }
            }.buttonStyle(.plain)
        }.coachPanel().clipShape(RoundedRectangle(cornerRadius:22))
    }
}

struct ResumeTraining: View {
    @Environment(CoachStore.self) private var coach
    var body: some View {
        if let s = coach.activeSession {
            Button { coach.launch() } label: {
                HStack {
                    VStack(alignment:.leading,spacing:7) {
                        Text(s.title).font(.headline)
                        Text("\(s.completedCount) / \(s.totalCount) 组 · " + (s.paused ? "已暂停" : "进行中")).font(.subheadline)
                    }
                    Spacer()
                    Label(s.paused ? "回到训练" : "继续训练", systemImage:"play.fill").font(.headline)
                }.padding(18).foregroundStyle(.white).background(Color.ink,in:RoundedRectangle(cornerRadius:20))
            }.buttonStyle(.plain).accessibilityIdentifier("resumeSession")
        }
    }
}

struct TemplateList: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    let splits: [SplitDefinition]
    var body: some View {
        VStack(spacing:0) {
            ForEach(splits) { split in
                if split.id != splits.first?.id { Divider() }
                Button { coach.editingPlan = coach.makePlan(split,library:library) } label: {
                    HStack(spacing:14) {
                        Group {
                            if split.days.isEmpty { Image(systemName:"plus") }
                            else { Text(String(format:"%02d",split.days.count)).italic() }
                        }.font(.system(size:21,weight:.heavy,design:.rounded)).foregroundStyle(Color.muscle)
                            .frame(width:45,height:45).background(Color.muscle.opacity(0.09),in:RoundedRectangle(cornerRadius:14))
                        VStack(alignment:.leading,spacing:5) {
                            Text(split.name).font(.headline)
                            Text(split.summary).font(.subheadline).foregroundStyle(Color.muted)
                        }
                        Spacer()
                        Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.muted)
                    }.contentShape(Rectangle()).padding(.vertical,14)
                }.buttonStyle(.plain).accessibilityIdentifier("split-"+split.id)
            }
        }.padding(.horizontal,16).background(.white,in:RoundedRectangle(cornerRadius:22))
    }
}

struct PlanHints: View {
    let hints: [String]
    var body: some View {
        ForEach(hints,id:\.self) { note in
            Label { Text(note).lineSpacing(3) } icon: {
                Image(systemName:"info.circle").foregroundStyle(Color.muscle)
            }.font(.subheadline)
        }
    }
}

struct CoachHub: View {
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    @State private var deleting: CoachPlan?
    var body: some View {
        CoachPage {
            PageTitle(title:"私教") {
                Button { coach.showProfile = true } label: {
                    Label("训练偏好",systemImage:"slider.horizontal.3")
                }.accessibilityIdentifier("profileShortcut")
            }
            ResumeTraining()
            CoachTools()
            CoachBodySummary()
            if let active = coach.active {
                VStack(alignment:.leading,spacing:14) {
                    Text("当前计划").font(.subheadline.bold()).foregroundStyle(Color.muscle)
                    Text(active.name).font(.title2.bold())
                    Text(active.descriptor).foregroundStyle(Color.muted).font(.subheadline)
                    let hints = active.review(exercises:library.exercises,profile:coach.profile)
                    if !hints.isEmpty { PlanHints(hints:hints) }
                    HStack {
                        Button { coach.editingPlan = active } label: { Text("编辑计划").coachButton() }
                        Button { coach.selectedDay = max(active.start,coach.today); coach.tab = 3 } label: { Text("查看日历").coachButton(.ink) }
                    }.buttonStyle(.plain)
                }.coachPanel()
            }
            if !coach.plans.isEmpty {
                Text("我的计划").font(.title3.bold())
                VStack(spacing:14) {
                    ForEach(coach.plans) { p in
                        if p.id != coach.plans.first?.id { Divider() }
                        HStack {
                            Button { coach.editingPlan = p } label: {
                                VStack(alignment:.leading,spacing:6) {
                                    Text(p.name).font(.headline)
                                    Text(p.descriptor).font(.caption).foregroundStyle(Color.muted)
                                }
                            }.buttonStyle(.plain)
                            Spacer()
                            if p.id == coach.active?.id { Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.muscle) }
                            Menu {
                                if coach.active?.id != p.id { Button("启用计划") { coach.activate(p.id) } }
                                else { Button("停用计划") { coach.activate(nil) } }
                                Button("编辑") { coach.editingPlan = p }
                                Button("复制") { coach.editingPlan = p.copy(starting:coach.today) }
                                Button("删除", role:.destructive) { deleting = p }
                            } label: { Image(systemName:"ellipsis").frame(width:40,height:40) }
                        }
                    }
                }.coachPanel()
            }
            VStack(alignment:.leading,spacing:8) {
                Text("选择分化").font(.title3.bold())
                Text("先选每轮练什么，再定每周练几天。新计划会沿用你的训练偏好。")
                    .font(.subheadline).foregroundStyle(Color.muted).lineSpacing(3)
            }
            TemplateList(splits:coach.splits)
        }
        .alert("删除这套计划？",isPresented:Binding(get:{ deleting != nil },set:{ if !$0 { deleting = nil } })) {
            Button("删除",role:.destructive) { if let p = deleting { coach.remove(p.id) } }
            Button("取消",role:.cancel) {}
        } message: { Text("已保存的训练记录会保留。") }
    }
}

struct HistoryRow: View {
    let session: TrainingSession
    var body: some View {
        NavigationLink { TrainingSessionDetail(session:session) } label: {
            HStack {
                Image(systemName:session.complete ? "checkmark.circle.fill" : "circle.lefthalf.filled").foregroundStyle(Color.teal)
                VStack(alignment:.leading,spacing:6) {
                    Text(session.title + (session.complete ? " · 已完成" : " · 部分完成")).font(.headline)
                    Text("\(Civil.label(session.logDay,year:true))   \(session.completedCount)/\(session.totalCount) 组   \(Int(session.elapsed)/60) 分钟").font(.caption).foregroundStyle(Color.muted)
                }
                Spacer()
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Color.muted)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("trainingRecord")
    }
}

struct Records: View {
    @Environment(CoachStore.self) private var coach
    let day: Int
    var body: some View {
        let matches = coach.records(on:day).filter { $0.id != coach.session(day)?.id }
        if !matches.isEmpty {
            VStack(alignment:.leading,spacing:14) {
                Text("当天记录").font(.headline)
                ForEach(matches) { HistoryRow(session:$0) }
            }.coachPanel()
        }
    }
}

struct MyTraining: View {
    @Environment(RecordingLibrary.self) private var recordings
    @Environment(CoachStore.self) private var coach
    @Environment(ExerciseLibrary.self) private var library
    var body: some View {
        CoachPage {
            PageTitle(title:"我的") { ModelPicker() }
            Button { coach.showProfile = true } label: {
                HStack(spacing:14) {
                    Image("brand_mark").resizable().frame(width:48,height:48)
                    VStack(alignment:.leading,spacing:5) {
                        Text(coach.profile.nickname.isEmpty ? "训练档案" : coach.profile.nickname).font(.title3.bold())
                        Text("\(coach.profile.level) · \(coach.profile.goal) · \(coach.profile.minutes) 分钟").font(.subheadline).foregroundStyle(Color.muted)
                        if !coach.profile.basicInfo.isEmpty { Text(coach.profile.basicInfo).font(.footnote).foregroundStyle(Color.muted) }
                    }
                    Spacer()
                    Image(systemName:"square.and.pencil").font(.title3)
                }.coachPanel()
            }.buttonStyle(.plain).accessibilityIdentifier("editProfile")
            NavigationLink { BodyCenter() } label: { BodyOverview() }
                .buttonStyle(.plain).accessibilityIdentifier("openBody")
            NavigationLink { RecordingsView() } label: {
                HStack {
                    Image(systemName:"film.stack").foregroundStyle(Color.muscle)
                    Text("训练录像").font(.headline)
                    Spacer()
                    Text(recordings.entries.isEmpty ? "本机回看" : "\(recordings.entries.count) 段").font(.footnote).foregroundStyle(Color.muted)
                    Image(systemName:"chevron.right").font(.caption.bold())
                }.coachPanel()
            }.buttonStyle(.plain).accessibilityIdentifier("openRecordings")
            NavigationLink { HealthBridgeView() } label: {
                HStack {
                    Image(systemName:"heart.text.square.fill").foregroundStyle(.pink)
                    Text("健康同步").font(.headline)
                    Spacer()
                    Text("Apple 健康").font(.footnote).foregroundStyle(Color.muted)
                    Image(systemName:"chevron.right").font(.caption.bold())
                }.coachPanel()
            }.buttonStyle(.plain).accessibilityIdentifier("openHealth")
            NavigationLink { TrainingProgress() } label: {
                HStack {
                    Image(systemName:"chart.bar.fill").foregroundStyle(Color.muscle)
                    Text("训练进步").font(.headline)
                    Spacer()
                    Text("周月统计 · 个人纪录").font(.footnote).foregroundStyle(Color.muted)
                    Image(systemName:"chevron.right").font(.caption.bold())
                }.coachPanel()
            }.buttonStyle(.plain).accessibilityIdentifier("openProgress")
            ResumeTraining()
            let week = coach.history.filter { $0.logDay >= Civil.monday(coach.today) }
            HStack {
                stat("本周训练","\(week.count) 次")
                Divider()
                stat("本周完成","\(week.reduce(0){ $0+$1.completedCount }) 组")
                Divider()
                stat("累计训练","\(coach.history.count) 次")
            }.coachPanel().fixedSize(horizontal:false,vertical:true)
            Text("训练记录").font(.title3.bold())
            if coach.history.isEmpty {
                Text("完成第一组并结束训练后，就能在这里回看实际重量、次数和笔记。")
                    .font(.subheadline).foregroundStyle(Color.muted).coachPanel()
            } else {
                LazyVStack(spacing:12) {
                    ForEach(coach.history) { HistoryRow(session:$0).coachPanel() }
                }
            }
            Label("档案和训练记录保存在此设备上",systemImage:"lock").font(.footnote).foregroundStyle(Color.muted)
        }
    }
    private func stat(_ title:String,_ value:String) -> some View {
        VStack(spacing:6) {
            Text(value).font(.title3.bold()).minimumScaleFactor(0.7)
            Text(title).font(.caption).foregroundStyle(Color.muted)
        }.frame(maxWidth:.infinity)
    }
}

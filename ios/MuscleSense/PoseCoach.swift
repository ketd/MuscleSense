import SwiftUI
import PhotosUI
import AVFoundation

/// Reads only a fixed, local coaching phrase. Neither pixels nor keypoints
/// enter a speech request. Personal and cloud voices are not selected.
@MainActor private final class PoseSpeaker {
    private let synth = AVSpeechSynthesizer()
    private let voice = AVSpeechSynthesisVoice.speechVoices().first {
        $0.language == "zh-CN" && !$0.voiceTraits.contains(.isPersonalVoice)
    }
    private var last = ContinuousClock.now - .seconds(10)
    var available:Bool { voice != nil }
    func stop() { synth.stopSpeaking(at:.immediate) }
    func say(_ phrase:String, countdown:Bool=false) {
        guard let voice else { return }
        if countdown { stop() }
        else if synth.isSpeaking || last.duration(to:.now) <= .seconds(5) { return }
        let words = AVSpeechUtterance(string:phrase)
        words.voice=voice
        words.rate=0.52
        last = .now
        synth.speak(words)
    }
}

struct PoseCoach: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(CoachStore.self) private var coach
    @Environment(RecordingLibrary.self) private var videos
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var control:PoseController
    @State private var movie:PhotosPickerItem?
    @State private var choosingMovie=false
    @State private var choosingExercise=false
    @State private var clipID:UUID?
    @State private var issue:String?
    @State private var gate=CueGate()
    @State private var speaker=PoseSpeaker()
    @State private var originalIdle:Bool?
    @State private var tagCount=0
    @State private var previousReps=0
    @AppStorage("voiceForForm") private var speaking=false
    let fromSession:Bool

    init(initial:String?=nil,fromSession:Bool=false) {
        _control=State(initialValue:PoseController(initial:initial))
        self.fromSession=fromSession
    }

    private var exercise:PoseExercise { control.exercise }
    private var session:TrainingSession? { fromSession ? coach.activeSession : nil }
    private var saved:RecordingEntry? {
        guard let id=clipID else { return nil }
        return videos.entries.first { $0.id==id }
    }

    var body:some View {
        GeometryReader { geometry in
            if control.busy {
                if geometry.size.width > geometry.size.height && geometry.size.height<560 {
                    HStack(spacing:10) {
                        camera.frame(maxWidth:.infinity,maxHeight:.infinity)
                        ScrollView { VStack(spacing:8) { monitorHeading; readouts } }
                            .frame(maxWidth:geometry.size.width*0.42)
                    }.padding(.horizontal,12)
                } else {
                    VStack(spacing:10) {
                        monitorHeading
                        camera.frame(maxWidth:.infinity,maxHeight:.infinity).layoutPriority(0)
                        readouts.fixedSize(horizontal:false,vertical:true).layoutPriority(1)
                    }.padding(.horizontal,14).padding(.vertical,8)
                }
            } else {
                ScrollView {
                    VStack(alignment:.leading,spacing:14) {
                        if let saved { lastRecording(saved) }
                        if let result=control.final { review(result) }
                        if control.mode == .failed || control.mode == .denied { problem }
                        else if let issue = issue ?? videos.problem {
                            Text(issue).font(.subheadline).foregroundStyle(.red).coachPanel()
                        }
                        exerciseSelector
                        directions
                        Label("录像只保存在本机，不录声音。分析全程在设备上完成，不上传视频或姿态数据，不使用大模型。已有视频分析限 3 分钟、250 MB，现场录制不设此时限。",systemImage:"lock")
                            .font(.footnote).lineSpacing(3).foregroundStyle(Color.muted)
                    }.frame(maxWidth:660).padding(18).frame(maxWidth:.infinity)
                }
            }
        }
        .background(Color.paper)
        .navigationTitle(control.busy ? exercise.name : "动作纠正").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible,for:.navigationBar).toolbar(.hidden,for:.tabBar)
        .toolbar {
            ToolbarItem(placement:.topBarTrailing) {
                if !control.busy {
                    NavigationLink { RecordingsView() } label: { Label("录像",systemImage:"film.stack") }
                        .accessibilityIdentifier("poseHistory")
                } else if control.mode == .camera {
                    voiceButton
                }
            }
        }
        .safeAreaInset(edge:.bottom) { controls }
        .task { await control.prepare() }
        .onDisappear { control.reset(); restoreDisplay();speaker.stop() }
        .onChange(of:phase) { _,value in
            control.onPhase(value)
            if value != .active { speaker.stop();restoreDisplay() }
        }
        .task(id:control.preparing) {
            while control.preparing && !Task.isCancelled {
                do { try await Task.sleep(for:.milliseconds(100)) } catch { return }
                control.checkPreview()
            }
        }
        .onChange(of:control.preparation?.phase) { old,next in
            guard phase == .active,let next else { return }
            switch next {
            case .ready: begin()
            case .counting(let count):
                if speaking { speaker.say(String(count),countdown:true) }
            case .guidance(let hint):
                if speaking && control.frame != nil {
                    if case .counting = old { speaker.stop() }
                    speaker.say(hint)
                }
            case .steady:
                speaker.stop()
            }
        }
        .onChange(of:control.mode == .camera) { _,active in
            if active && phase == .active {
                originalIdle=UIApplication.shared.isIdleTimerDisabled
                UIApplication.shared.isIdleTimerDisabled=true
            } else { restoreDisplay() }
        }
        .onChange(of:control.mode) { _,mode in
            if mode != .camera { gate=CueGate();speaker.stop() }
            if mode != .camera && choosingExercise { choosingExercise=false }
        }
        .onChange(of:control.frameElapsed) { _,time in processCue(time) }
        .photosPicker(isPresented:$choosingMovie,selection:$movie,matching:.videos,preferredItemEncoding:.current)
        .onChange(of:movie) { _,item in
            if let item { clearNotice();control.analyze(item);movie=nil }
        }
        .sheet(isPresented:$choosingExercise) {
            RecordingPicker(current:exercise.id,planned:session?.moves.map(\.exerciseID) ?? [],choose:select)
        }
    }

    private func restoreDisplay() {
        if let originalIdle { UIApplication.shared.isIdleTimerDisabled=originalIdle; self.originalIdle=nil }
    }

    private func clearNotice() {
        issue=nil;clipID=nil;tagCount=0;previousReps=0;gate=CueGate()
        videos.clearNotice()
    }

    private func select(_ next:PoseExercise) {
        guard !control.saving, next != exercise else { return }
        gate=CueGate();speaker.stop();tagCount=0;previousReps=0
        if control.recording, let clipID {
            videos.mark(id:clipID,kind:.exercise,at:control.elapsed,exerciseID:next.id,name:next.name)
            control.switchExercise(next)
        } else if control.mode == .camera {
            control.switchExercise(next)
        } else { clearNotice();control.select(next) }
    }

    private func begin() {
        guard phase == .active,control.preparing else { return }
        speaker.stop()
        clearNotice()
        guard control.preparingVideo else {
            control.startAnalysis()
            return
        }
        do {
            let entry=try videos.begin(exerciseID:exercise.id,name:exercise.name,sessionID:session?.id)
            let id=entry.id
            clipID=id
            let archive=videos
            control.startRecording(to:archive.movie(id)) { url,duration,message in
                archive.finish(id,url:url,duration:duration,reason:message)
            }
        } catch {
            control.reset()
            issue=error.localizedDescription
        }
    }

    private func processCue(_ time:Double) {
        guard control.mode == .camera,!control.preparing,!control.saving,let current=control.frame?.status else { return }
        if exercise.hasRules,let id=clipID,control.recording,current.repetitions>previousReps {
            previousReps=current.repetitions
            videos.mark(id:id,kind:.repetition,at:time,exerciseID:exercise.id,name:exercise.name,message:"第 \(previousReps) 次")
        }
        let framing=current.quality == .waiting
        let needsAttention=framing || (exercise.hasRules && current.quality == .adjust)
        guard gate.push(needsAttention ? current.message:nil,framing:framing,at:time) else { return }
        if current.totalFrames == 0 { return }
        if let id=clipID,control.recording {
            videos.mark(id:id,kind:framing ? .framing : .correction,at:time,exerciseID:exercise.id,
                        name:exercise.name,message:current.message)
        }
        if speaking && phase == .active { speaker.say(current.message) }
    }

    private func tag() {
        guard let clipID,control.recording,!control.saving else { return }
        if videos.mark(id:clipID,kind:.set,at:control.elapsed,exerciseID:exercise.id,name:exercise.name,message:"第 \(tagCount+1) 组") {
            tagCount += 1
            UIImpactFeedbackGenerator(style:.medium).impactOccurred()
        }
    }

    private var voiceButton:some View {
        Button {
            speaking.toggle()
            if !speaking { speaker.stop() }
        } label: { Image(systemName:speaking && speaker.available ? "speaker.wave.2.fill":"speaker.slash") }
            .disabled(!speaker.available)
            .accessibilityLabel(speaking ? "关闭提示音":"开启提示音")
    }

    private var exerciseSelector:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("选择动作").font(.headline)
                Spacer()
                Button("全部 \(library.exercises.count) 个",systemImage:"magnifyingglass") { choosingExercise=true }
                    .font(.subheadline.bold()).accessibilityIdentifier("poseBrowse")
            }
            HStack(alignment:.top,spacing:8) {
                ForEach(PoseExercise.allCases) { option in
                    let selected=option.id==exercise.id
                    Button { select(option) } label: {
                        VStack(spacing:5) {
                            if let item=library.exercises.first(where:{ $0.id==option.id }) {
                                item.preview(for:library.model).resizable().scaledToFit().frame(maxHeight:64)
                                    .clipShape(RoundedRectangle(cornerRadius:10))
                            }
                            Text(option.name).font(.subheadline.weight(.semibold)).minimumScaleFactor(0.68).lineLimit(1)
                                .foregroundStyle(selected ? Color.muscle : Color.ink)
                        }.padding(.horizontal,4).padding(.top,5).padding(.bottom,10)
                            .frame(maxWidth:.infinity).background(.white,in:RoundedRectangle(cornerRadius:15))
                            .overlay(RoundedRectangle(cornerRadius:15).stroke(selected ? Color.muscle : .clear,lineWidth:2))
                    }.buttonStyle(.plain).accessibilityLabel(option.name)
                        .accessibilityIdentifier("poseExercise-"+option.id)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private var directions: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                Text(exercise.name).font(.title3.bold()).lineLimit(2)
                Spacer()
                if let item=library.exercises.first(where:{$0.id==exercise.id}) {
                    NavigationLink { ExerciseDetail(exercise:item) } label: {
                        Label("3D 示范",systemImage:"cube").font(.subheadline.bold())
                    }
                }
            }
            HStack {
                Label(exercise.viewHint,systemImage:"viewfinder")
                Spacer()
                Text(exercise.hasRules ? (exercise == .plank ? "有效时长" : "实时纠正 · 计次") : "仅取景提示")
                    .foregroundStyle(exercise.hasRules ? Color.muscle : Color.muted)
            }.font(.subheadline.bold())
            Text(exercise.setup).font(.subheadline).lineSpacing(3)
            if !exercise.hasRules {
                Text("动作库要点 · "+exercise.cue).font(.footnote).foregroundStyle(Color.muted)
            }
            Divider()
            Toggle(isOn:$speaking) {
                Label("语音提醒",systemImage:"speaker.wave.2").font(.subheadline.bold())
            }.disabled(!speaker.available).onChange(of:speaking) { _,enabled in if !enabled { speaker.stop() } }
            Text(speaker.available ? "固定手机，只保留一位训练者。语音只播报持续出现的纠正或取景提示。" : "未找到中文系统语音，仍可查看文字提示。")
                .font(.footnote).foregroundStyle(Color.muted)
        }.coachPanel()
    }

    private func lastRecording(_ entry:RecordingEntry) -> some View {
        NavigationLink { RecordingReview(id:entry.id) } label: {
            HStack(spacing:14) {
                Image(systemName:"play.circle.fill").font(.largeTitle)
                VStack(alignment:.leading,spacing:4) {
                    Text("已保存 · 立即回看").font(.headline)
                    Text(recordingClock(entry.duration)+" · \(entry.exercises.count) 段动作 · \(entry.sets) 个组标记").font(.caption)
                }
                Spacer()
                Image(systemName:"chevron.right")
            }.padding(16).foregroundStyle(.white).background(Color.ink,in:RoundedRectangle(cornerRadius:18))
        }.buttonStyle(.plain).accessibilityIdentifier("playSaved")
    }

    private var problem:some View {
        VStack(alignment:.leading,spacing:8) {
            Text(control.error)
            if control.mode == .denied,let link=URL(string:UIApplication.openSettingsURLString) {
                Button("打开系统设置") { openURL(link) }
            }
        }.font(.subheadline).foregroundStyle(.red).coachPanel().accessibilityIdentifier("poseProblem")
    }

    private var monitorHeading:some View {
        HStack {
            HStack(spacing:6) {
                if control.recording { Circle().fill(control.elapsed>0 ? Color.red : .orange).frame(width:10,height:10) }
                if control.preparing {
                    Text(control.preparingVideo ? "取景中 · 尚未录制" : "取景中 · 只看不录")
                } else {
                    Text(control.saving ? "正在保存" : control.recording ? (control.elapsed>0 ? "录制中" : "准备录制") : control.mode == .camera ? "只看不录" : "本地分析")
                }
                if control.recording { Text(recordingClock(control.elapsed)).monospacedDigit().accessibilityIdentifier("videoElapsed") }
            }.font(.subheadline.bold())
            Spacer()
            Text([control.activeLens,exercise.viewHint].filter { !$0.isEmpty }.joined(separator:" · "))
                .font(.caption).foregroundStyle(Color.muted).multilineTextAlignment(.trailing)
                .accessibilityIdentifier("poseActiveLens")
        }
    }

    @ViewBuilder private var camera:some View {
        if let frame=control.frame,phase == .active {
            PosePreview(frame:frame,preparing:control.preparing)
                .overlay {
                    if let state=control.preparation {
                        PreparationOverlay(phase:state.phase)
                    }
                }
        } else {
            ProgressView(control.mode == .permission ? "等待相机授权" : control.saving ? "正在保存" : "正在准备画面")
                .frame(maxWidth:.infinity,maxHeight:.infinity)
        }
    }

    private var readouts:some View {
        VStack(spacing:8) {
            if control.preparing {
                Label(control.preparingVideo ? "稳定入镜后倒数 3 秒，自动开始录像和分析。" : "稳定入镜后倒数 3 秒，自动开始分析。",systemImage:"timer")
                    .font(.subheadline.bold()).frame(maxWidth:.infinity,alignment:.leading)
                    .padding(12).background(.white,in:RoundedRectangle(cornerRadius:14))
            } else if let frame=control.frame {
                let status=frame.status
                if let progress=frame.progress {
                    ProgressView(value:progress).tint(Color.muscle)
                }
                if exercise.hasRules {
                    HStack(spacing:7) {
                        metric(exercise == .plank ? "累计支撑":"已识别",score(status))
                        metric(exercise.angleName,status.angle.map { "\($0)°" } ?? "—")
                        metric("当前阶段",status.phase)
                    }
                } else {
                    Text("仅取景提示 · "+exercise.cue).font(.subheadline).frame(maxWidth:.infinity,alignment:.leading)
                }
                Label(status.message,systemImage:status.quality == .adjust ? "exclamationmark.circle.fill" : "viewfinder")
                    .font(.headline).lineSpacing(3).lineLimit(4).minimumScaleFactor(0.8)
                    .foregroundStyle(status.quality == .adjust ? Color(red:0.66,green:0.21,blue:0.035) : .ink)
                    .frame(maxWidth:.infinity,alignment:.leading).padding(13)
                    .background(status.quality == .adjust ? Color.muscle.opacity(0.13) : .white,in:RoundedRectangle(cornerRadius:15))
                    .accessibilityIdentifier("poseFeedback")
            }
        }
    }

    private func score(_ current:PoseStatus) -> String {
        exercise == .plank ? String(format:"%.1f 秒",current.seconds) : "\(current.repetitions) 次"
    }

    private func metric(_ label:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.caption).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.65)
            Text(value).font(.title3.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
        }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
            .background(.white,in:RoundedRectangle(cornerRadius:14))
    }

    private func review(_ result:PoseStatus) -> some View {
        VStack(alignment:.leading,spacing:9) {
            Label(exercise.name+" · "+(saved == nil ? "本次分析" : "末段分析"),systemImage:"viewfinder").font(.headline)
            if result.totalFrames==0 {
                Text("设备未返回有效的姿态分析，请直接回看录像。").font(.subheadline)
            } else if exercise.hasRules {
                Text(result.validFrames == 0 ? "未捕捉到可用姿态" : score(result))
                    .font(.system(size:29,weight:.bold,design:.rounded)).foregroundStyle(Color.muscle)
                    .accessibilityIdentifier("poseScore")
                Text("可分析画面占比 \(Int((result.trackedFraction*100).rounded()))%")
                    .font(.subheadline).foregroundStyle(Color.muted)
                if let correction=result.topCorrection {
                    Label(correction,systemImage:"exclamationmark.circle").font(.subheadline.bold())
                } else if result.trackedFraction<0.4 || (exercise != .plank && result.repetitions==0) {
                    Text("请检查取景和光线。"+exercise.setup).font(.subheadline)
                }
            } else { Text("本动作仅提供取景提示，未判断动作质量。").font(.subheadline) }
            Text("仅供回顾，不会改写训练组。").font(.footnote).foregroundStyle(Color.muted)
        }.coachPanel()
    }

    @ViewBuilder private var runControls:some View {
        if control.saving {
            ProgressView("正在保存本机录像…").frame(maxWidth:.infinity,minHeight:64)
        } else if control.recording {
            HStack(spacing:9) {
                Button { choosingExercise=true } label: {
                    Label("换动作",systemImage:"arrow.triangle.2.circlepath").coachButton(.ink)
                }.accessibilityIdentifier("switchVideoMovement")
                Button(action:tag) {
                    Label(tagCount==0 ? "标记一组" : "已标 \(tagCount) 组",systemImage:"flag.fill").coachButton(.ink)
                }.accessibilityIdentifier("tagSet")
            }.disabled(control.elapsed <= 0)
            Button { control.stop() } label: {
                Label(control.elapsed>0 ? "结束并保存  "+recordingClock(control.elapsed) : "取消启动",systemImage:"stop.fill").coachButton()
            }.accessibilityIdentifier("saveVideo")
        } else {
            HStack(spacing:12) {
                if control.mode == .camera {
                    Button { gate=CueGate();control.toggleLens() } label: {
                        Image(systemName:"camera.rotate").font(.title3).frame(width:54,height:50)
                            .background(.white,in:RoundedRectangle(cornerRadius:14))
                    }.accessibilityLabel("切换镜头，开始新一轮").accessibilityIdentifier("poseFlip")
                    if control.front && control.frontOptions == .selectable {
                        Button {
                            gate=CueGate()
                            control.setWidest(!control.useWidest)
                        } label: {
                            Text(control.useWidest ? "切回标准" : "切到广角")
                                .font(.subheadline.bold()).frame(minWidth:76,minHeight:50)
                                .background(.white,in:RoundedRectangle(cornerRadius:14))
                        }.accessibilityHint("切换后重新计次").accessibilityIdentifier("poseToggleWidth")
                    }
                }
                Button { control.stop() } label: {
                    Label(control.mode == .camera && !control.preparing ? "停止分析" : "取消",systemImage:"stop.fill").coachButton(.ink)
                }.accessibilityIdentifier("poseStop")
            }
            if control.preparing {
                Button(action:begin) {
                    Label("立即开始",systemImage:"play.fill").coachButton()
                }.accessibilityHint("跳过取景检查和倒计时").accessibilityIdentifier("poseStartNow")
            }
        }
    }

    @ViewBuilder private var selfieControls:some View {
        switch control.frontOptions {
        case .selectable:
            Picker("自拍视野",selection:Binding(get:{ control.useWidest },set:{ control.setWidest($0) })) {
                Text("标准").tag(false)
                Text("优先广角").tag(true)
            }.pickerStyle(.segmented).frame(maxWidth:180)
                .accessibilityIdentifier("poseSelfieWidth")
        case .widest:
            Text("前置超广角").font(.caption).foregroundStyle(Color.muted)
        case .standard:
            Text("仅支持标准前置视野").font(.caption).foregroundStyle(Color.muted)
        case .unavailable:
            Text("未检测到前置镜头").font(.caption).foregroundStyle(Color.muted)
        case .checking:
            EmptyView()
        }
    }

    private var controls:some View {
        VStack(spacing:9) {
            if control.busy { runControls }
            else {
                HStack {
                    Button { clearNotice();control.toggleLens() } label: {
                        Label(control.front ? "前置镜头" : "后置镜头",systemImage:"camera.rotate")
                            .font(.subheadline.bold()).frame(minHeight:32)
                    }.accessibilityIdentifier("poseLens")
                    Spacer()
                    if control.mode == .completed {
                        Button("清除结果") { clearNotice();control.reset() }.font(.subheadline.bold()).accessibilityIdentifier("poseReset")
                    } else if control.front {
                        selfieControls
                    }
                }
                Text("锁屏、离开前台或空间不足会结束").font(.caption).foregroundStyle(Color.muted)
                    .frame(maxWidth:.infinity,alignment:.leading)
                Button { clearNotice();control.startCamera(record:true) } label: {
                    Label("开始录制",systemImage:"record.circle").coachButton()
                }.disabled(videos.current != nil).accessibilityIdentifier("startVideo")
                HStack(spacing:10) {
                    Button { clearNotice();control.startCamera() } label: {
                        Label("只分析不保存",systemImage:"camera").font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:42)
                    }.accessibilityIdentifier("poseCamera")
                    Divider().frame(height:22)
                    Button { choosingMovie=true } label: {
                        Label("分析已有视频",systemImage:"film").font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:42)
                    }.accessibilityIdentifier("poseMovie")
                }
            }
        }.buttonStyle(.plain).padding(.horizontal,16).padding(.vertical,8)
            .frame(maxWidth:660).frame(maxWidth:.infinity).background(.bar)
    }
}

private struct RecordingPicker:View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    let current:String
    let planned:[String]
    let choose:(PoseExercise)->Void
    @State private var query=""
    @State private var onlyRules=false
    private var matches:[Exercise] {
        let result=library.results(query:query,region:nil)
        let filtered=result.filter { !onlyRules || PoseExercise(rawValue:$0.id)?.hasRules == true }
        return filtered.sorted { (planned.firstIndex(of:$0.id) ?? Int.max) < (planned.firstIndex(of:$1.id) ?? Int.max) }
    }
    var body:some View {
        NavigationStack {
            List {
                Toggle("只看有专项规则的动作",isOn:$onlyRules)
                ForEach(matches) { item in
                    if let pose=PoseExercise(rawValue:item.id) {
                        Button {
                            choose(pose)
                            dismiss()
                        } label: {
                            HStack(spacing:12) {
                                item.preview(for:library.model).resizable().scaledToFit().frame(width:54,height:54)
                                VStack(alignment:.leading,spacing:4) {
                                    Text(item.name).font(.headline).foregroundStyle(Color.ink)
                                    Text((planned.contains(item.id) ? "本次训练 · " : "")+(pose.hasRules ? pose.viewHint+" · 专项规则":"仅取景提示")).font(.caption)
                                        .foregroundStyle(pose.hasRules ? Color.muscle : Color.muted)
                                }
                                Spacer()
                                if item.id==current { Image(systemName:"checkmark") }
                            }
                        }.accessibilityIdentifier("recordPick-"+item.id)
                    }
                }
            }.searchable(text:$query,prompt:"动作、部位或器械")
                .navigationTitle("选择动作").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } } }
        }
    }
}
private struct PreparationOverlay:View {
    let phase:CaptureCountdown.Phase
    var body:some View {
        ZStack {
            switch phase {
            case .counting(let count):
                Text(String(count))
                    .font(.system(size:92,weight:.black,design:.rounded))
                    .minimumScaleFactor(0.45).lineLimit(1)
                    .frame(maxWidth:140,maxHeight:140)
                    .background(.black.opacity(0.64),in:Circle())
                    .accessibilityIdentifier("poseCountdown")
            case .guidance(let hint):
                message(hint,icon:"viewfinder")
            case .steady,.ready:
                message("已入镜，请保持位置",icon:"checkmark.circle.fill")
            }
        }.foregroundStyle(.white).padding(10).allowsHitTesting(false)
    }

    private func message(_ text:String,icon:String) -> some View {
        VStack {
            Spacer(minLength:0)
            Label(text,systemImage:icon)
                .font(.title3.bold()).minimumScaleFactor(0.72).lineLimit(3)
                .multilineTextAlignment(.center).padding(12)
                .background(.black.opacity(0.74),in:RoundedRectangle(cornerRadius:14))
                .accessibilityIdentifier("poseSetupHint")
        }
    }
}

private struct PosePreview: View {
    let frame:PoseFrame
    let preparing:Bool
    var body:some View {
        let ratio = CGFloat(frame.image.width)/CGFloat(frame.image.height)
        ZStack {
            Color.black
            Image(decorative:frame.image,scale:1)
                .resizable().scaledToFit()
                .overlay {
                    Canvas { context,size in
                        let color:Color = preparing ? .white : frame.status.quality == .adjust ? .orange : frame.status.quality == .tracking ? .mint : .white.opacity(0.68)
                        let scale = min(size.width/CGFloat(frame.image.width),size.height/CGFloat(frame.image.height))
                        let x = (size.width-CGFloat(frame.image.width)*scale)/2
                        let y = (size.height-CGFloat(frame.image.height)*scale)/2
                        func point(_ p:PosePoint) -> CGPoint { CGPoint(x:x+p.x*scale,y:y+p.y*scale) }
                        for points in [frame.status.skeleton,frame.status.secondarySkeleton] {
                            for (one,two) in PoseJoint.lines {
                                guard let a = points[one],let b = points[two] else { continue }
                                var segment = Path()
                                segment.move(to:point(a))
                                segment.addLine(to:point(b))
                                context.stroke(segment,with:.color(.black.opacity(0.6)),lineWidth:5)
                                context.stroke(segment,with:.color(color),lineWidth:3)
                            }
                            for p in points.values {
                                let center = point(p)
                                let dot = Path(ellipseIn:CGRect(x:center.x-4.5,y:center.y-4.5,width:9,height:9))
                                context.fill(dot,with:.color(.white))
                                context.stroke(dot,with:.color(color),lineWidth:2)
                            }
                        }
                    }
                }
        }.aspectRatio(max(0.85,ratio),contentMode:.fit)
            .clipShape(RoundedRectangle(cornerRadius:18))
            .accessibilityLabel("当前画面与关节点")
    }
}

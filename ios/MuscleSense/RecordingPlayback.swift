import SwiftUI
import AVFoundation

struct RecordingsView:View {
    @Environment(RecordingLibrary.self) private var library
    @State private var query=""
    @State private var exerciseID:String?
    @State private var day:Date?
    @State private var delete:RecordingEntry?
    @State private var failure:String?
    private var movements:[RecordingMark] {
        var seen=Set<String>()
        return library.entries.flatMap(\.exercises).filter { seen.insert($0.exerciseID).inserted }.sorted { $0.name < $1.name }
    }
    private var clips:[RecordingEntry] {
        let key=day.map(BodyDate.string)
        return library.entries.filter { entry in
            (key==nil || entry.day==key) &&
            (exerciseID==nil || entry.exercises.contains { $0.exerciseID==exerciseID }) &&
            (query.isEmpty || entry.day.contains(query) || entry.exercises.contains { $0.name.localizedStandardContains(query) })
        }
    }
    var body:some View {
        Group {
            if library.entries.isEmpty {
                ContentUnavailableView {
                    Label("还没有训练录像",systemImage:"video")
                } description: {
                    Text(library.problem ?? "在「动作纠正」中选择动作，点击「开始录制」。实时分析和导入视频不会自动保存。")
                }
            } else {
                List {
                    Section {
                        HStack(spacing:12) {
                            Menu {
                                Button("全部动作") { exerciseID=nil }
                                ForEach(movements,id:\.exerciseID) { item in
                                    Button(item.name) { exerciseID=item.exerciseID }
                                }
                            } label: {
                                Label(movements.first(where:{$0.exerciseID==exerciseID})?.name ?? "全部动作",systemImage:"line.3.horizontal.decrease")
                                    .font(.subheadline.bold()).lineLimit(1)
                            }
                            Spacer()
                            if day == nil {
                                Button("按日期",systemImage:"calendar") { day=Date() }.buttonStyle(.borderless)
                            } else {
                                DatePicker("日期",selection:Binding(get:{ day ?? Date() },set:{ day=$0 }),displayedComponents:.date).labelsHidden()
                                Button { day=nil } label: { Image(systemName:"xmark.circle.fill") }.buttonStyle(.borderless)
                            }
                        }
                    } footer: {
                        let bytes = library.entries.reduce(Int64(0)){ $0+$1.bytes }
                        Text("共 \(library.entries.count) 段 · \(ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file)) · 仅存本机，删除应用会清除录像。")
                    }
                    if clips.isEmpty { Text("没有匹配的录像").foregroundStyle(Color.muted) }
                    ForEach(clips) { clip in
                        NavigationLink {
                            RecordingReview(id:clip.id)
                        } label: {
                            RecordingRow(clip:clip)
                        }.accessibilityIdentifier("recordingItem").swipeActions {
                            Button("删除",role:.destructive) { delete=clip }
                        }
                    }
                }.searchable(text:$query,prompt:"查找动作或日期")
            }
        }.navigationTitle("训练录像").navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible,for:.navigationBar).toolbar(.hidden,for:.tabBar)
            .task { await library.loadIfNeeded() }
            .alert("删除这段本机录像？",isPresented:Binding(get:{delete != nil},set:{ if !$0 { delete=nil }})) {
                Button("删除录像",role:.destructive) {
                    if let delete {
                        do { try library.remove(delete.id) } catch { failure="删除未完成，请检查设备存储。" }
                    }
                }
                Button("取消",role:.cancel) {}
            } message: { Text("原视频和全部标记会一并删除，训练记录不受影响。") }
            .alert("删除失败",isPresented:Binding(get:{ failure != nil },set:{ if !$0 { failure=nil } })) {
                Button("好"){}
            } message: { Text(failure ?? "") }
    }
}

private struct RecordingRow:View {
    @Environment(RecordingLibrary.self) private var library
    @Environment(\.scenePhase) private var phase
    let clip:RecordingEntry
    @State private var cover:CGImage?
    var body:some View {
        HStack(spacing:14) {
            ZStack(alignment:.bottomTrailing) {
                Color.ink
                if let cover,phase == .active {
                    Image(decorative:cover,scale:1).resizable().scaledToFill().frame(width:92,height:88).clipped()
                } else { Image(systemName:"video").foregroundStyle(.white).frame(maxWidth:.infinity,maxHeight:.infinity) }
                Text(recordingClock(clip.duration)).font(.caption2.bold().monospacedDigit())
                    .padding(5).background(.black.opacity(0.72),in:Capsule()).foregroundStyle(.white).padding(4)
            }.frame(width:92,height:88).clipShape(RoundedRectangle(cornerRadius:13))
            VStack(alignment:.leading,spacing:7) {
                Text(clip.name).font(.headline).lineLimit(2)
                Text(clip.created == .distantPast ? clip.day : clip.created.formatted(date:.abbreviated,time:.shortened))
                    .font(.caption).foregroundStyle(Color.muted)
                Text("\(clip.sets) 个组标记 · \(clip.issues) 次纠正").font(.caption).foregroundStyle(Color.muted)
            }
        }.padding(.vertical,6)
        .task(id:clip.id) {
            let asset=AVURLAsset(url:library.movie(clip.id))
            let snapshots=AVAssetImageGenerator(asset:asset)
            snapshots.maximumSize=CGSize(width:320,height:320)
            snapshots.appliesPreferredTrackTransform=true
            let time=CMTime(seconds:min(1.5,clip.duration/3),preferredTimescale:600)
            let shot=try? await snapshots.image(at:time)
            if !Task.isCancelled { cover=shot?.image }
        }
    }
}

private final class LocalVideoView:UIView {
    override class var layerClass:AnyClass { AVPlayerLayer.self }
    var playerLayer:AVPlayerLayer { layer as! AVPlayerLayer }
}
private struct RecordingSurface:UIViewRepresentable {
    let player:AVPlayer
    func makeUIView(context:Context) -> LocalVideoView {
        let surface=LocalVideoView()
        surface.backgroundColor = .black
        surface.playerLayer.videoGravity = .resizeAspect
        surface.playerLayer.player=player
        return surface
    }
    func updateUIView(_ view:LocalVideoView,context:Context) { view.playerLayer.player=player }
    static func dismantleUIView(_ view:LocalVideoView,coordinator:()) { view.playerLayer.player=nil }
}

struct RecordingReview:View {
    @Environment(RecordingLibrary.self) private var library
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    let id:UUID
    @State private var player=AVPlayer()
    @State private var speed:Float=1
    @State private var scrubbing:Double?
    @State private var removing=false
    @State private var failure=false
    @State private var filter:RecordingMark.Kind?
    @State private var expanded=false
    @State private var duration=0.0
    private var clip:RecordingEntry? { library.entries.first { $0.id==id } }

    private func jump(_ seconds:Double,play:Bool=false) {
        let point=CMTime(seconds:max(0,min(duration,seconds)),preferredTimescale:600)
        player.seek(to:point,toleranceBefore:.zero,toleranceAfter:.zero)
        if play { player.playImmediately(atRate:speed) }
    }
    private var position:Double {
        let seconds=player.currentTime().seconds
        return scrubbing ?? (seconds.isFinite ? max(0,min(duration,seconds)) : 0)
    }
    var body:some View {
        Group {
            if let item=clip {
                GeometryReader { box in
                    VStack(spacing:0) {
                        ZStack {
                            if phase == .active {
                                RecordingSurface(player:player)
                            } else { Color.black }
                            if failure {
                                Text("无法播放这段录像。请确认设备已解锁且文件完整。")
                                    .foregroundStyle(.white).font(.subheadline).padding()
                            }
                        }.frame(maxWidth:.infinity).frame(height:max(85,min(box.size.height-132,box.size.height * (expanded ? 0.76 : 0.41))))
                        TimelineView(.periodic(from:.now,by:0.2)) { _ in
                            playback(item)
                        }
                        if !expanded { marks(item) }
                    }
                }.task(id:id) {
                    duration=item.duration
                    let source=AVURLAsset(url:library.movie(item.id))
                    player.allowsExternalPlayback=false
                    player.isMuted=true
                    do {
                        let valid=try await source.load(.isPlayable)
                        let seconds=try await source.load(.duration).seconds
                        guard valid,seconds.isFinite,seconds>0 else { failure=true;return }
                        if Task.isCancelled { return }
                        duration=seconds
                        player.replaceCurrentItem(with:AVPlayerItem(asset:source))
                    } catch { if !Task.isCancelled { failure=true } }
                }
                .navigationTitle("录像回看").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.topBarTrailing) {
                        Button { player.pause();removing=true } label: { Image(systemName:"trash") }
                            .accessibilityLabel("删除录像").accessibilityIdentifier("removeVideo")
                    }
                }
            }
        }.background(Color.paper)
            .toolbar(.hidden,for:.tabBar).toolbar(.visible,for:.navigationBar)
            .onChange(of:phase) { _,state in if state != .active { player.pause() } }
            .onDisappear { player.pause();player.replaceCurrentItem(with:nil) }
            .alert("删除这段本机录像？",isPresented:$removing) {
                Button("删除录像",role:.destructive) {
                    do { try library.remove(id); dismiss() } catch { failure=true }
                }
                Button("取消",role:.cancel) {}
            } message: { Text("视频与标记会一并删除，训练数据会保留。") }
    }

    private func playback(_ clip:RecordingEntry) -> some View {
        let t=position
        let moving=player.rate > 0
        let clipStart=clip.active(at:t)?.time ?? 0
        let playingEvent=clip.marks.last { $0.time >= clipStart && $0.time <= t && t-$0.time < 3 && ($0.kind == .correction || $0.kind == .framing) }
        return VStack(spacing:6) {
            HStack {
                Text(playingEvent?.message ?? clip.active(at:t)?.name ?? clip.name)
                    .font(.subheadline.bold()).foregroundStyle(playingEvent == nil ? Color.ink : Color.muscle).lineLimit(2)
                Spacer()
                Text(recordingClock(t)+" / "+recordingClock(duration)).font(.caption.monospacedDigit()).foregroundStyle(Color.muted)
            }
            Slider(value:Binding(get:{ position },set:{ scrubbing=$0 }),in:0...max(0.01,duration)) { editing in
                if !editing,let value=scrubbing { jump(value);scrubbing=nil }
            }.accessibilityLabel("录像进度")
            HStack {
                Button {
                    speed = speed == 1 ? 0.5 : speed == 0.5 ? 0.25 : 1
                    if moving { player.rate=speed }
                } label: { Text(speed==1 ? "1×" : speed==0.5 ? "0.5×" : "0.25×").font(.subheadline.bold()).frame(minWidth:50,minHeight:42) }
                .accessibilityIdentifier("recordingSpeed")
                Spacer()
                Button { jump(t-5) } label: { Image(systemName:"gobackward.5").font(.title2).frame(width:44,height:42) }
                Spacer()
                Button {
                    if moving { player.pause() }
                    else {
                        if t>=duration-0.08 { jump(0) }
                        player.playImmediately(atRate:speed)
                    }
                } label: {
                    Image(systemName:moving ? "pause.fill":"play.fill").font(.title2).foregroundStyle(.white).frame(width:46,height:46)
                        .background(Color.muscle,in:Circle())
                }.accessibilityLabel(moving ? "暂停录像":"播放录像").accessibilityIdentifier("playRecording")
                Spacer()
                Button { jump(t+5) } label: { Image(systemName:"goforward.5").font(.title2).frame(width:44,height:42) }
                Spacer()
                Button { expanded.toggle() } label: {
                    Image(systemName:expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                        .font(.title3).frame(width:44,height:42)
                }.accessibilityLabel(expanded ? "显示标记":"放大录像")
            }.buttonStyle(.plain)
        }.padding(.horizontal,16).padding(.vertical,10).background(Color.white).disabled(failure)
    }

    private func marks(_ item:RecordingEntry) -> some View {
        let list=item.marks.filter { filter == nil || $0.kind==filter }
        return ScrollView {
            LazyVStack(alignment:.leading,spacing:10) {
                HStack {
                    Text("时间标记").font(.headline)
                    Spacer()
                    Menu {
                        Button("全部") { filter=nil }
                        Button("动作切换") { filter = .exercise }
                        Button("组标记") { filter = .set }
                        Button("计次") { filter = .repetition }
                        Button("纠正提示") { filter = .correction }
                        Button("取景提示") { filter = .framing }
                    } label: { Label("筛选",systemImage:"line.3.horizontal.decrease").font(.subheadline) }
                }
                if let note=item.note { Text(note).font(.footnote).foregroundStyle(Color.muted) }
                if list.isEmpty { Text("当前类型没有标记").font(.subheadline).foregroundStyle(Color.muted) }
                ForEach(list) { event in
                    Button {
                        let lead = event.kind == .correction || event.kind == .framing || event.kind == .repetition ? 1.5 : 0
                        jump(event.time-lead,play:true)
                    } label: {
                        HStack(spacing:12) {
                            Text(recordingClock(event.time)).font(.subheadline.bold().monospacedDigit())
                                .foregroundStyle(Color.muscle)
                            VStack(alignment:.leading,spacing:3) {
                                Text(title(event)).font(.caption).foregroundStyle(Color.muted)
                                Text(event.label).font(.subheadline.bold()).multilineTextAlignment(.leading)
                            }
                            Spacer()
                            Image(systemName:"play.circle").foregroundStyle(Color.muted)
                        }.padding(13).background(.white,in:RoundedRectangle(cornerRadius:14))
                    }.buttonStyle(.plain).accessibilityIdentifier("mark-"+event.kind.rawValue)
                }
                Text("点标记即可跳转。计次、纠正和取景提示从标记前 1.5 秒开始播放。识别可能有误，请结合画面判断。")
                    .font(.footnote).foregroundStyle(Color.muted)
            }.padding(16)
        }
    }
    private func title(_ event:RecordingMark) -> String {
        switch event.kind {
        case .exercise: "动作开始"
        case .set: "手动标记"
        case .repetition: "自动计次"
        case .correction: event.name+" · 纠正提示"
        case .framing: event.name+" · 取景提示"
        }
    }
}

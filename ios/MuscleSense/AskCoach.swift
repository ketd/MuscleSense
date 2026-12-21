import SwiftUI

struct CoachTools:View {
    var body: some View {
        HStack(spacing:12) {
            NavigationLink { AskCoach() } label: {
                tile("问私教","训练与发力","bubble.left.and.bubble.right.fill",dark:true)
            }.accessibilityIdentifier("askCoach")
            NavigationLink { PoseCoach(initial:nil) } label: {
                tile("动作纠正","连续录制与回看","viewfinder",dark:false)
            }.accessibilityIdentifier("poseCoach")
        }.buttonStyle(.plain)
    }

    private func tile(_ title:String,_ subtitle:String,_ image:String,dark:Bool) -> some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Image(systemName:image).font(.title3.bold()).foregroundStyle(Color.muscle)
                Spacer()
                Image(systemName:"arrow.up.right").font(.footnote.bold()).opacity(0.55)
            }.padding(.bottom,6)
            Text(title).font(.title3.bold())
            Text(subtitle).font(.footnote).opacity(0.75)
        }.padding(17).foregroundStyle(dark ? Color.white : Color.ink)
            .background(dark ? Color.ink : .white,in:RoundedRectangle(cornerRadius:20))
    }
}

private enum CoachSource:String,CaseIterable {
    case system = "设备模型"
    case custom = "自定义服务"
    case guide = "动作资料"
}

private struct PendingChat:Identifiable {
    let id=UUID()
    let endpoint:CoachEndpoint
    let question:String
    let messages:[ChatLine]
    let notes:TechniqueNotes?
}

struct AskCoach:View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(CoachStore.self) private var coach
    @State private var mode:CoachSource = CoachModel.unavailable == nil ? .system : .guide
    @AppStorage(ProcessInfo.processInfo.arguments.contains("-isolatedCoach") ? "testCoachEndpoint" : "coachEndpoint") private var address = ""
    @AppStorage(ProcessInfo.processInfo.arguments.contains("-isolatedCoach") ? "testCoachModel" : "coachModel") private var model = ""
    @State private var token = ""
    @State private var question = ""
    @State private var thread:[ChatLine] = []
    @State private var busy:Task<Void,Never>?
    @State private var failure:String?
    @State private var configure=false
    @State private var chooser=false
    @State private var selection:String?
    @State private var includePlan=false
    @State private var preview:PendingChat?
    @FocusState private var typing:Bool

    init(initial:String? = nil) { _selection = State(initialValue:initial) }

    private var movement:Exercise? {
        let id = selection ?? coach.agenda(coach.today)?.moves.first?.exerciseID ?? "squat"
        return library.exercises.first { $0.id == id }
    }
    private var plan:String {
        (coach.agenda(coach.today)?.moves ?? []).compactMap { move in
            library.exercises.first(where:{ $0.id == move.exerciseID }).map { $0.name+" "+move.dose }
        }.joined(separator:"、")
    }
    private var prompts:[String] {
        guard let move = movement else { return [] }
        return ["\(move.name)怎么找到发力感？","\(move.name)最容易犯什么错误？","\(move.name)的动作步骤是什么？"]
    }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Button { configure = true } label: {
                    Label(mode.rawValue,systemImage:mode == .guide ? "book.closed" : mode == .custom ? "network" : "iphone")
                        .font(.subheadline.bold())
                }.accessibilityIdentifier("chatSettings").disabled(busy != nil)
                Spacer()
                Button("清空对话") { clear() }.disabled(thread.isEmpty || busy != nil).font(.subheadline)
            }.padding(.horizontal,18).padding(.vertical,12)
            Divider()
            conversation
            composer
        }.background(Color.paper)
        .navigationTitle("问私教").navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden,for:.tabBar)
        .onDisappear { busy?.cancel();busy=nil }
        .sheet(isPresented:$configure) {
            CoachConnection(mode:mode,address:address,model:model,token:token) { next,url,name,secret in
                if next != mode || address != url || model != name { clear() }
                mode=next;token=secret
                if next == .custom { address=url;model=name }
            }
        }
        .sheet(isPresented:$chooser) {
            ChatPicker(selection:$selection)
        }
        .sheet(item:$preview) { info in
            NavigationStack {
                List {
                    Section {
                        Text(info.endpoint.url.absoluteString).font(.footnote).textSelection(.enabled)
                        LabeledContent("模型",value:info.endpoint.model)
                        Text("仅在确认后向此地址发送下列文字。请检查是否包含个人信息。").font(.footnote)
                    }
                    ForEach(info.messages) { item in
                        Section(item.role == "system" ? "教练指令" : item.role == "user" ? "提问与附带资料" : "上文回答") {
                            Text(item.content).font(.subheadline)
                        }
                    }
                }.navigationTitle("确认发送内容").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement:.cancellationAction) { Button("取消") { preview=nil } } }
                    .safeAreaInset(edge:.bottom) {
                        Button {
                            preview=nil
                            run(info.question,messages:info.messages,endpoint:info.endpoint,notes:info.notes)
                        } label: { Text("确认发送").coachButton() }.padding().background(.bar)
                            .accessibilityIdentifier("chatConfirm")
                    }
            }
        }
    }

    private var conversation:some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    if let move = movement {
                        Button { typing=false;chooser=true } label: {
                            HStack(spacing:12) {
                                move.preview(for:library.model).resizable().scaledToFit().frame(width:66,height:66).clipShape(RoundedRectangle(cornerRadius:14))
                                VStack(alignment:.leading,spacing:6) {
                                    Text(move.name).font(.headline)
                                    Text(move.muscle).font(.footnote).foregroundStyle(Color.muted)
                                }
                                Spacer()
                                Text("换动作").font(.subheadline.bold()).foregroundStyle(Color.muscle)
                            }.coachPanel()
                        }.buttonStyle(.plain).disabled(busy != nil)
                    }
                    if thread.isEmpty {
                        intro
                        if mode != .guide || movement != nil {
                            ForEach(Array(prompts.enumerated()),id:\.offset) { i,example in
                                Button { question=example;submit() } label: {
                                    HStack {
                                        Text(example).font(.subheadline.weight(.medium)).multilineTextAlignment(.leading)
                                        Spacer()
                                        Image(systemName:"arrow.up.right").font(.caption.bold()).foregroundStyle(Color.muscle)
                                    }.padding(14).background(.white,in:RoundedRectangle(cornerRadius:15))
                                }.buttonStyle(.plain).accessibilityIdentifier("chatPrompt\(i)")
                            }
                        }
                    }
                    ForEach(thread) { line in
                        let user = line.role=="user"
                        VStack(alignment:.leading,spacing:6) {
                            if !user { Text(line.label ?? (mode == .guide ? "本地动作资料" : "模型回答 · 请核对")).font(.caption.bold()).foregroundStyle(Color.muted) }
                            Text(line.content).textSelection(.enabled).lineSpacing(5)
                                .accessibilityIdentifier(user ? "promptText" : "answerText")
                                .foregroundStyle(user ? Color.white : Color.ink)
                                .padding(15).background(user ? Color.ink : Color.white,in:RoundedRectangle(cornerRadius:18))
                        }.frame(maxWidth:.infinity,alignment:user ? .trailing : .leading)
                            .accessibilityIdentifier(user ? "chatQuestion" : "chatReply")
                    }
                    if let failure { Text(failure).foregroundStyle(Color.red).font(.subheadline) }
                    if busy != nil { ProgressView("正在生成回答…").frame(maxWidth:.infinity) }
                    Color.clear.frame(height:1).id("bottom")
                }.padding(18)
            }.scrollDismissesKeyboard(.interactively)
                .onChange(of:thread.count) { _,_ in withAnimation { proxy.scrollTo("bottom") } }
                .onChange(of:failure) { _,msg in if msg != nil { proxy.scrollTo("bottom") } }
        }
    }
    private var intro:some View {
        VStack(alignment:.leading,spacing:9) {
            Text(mode == .guide ? "从动作要点开始" : "今天想练好什么？").font(.title2.bold())
            Text(mode == .guide ? "当前查阅动作库原文。可以切换到设备模型，或连接自己的模型服务进行对话。" : "动作技术问题由模型从动作资料中挑选原文。训练安排可以附上今日动作和组次。不会自动发送健康数据、笔记或视频。")
                .font(.subheadline).lineSpacing(3).foregroundStyle(Color.muted)
            if mode == .guide {
                Button("设置大模型",systemImage:"slider.horizontal.3") { configure=true }.font(.subheadline.bold())
            }
        }
    }
    private var composer:some View {
        VStack(alignment:.leading,spacing:10) {
            if !plan.isEmpty && mode != .guide {
                Toggle("附上今日动作和组次",isOn:$includePlan).font(.footnote)
                if includePlan { Text(plan).font(.caption).foregroundStyle(Color.muted).lineLimit(3) }
            }
            HStack(alignment:.bottom,spacing:10) {
                TextField(mode == .guide ? "输入动作名或发力、步骤、错误" : "输入训练问题",text:$question,axis:.vertical)
                    .lineLimit(1...4).focused($typing).padding(12).background(Color.paper,in:RoundedRectangle(cornerRadius:14))
                    .accessibilityIdentifier("chatInput")
                    .onChange(of:question) { _,q in if q.count>800 { question=String(q.prefix(800)) } }
                if let task=busy {
                    Button {
                        task.cancel();busy=nil
                        if thread.last?.role == "user" {
                            let unsent = thread.removeLast()
                            if question.isEmpty { question=unsent.content }
                        }
                    } label: {
                        Image(systemName:"stop.fill").frame(width:46,height:46).background(Color.ink,in:Circle()).foregroundStyle(.white)
                    }.accessibilityLabel("停止生成")
                } else {
                    Button(action:submit) {
                        Image(systemName:"arrow.up").font(.title3.bold()).frame(width:46,height:46).background(Color.muscle,in:Circle()).foregroundStyle(.white)
                    }.accessibilityIdentifier("sendChat").accessibilityLabel("发送")
                        .disabled(question.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            }
            Text(mode == .guide ? "动作资料检索 · 不调用大模型" : "离开后清除对话 · 仅供训练参考，不做诊断").font(.caption).foregroundStyle(Color.muted)
        }.padding(.horizontal,16).padding(.vertical,12).background(.white)
    }

    private func clear() { thread=[];failure=nil;includePlan=false }
    private func submit() {
        let q=question.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !q.isEmpty, busy == nil else { return }
        typing=false; failure=nil
        if ["疼","痛","麻木","受伤","眩晕","晕厥","胸闷","损伤"].contains(where:q.contains) {
            thread += [ChatLine("user",q,label:"本地安全提示"),ChatLine("assistant","请先暂停训练。仅凭文字无法判断原因，请向合适的专业人员寻求评估。",label:"本地安全提示")]
            question="";return
        }
        let explicit=library.exercises.filter { q.contains($0.name) }.max { $0.name.count<$1.name.count }
        if let explicit { selection=explicit.id }
        let move=explicit ?? movement
        if mode == .guide {
            guard let m=move else { return }
            let answer:String
            if q.contains("错") || q.contains("注意") { answer=m.name+"\n"+m.mistake }
            else if q.contains("步骤") || q.contains("怎么做") { answer=([m.name]+m.steps.enumerated().map { "\($0.offset+1). \($0.element)" }).joined(separator:"\n") }
            else if explicit != nil || q.contains("发力") || q.contains("要点") {
                answer=[m.name+" · "+m.muscle,m.cue,"常见错误",m.mistake].joined(separator:"\n")
            } else {
                answer="资料模式仅支持所选动作的发力、步骤和常见错误。请点上方「动作资料」配置大模型，再提出其他训练问题。"
            }
            thread += [ChatLine("user",q),ChatLine("assistant",answer)]
            question="";return
        }
        let reference=explicit.map { "提及动作 "+$0.name+"（"+$0.muscle+"）" } ?? ""
        let notes:TechniqueNotes? = move.flatMap { item in
            guard TechniqueNotes.applies(q) else { return nil }
            return TechniqueNotes(title:item.name+"（"+item.muscle+"）",lines:[item.cue]+item.steps+[item.mistake])
        }
        let payload=notes?.request(q) ?? CoachModel.messages(question:q,reference:reference,context:includePlan && !plan.isEmpty ? "今日计划 "+plan : "",history:thread.filter { $0.label != "本地安全提示" })
        if mode == .custom {
            do {
                let endpoint=try CoachEndpoint(address:address,model:model,secret:token)
                preview=PendingChat(endpoint:endpoint,question:q,messages:payload,notes:notes)
            } catch { failure=error.localizedDescription }
        } else { run(q,messages:payload,endpoint:nil,notes:notes) }
    }

    private func run(_ q:String,messages:[ChatLine],endpoint:CoachEndpoint?,notes:TechniqueNotes?) {
        question=""
        thread.append(ChatLine("user",q))
        busy=Task {
            do {
                let response:String
                if let endpoint { response=try await endpoint.answer(messages) }
                else { response=try await CoachModel.local(messages) }
                guard !Task.isCancelled else { return }
                thread.append(notes?.answer(response,question:q) ?? ChatLine("assistant",response.replacingOccurrences(of:"**",with:"")))
            } catch {
                guard !Task.isCancelled else { return }
                if thread.last?.role == "user" { thread.removeLast() }
                if question.isEmpty { question=q }
                failure=(error as? CoachError)?.reason ?? (endpoint == nil ? "设备模型未能作答，请缩短问题或检查系统模型是否可用。" : "连接失败。请检查服务地址、证书与网络，未自动重试。")
            }
            busy=nil
        }
    }
}

private struct ChatPicker:View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Binding var selection:String?
    @State private var search=""
    var body:some View {
        NavigationStack {
            List(library.results(query:search,region:nil)) { e in
                Button {
                    selection=e.id;dismiss()
                } label: {
                    HStack {
                        e.preview(for:library.model).resizable().scaledToFit().frame(width:57,height:57)
                        Text(e.name).foregroundStyle(Color.ink)
                        Spacer()
                        Text(e.region).font(.footnote).foregroundStyle(Color.muted)
                    }
                }
            }.searchable(text:$search,prompt:"动作、肌肉或器械").navigationTitle("选择动作").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } } }
        }
    }
}

private struct CoachConnection:View {
    @Environment(\.dismiss) private var dismiss
    @State var mode:CoachSource
    @State var address:String
    @State var model:String
    @State var token:String
    let saved:(CoachSource,String,String,String)->Void
    private var issue:String? {
        if mode == .system { return CoachModel.unavailable }
        if mode == .custom {
            do { _ = try CoachEndpoint(address:address,model:model,secret:token) }
            catch { return error.localizedDescription }
        }
        return nil
    }
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(CoachSource.allCases,id:\.self) { option in
                        Button {
                            mode=option
                        } label: {
                            HStack {
                                Text(option.rawValue).foregroundStyle(Color.ink)
                                Spacer()
                                if option == mode { Image(systemName:"checkmark").bold() }
                            }.contentShape(Rectangle())
                        }
                    }
                } header: { Text("回答方式") }
                if mode == .custom {
                    Section {
                        TextField("完整 Chat Completions 地址",text:$address).keyboardType(.URL).textInputAutocapitalization(.never)
                            .autocorrectionDisabled().onChange(of:address) { _,_ in token="" }
                            .accessibilityIdentifier("chatAddress")
                        TextField("模型名称",text:$model).textInputAutocapitalization(.never).autocorrectionDisabled()
                            .accessibilityIdentifier("chatModel")
                        SecureField("访问令牌（如需要）",text:$token).textContentType(.password)
                        Button("使用本机测试地址") {
                            address="http://127.0.0.1:18089/v1/chat/completions";model="muscle-coach";token=""
                        }
                    } footer: {
                        Text("请使用你信任的 HTTPS 服务或本机回环地址。模型名与地址只保存在本机，令牌仅本次对话有效。外部服务可能保留你确认发送的文字。")
                    }
                } else if mode == .system {
                    Section { Text("使用 Apple 设备端语言模型。需要系统支持、已开启 Apple 智能，并且中文模型可用。") }
                } else { Section { Text("从内置动作库查找发力提示、步骤和常见错误，可离线使用。") } }
                if let issue { Text(issue).font(.footnote).foregroundStyle(Color.red) }
            }.navigationTitle("私教设置").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("使用") { saved(mode,address,model,mode == .custom ? token : "");dismiss() }
                            .disabled(issue != nil).accessibilityIdentifier("useCoach")
                    }
                }
        }
    }
}

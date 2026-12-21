import SwiftUI
import UniformTypeIdentifiers
import QuickLook
import PhotosUI

struct BodyEditor: View {
    @Environment(BodyStore.self) private var store
    @Environment(CoachStore.self) private var coach
    @Environment(\.dismiss) private var dismiss
    @State var record:BodyRecord
    @State private var text:[String:String] = [:]
    @State private var loaded = false
    @State private var panel = "常用"
    @State private var query = ""
    @State private var newName = ""
    @State private var newUnit = ""
    @State private var problem:String?
    @State private var choosing = false
    @State private var addition:BodyFile?
    @State private var photo:PhotosPickerItem?
    @State private var loading = false
    @State private var preview:URL?
    @FocusState private var focus:String?

    private var fields:[BodyMetric] {
        if !query.isEmpty {
            return store.metrics.filter { m in
                ([m.name,m.id]+m.aliases).contains { $0.localizedStandardContains(query) }
            }
        }
        switch panel {
        case "常用": return ["weight","height","fatPct","muscle","waist","hip"].compactMap(store.metric)
        case "已填": return store.metrics.filter { !(text[$0.id] ?? "").isEmpty }
        default: return store.metrics.filter { $0.group == panel }
        }
    }
    private var custom:[BodyMetric] { text.keys.sorted().compactMap(BodyMetric.custom) }
    private var count:Int { text.values.filter { !$0.isEmpty }.count }
    private var prior:BodyRecord? { store.records.first { $0.id == record.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("测量日期",selection:Binding(get:{ BodyDate.date(record.date) ?? .now },
                        set:{ record.date = BodyDate.string($0) }),in:BodyDate.date("1900-01-01")! ... Date.now,displayedComponents:.date)
                    HStack {
                        TextField("来源或仪器名称",text:$record.source)
                        Menu("常用来源") {
                            ForEach(["手动测量","健身房","InBody","医院","DXA","家用体脂秤"],id:\.self) { name in
                                Button(name) { record.source = name }
                            }
                        }
                    }
                    TextField("备注，如测量位置、型号或条件",text:$record.note,axis:.vertical).lineLimit(1...4)
                }
                reports
                Section {
                    NavigationLink {
                        TapeEditor(text:$text)
                    } label: {
                        Label("3D 记录身体围度",systemImage:"figure.arms.open").foregroundStyle(Color.muscle)
                    }.accessibilityIdentifier("measure3D")
                    Picker("选择指标",selection:$panel) {
                        ForEach(["常用","已填"]+store.groups+["自定义"],id:\.self) { Text($0) }
                    }.onChange(of:panel) { _,_ in query = "" }
                    HStack {
                        Image(systemName:"magnifyingglass").foregroundStyle(Color.muted)
                        TextField("搜索全部指标或缩写",text:$query).autocorrectionDisabled()
                        if !query.isEmpty { Button { query = "" } label: { Image(systemName:"xmark.circle.fill") }.buttonStyle(.plain) }
                    }
                    ForEach(fields) { m in
                        ValueField(metric:m,text:$text).focused($focus,equals:m.id)
                    }
                    if fields.isEmpty && panel != "自定义" {
                        Text(query.isEmpty ? "暂未填写数值" : "无匹配指标，可选择下方自定义项目。").foregroundStyle(Color.muted)
                    }
                } header: { Text("已填 \(count) 项") }
                footer: { Text("只填报告中有的数值。请核对单位和测量部位，T 值和 Z 值可以输入负数。") }
                Section("自定义指标") {
                    ForEach(custom) { m in
                        ValueField(metric:m,text:$text)
                            .swipeActions { Button("移除",role:.destructive) { text.removeValue(forKey:m.id) } }
                    }
                    HStack {
                        TextField("项目名称",text:$newName)
                        TextField("单位",text:$newUnit).frame(width:90)
                    }
                    Button("添加项目",systemImage:"plus") {
                        let name = newName.trimmingCharacters(in:.whitespacesAndNewlines)
                        let unit = newUnit.trimmingCharacters(in:.whitespacesAndNewlines)
                        let key = "自定义:"+name+"["+unit+"]"
                        guard BodyMetric.custom(key) != nil, text[key] == nil else {
                            problem = "请检查项目是否重复。名称最多 40 字，单位最多 20 字，不能含英文逗号及方括号。";return
                        }
                        text[key] = ""
                        newName = "";newUnit = ""
                    }.disabled(newName.isEmpty)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(prior == nil ? "记录测量" : "编辑测量").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("保存",action:save).disabled(loading).accessibilityIdentifier("saveReading")
                }
            }
        }
        .interactiveDismissDisabled()
        .onAppear {
            if loaded { return }
            loaded = true
            text = record.values.mapValues { String($0).replacingOccurrences(of:"\\.0$",with:"",options:.regularExpression) }
        }
        .alert("请检查输入",isPresented:Binding(get:{ problem != nil },set:{ if !$0 { problem = nil } })) {
            Button("好",role:.cancel) {}
        } message: { Text(problem ?? "") }
        .fileImporter(isPresented:$choosing,allowedContentTypes:[.pdf,.png,.jpeg,.heic,.heif]) { result in
            guard case let .success(url) = result else { return }
            loading = true
            Task {
                defer { loading = false }
                do {
                    let file = try await Task.detached { try BodyFile.load(url,limit:10*1024*1024) }.value
                    guard BodyStore.fileTypes.contains(file.ext) else { throw BodyFailure(reason:"请选择 PDF、JPEG、PNG 或 HEIC 文件。") }
                    addition = file
                } catch { problem = error.localizedDescription }
            }
        }
        .onChange(of:photo) { _,item in
            guard let item else { return }
            loading = true
            Task {
                defer { loading = false; photo = nil }
                do {
                    guard let data = try await item.loadTransferable(type:Data.self), data.count <= 10*1024*1024,
                          let src = CGImageSourceCreateWithData(data as CFData,nil),
                          let type = CGImageSourceGetType(src) as String?,let ext = UTType(type)?.preferredFilenameExtension,
                          BodyStore.fileTypes.contains(ext) else { throw BodyFailure(reason:"请选择 10 MB 内的 JPEG、PNG 或 HEIC 照片。") }
                    addition = BodyFile(data:data,ext:ext)
                } catch { problem = error.localizedDescription }
            }
        }
        .quickLookPreview($preview)
    }

    private var reports: some View {
        Section {
            HStack {
                Button("附报告文件",systemImage:"paperclip") { choosing = true }.buttonStyle(.borderless)
                Spacer()
                PhotosPicker(selection:$photo,matching:.images,preferredItemEncoding:.current) {
                    Label("选照片",systemImage:"photo")
                }.buttonStyle(.borderless)
            }.disabled(loading)
            if loading { ProgressView() }
            if let file = addition {
                Label("待保存 · \(file.ext.uppercased()) · \(file.data.count / 1024) KB",systemImage:"doc.fill")
                    .font(.subheadline)
            } else if let file = store.file(record.attachment) {
                Button("查看报告原件") { preview = file }
            }
            if addition != nil || record.attachment != nil {
                Button("移除此附件",role:.destructive) { addition = nil; record.attachment = nil }
            }
        } footer: { Text("可附一份 PDF 或照片，最多 10 MB。仅保存原件，请另填至少一项数值。") }
    }

    private func save() {
        var revised = record
        var changes:[String:Double] = [:]
        for (key,raw) in text where !raw.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
            guard let metric = store.metric(key),let number = bodyValue(raw),metric.accepts(number) else {
                problem = "请检查「\(store.metric(key)?.name ?? key)」的数值和单位。"
                panel = store.metric(key)?.group ?? "已填"
                focus = key
                return
            }
            changes[key] = number
        }
        if !newName.isEmpty || !newUnit.isEmpty { problem = "请先添加自定义项目，或清空名称和单位。";return }
        revised.values = changes
        if revised.source.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { revised.source = "手动测量" }
        if revised.inputs == nil || prior?.date != revised.date { revised.inputs = coach.profile.bodyInputs(on:revised.date) }
        do { try store.save(revised,fileData:addition); dismiss() }
        catch { problem = error.localizedDescription }
    }
}

private struct ValueField: View {
    let metric:BodyMetric
    @Binding var text:[String:String]
    var body:some View {
        HStack {
            Text(metric.name).fixedSize(horizontal:false,vertical:true)
            Spacer()
            TextField("选填",text:Binding(get:{text[metric.id] ?? ""},set:{text[metric.id] = $0}))
                .multilineTextAlignment(.trailing).frame(maxWidth:108)
                .keyboardType(metric.min < 0 ? .numbersAndPunctuation : .decimalPad)
                .accessibilityLabel(metric.name).accessibilityIdentifier("value-"+metric.id)
            if !metric.suffix.isEmpty { Text(metric.suffix).font(.subheadline).foregroundStyle(Color.muted) }
        }
    }
}

struct TapeEditor: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(BodyStore.self) private var store
    @Binding var text:[String:String]
    @State private var part = "waist"
    @State private var selected:Muscle?
    private let regions = [("neck","颈",47),("chest","胸",24),("shoulder","肩",1),("arm","上臂",53),
                           ("forearm","前臂",60),("waist","腰",42),("hip","臀",84),("thigh","大腿",9),("calf","小腿",96)]
    private func region(_ id:Int) -> String {
        switch id {
        case 1...7,28: return "shoulder"
        case 9...22,89:return "thigh"
        case 37,41...46,87,88:return "waist"
        case 47...52:return "neck"
        case 53...59:return "arm"
        case 60...83:return "forearm"
        case 84...95:return "hip"
        case 96...109:return "calf"
        default:return "chest"
        }
    }
    private var instruction:String {
        switch part {
        case "waist":return "自然呼气后，在肋骨下缘和髋骨上缘之间的中点水平绕一圈。"
        case "hip":return "经臀部最突出位置水平绕一圈。"
        case "arm":return "手臂自然放松，记录肩与肘之间同一位置的围度。"
        case "forearm","calf":return "测量最粗的位置，左右分别填写。"
        case "thigh":return "记录固定测量位置，左右腿保持相同姿势。"
        case "chest":return "自然呼吸，软尺水平绕过胸部最突出的位置。"
        case "neck":return "平视前方，软尺轻贴颈部，避免收紧。"
        default:return "手臂放松，软尺水平绕过两侧肩部。"
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                HStack { ModelPicker(); Spacer(); Text("点模型或选择部位").font(.subheadline).foregroundStyle(Color.muted) }
                MuscleAtlas(selected:selected) { id in
                    guard let id else { return }
                    selected = library.muscles.first { $0.id == id }
                    part = region(id)
                }.frame(height:315)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:8) {
                    ForEach(regions,id:\.0) { item in
                        Button {
                            part = item.0
                            selected = library.muscles.first { $0.id == item.2 }
                        } label: {
                            Text(item.1).font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:38)
                                .foregroundStyle(part == item.0 ? Color.white : Color.ink)
                                .background(part == item.0 ? Color.muscle : Color.paper,in:Capsule())
                        }.accessibilityIdentifier("tape-"+item.0)
                    }
                }
                Text(instruction).font(.subheadline).foregroundStyle(Color.muted).lineSpacing(4)
                ForEach([part,part+"L",part+"R"].compactMap(store.metric)) { m in
                    ValueField(metric:m,text:$text).padding().background(Color.paper,in:RoundedRectangle(cornerRadius:14))
                }
                Text("高亮用于选择部位。请用软尺测量，返回记录页后统一保存。").font(.footnote).foregroundStyle(Color.muted)
            }.padding(18)
        }.navigationTitle("3D 身体围度").navigationBarTitleDisplayMode(.inline)
            .onAppear { if selected == nil { selected = library.muscles.first { $0.id == 42 } } }
    }
}

import SwiftUI
import UniformTypeIdentifiers
import PDFKit

private struct MeasurementsCSV: FileDocument {
    static let readableContentTypes:[UTType] = [.commaSeparatedText]
    let data: Data
    init(_ data:Data) { self.data = data }
    init(configuration:ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration:WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents:data) }
}

struct BodyExport: View {
    @Environment(BodyStore.self) private var store
    @State private var document:MeasurementsCSV?
    @State private var showing = false
    @State private var confirm = false
    @State private var failure:String?
    @State private var name = ""
    private func prepare(_ template:Bool) {
        name = template ? "肌感体测模板" : "肌感体测-"+BodyDate.today
        document = MeasurementsCSV(BodyImport.csv(template ? [] : store.records,metrics:store.metrics))
        showing = true
    }
    var body: some View {
        Menu {
            Button("保存 CSV 模板",systemImage:"doc.badge.plus") { prepare(true) }
            Button("导出全部记录",systemImage:"square.and.arrow.up") { confirm = true }
                .disabled(store.records.isEmpty)
        } label: { Image(systemName:"square.and.arrow.up") }.accessibilityLabel("导出数据与模板")
            .alert("导出 \(store.records.count) 份记录？",isPresented:$confirm) {
                Button("取消",role:.cancel) {}
                Button("选择保存位置") { prepare(false) }
            } message: { Text("CSV 含测量值、日期、来源和备注，不含附件和推算值。文件未加密，请妥善保管。") }
            .fileExporter(isPresented:$showing,document:document,contentType:.commaSeparatedText,defaultFilename:name) { result in
                if case let .failure(error) = result { failure = error.localizedDescription }
                document = nil
            }
            .alert("导出失败",isPresented:Binding(get:{failure != nil},set:{ if !$0 { failure = nil } })) {
                Button("知道了",role:.cancel) {}
            } message: { Text(failure ?? "") }
    }
}

struct BodyImportView: View {
    @Environment(BodyStore.self) private var store
    @Environment(CoachStore.self) private var coach
    @Environment(\.dismiss) private var dismiss
    let onSuccess:(Int)->Void
    @State private var text = ""
    @State private var selection = false
    @State private var source = "导入"
    @State private var day = Date.now
    @State private var failure:String?
    @State private var busy = false
    @State private var result:BodyImportResult?
    @State private var excluded:Set<UUID> = []
    @State private var duplicates = 0
    @State private var expanded:Set<UUID> = []
    @State private var fromPDF = false
    @State private var file:BodyFile?
    @State private var filename = ""
    @State private var confirmed = false
    private var types:[UTType] {
        [.commaSeparatedText,.tabSeparatedText,.plainText,.pdf,
         UTType(filenameExtension:"xlsx") ?? .spreadsheet,UTType(filenameExtension:"tsv") ?? .text]
    }

    var body:some View {
        NavigationStack {
            Group {
                if let result { preview(result) }
                else { intake }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(result == nil ? "导入体测数据" : "核对测量结果").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button(result == nil ? "取消" : "返回") {
                        if result == nil { dismiss() }
                        else { result = nil; excluded = []; confirmed = false }
                    }
                }
            }
            .fileImporter(isPresented:$selection,allowedContentTypes:types) { response in
                if case let .success(url) = response { selectFile(url) }
            }
            .alert("未能导入",isPresented:Binding(get:{ failure != nil },set:{ if !$0 { failure = nil } })) {
                Button("知道了",role:.cancel) {}
            } message: { Text(failure ?? "") }
        }.interactiveDismissDisabled(busy || result != nil)
    }

    private var intake:some View {
        Form {
            Section {
                Button("选择文件",systemImage:"folder") { selection = true }.accessibilityIdentifier("chooseTable")
                if file != nil {
                    HStack {
                        Text(filename).lineLimit(2)
                        Spacer()
                        Button("移除") { file = nil; filename = "" }
                    }
                }
            } footer: {
                Text("CSV、TSV、TXT、XLSX 首个工作表，最多 5 MB、500 份。文字型 PDF 会先提取文字供你校对。扫描件或照片可在「记一次」附原件。")
            }
            if file == nil {
                Section {
                    if fromPDF {
                        Text("请核对提取顺序，删除姓名、参考区间和多余文字，再预览。不会自动保存 PDF。").font(.footnote).foregroundStyle(.orange)
                    }
                    TextField("体重 72.5 kg\n体脂率 19.5 %\n骨骼肌量 31 kg",text:$text,axis:.vertical)
                        .lineLimit(4...12).autocorrectionDisabled().textInputAutocapitalization(.never)
                        .accessibilityIdentifier("bodyText")
                    if text.isEmpty {
                        Button("填入格式示例") {
                            text = "日期,来源,体重(kg),体脂率(%),骨骼肌量(kg),腰围(cm)\n2025-03-01,示例数据,72.6,19.2,31.2,83\n2025-04-01,示例数据,71.5,18.4,31.5,81"
                        }.accessibilityIdentifier("bodyExample")
                    } else { Button("清空文字") { text = "";fromPDF = false } }
                } header: { Text("或粘贴数据") }
                footer: { Text("可粘贴表格，或每行写「项目 数值 单位」。自定义列名用「自定义:名称[单位]」。没写单位时按指标默认单位读取，请核对预览。") }
            }
            Section {
                DatePicker("测量日期",selection:$day,in:BodyDate.date("1900-01-01")! ... Date.now,displayedComponents:.date)
                HStack { Text("来源"); TextField("机构或设备",text:$source).multilineTextAlignment(.trailing) }
            } header: { Text("缺少日期或来源时使用") }
        }.disabled(busy)
        .safeAreaInset(edge:.bottom) {
            Button(action:parse) {
                Text(busy ? "读取中…" : "预览并核对").coachButton()
            }.disabled(busy || (file == nil && text.isEmpty)).accessibilityIdentifier("previewBody")
                .padding().background(.bar)
        }
    }

    private func selectFile(_ url:URL) {
        busy = true
        Task {
            defer { busy = false }
            do {
                let data = try await Task.detached { try BodyFile.load(url) }.value
                if data.ext == "pdf" {
                    let value = try await Task.detached { try Self.pdfText(data.data) }.value
                    file = nil; fromPDF = true; text = value
                } else { file = data;filename = url.lastPathComponent }
            } catch { failure = error.localizedDescription }
        }
    }
    nonisolated private static func pdfText(_ data:Data) throws -> String {
        guard let pdf = PDFDocument(data:data), !pdf.isLocked, pdf.allowsCopying, pdf.pageCount <= 20 else {
            throw BodyFailure(reason:"请选择允许复制的未加密 PDF，最多 20 页。")
        }
        var content = ""
        for page in 0..<pdf.pageCount {
            if let line = pdf.page(at:page)?.string { content += line + "\n" }
            if content.utf8.count > 100_000 { throw BodyFailure(reason:"报告文字过长，请分段复制体测项目。") }
        }
        guard !content.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else {
            throw BodyFailure(reason:"未找到可复制的文字。请粘贴结果，或在「记一次」附原件并填写数值。")
        }
        return content
    }

    private func parse() {
        busy = true
        let payload = file ?? BodyFile(data:Data(text.utf8),ext:"txt")
        let metrics = store.metrics
        let date = BodyDate.string(day)
        let fallback = source
        Task {
            defer { busy = false }
            do {
                let response = try await Task.detached {
                    try BodyImport.parse(payload.data,xlsx:payload.ext == "xlsx",metrics:metrics,defaultDate:date,defaultSource:fallback)
                }.value
                var existing = Set(store.records.map(\.fingerprint))
                var rows:[BodyRecord] = []
                var notes = response.warnings
                duplicates = 0
                for var candidate in response.records {
                    if let warning = candidate.issue(store.index) { notes.append(warning); continue }
                    guard existing.insert(candidate.fingerprint).inserted else { duplicates += 1; continue }
                    candidate.inputs = coach.profile.bodyInputs(on:candidate.date)
                    rows.append(candidate)
                }
                expanded = Set(rows.prefix(1).map(\.id))
                result = BodyImportResult(records:rows,warnings:notes)
            } catch { failure = error.localizedDescription }
        }
    }

    private func preview(_ response:BodyImportResult) -> some View {
        let candidates = response.records.filter { !excluded.contains($0.id) }
        return List {
            Section {
                Text("可导入 \(response.records.count) 份 · 与历史重复 \(duplicates) 份").font(.headline)
                Text("相同日期和数值只保存一次。勾选要保存的记录，展开每份报告核对项目与单位。")
                    .font(.subheadline).foregroundStyle(Color.muted)
                if !response.warnings.isEmpty {
                    DisclosureGroup("查看 \(response.warnings.count) 条导入提示") {
                        ForEach(response.warnings.indices,id:\.self) { n in
                            Text(response.warnings[n]).font(.subheadline).foregroundStyle(Color.ink)
                        }
                    }
                }
            }
            if !response.records.isEmpty {
                Section {
                    ForEach(response.records) { item in
                        VStack(alignment:.leading,spacing:12) {
                            HStack(spacing:10) {
                                Button {
                                    if !excluded.insert(item.id).inserted { excluded.remove(item.id) }
                                    confirmed = false
                                } label: {
                                    Image(systemName:excluded.contains(item.id) ? "circle" : "checkmark.circle.fill")
                                        .font(.title2).frame(width:29,height:42)
                                }.buttonStyle(.borderless).accessibilityLabel(excluded.contains(item.id) ? "选中" : "排除")
                                Button {
                                    if !expanded.insert(item.id).inserted { expanded.remove(item.id) }
                                } label: {
                                    HStack {
                                        VStack(alignment:.leading,spacing:5) {
                                            Text(item.date).font(.headline.monospacedDigit())
                                            Text(item.source+" · \(item.values.count) 项").font(.subheadline).foregroundStyle(Color.muted)
                                        }
                                        Spacer()
                                        Image(systemName:expanded.contains(item.id) ? "chevron.up" : "chevron.down").font(.caption.bold())
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }
                            if expanded.contains(item.id) {
                                Divider()
                                if !item.note.isEmpty { Text(item.note).font(.footnote) }
                                ForEach(store.items(item)) { m in
                                    if let v = item.values[m.id] {
                                        HStack(alignment:.firstTextBaseline) {
                                            Text(m.name).foregroundStyle(Color.muted)
                                            Spacer(minLength:10)
                                            Text(bodyNumber(v,digits:8)+" "+m.suffix)
                                                .monospacedDigit().fontWeight(.semibold).multilineTextAlignment(.trailing)
                                        }.font(.subheadline)
                                    }
                                }
                            }
                        }.padding(.vertical,5)
                    }
                }

            }
        }.safeAreaInset(edge:.bottom) {
            VStack(spacing:0) {
                if !candidates.isEmpty {
                    Toggle("已核对日期、数值和单位",isOn:$confirmed)
                        .accessibilityIdentifier("verifiedBody").padding(.horizontal,22).padding(.top,12)
                }
                Button {
                do { let count = try store.insert(candidates); onSuccess(count); dismiss() }
                catch { failure = error.localizedDescription }
            } label: {
                Text("确认导入 \(candidates.count) 份").coachButton(confirmed && !candidates.isEmpty ? .muscle : .muted)
            }.disabled(candidates.isEmpty || !confirmed).accessibilityIdentifier("confirmBody").padding()
            }.background(.bar)
        }
    }
}

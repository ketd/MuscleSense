import Foundation

/// The reader is deliberately strict for measured quantities. In particular, a
/// mass concentration is not a molar concentration, and a percentage isn't a ratio.
nonisolated struct BodyTableReader {
    private struct Field {
        let metric: BodyMetric
        let unit: String
    }
    private enum Meta: String {
        case date, source, note, item, result, unit
        init?(_ raw: String) {
            switch BodyTableReader.key(raw) {
            case "日期","day","测试日期","检验日期","测试时间","报告日期","检测日期","体测日期","测量日期","测量时间","检测时间","采样日期","采集日期","date","testdate","measurementdate","datetime","time","时间":
                self = .date
            case "source","来源机构","institution","来源","机构","医院","检测机构","设备","device","数据来源": self = .source
            case "note","notes","comment","备注","说明","注释": self = .note
            case "metric","item","name","test","项目","检验项目","检测项目","体测项目","指标名称","检验项目名称","指标","项目名称","名称":
                self = .item
            case "value","result","measurement","数值","结果","测量值","检测结果","检验结果","实测值","值":
                self = .result
            case "单位","unit","units": self = .unit
            default: return nil
            }
        }
    }
    private var aliases: [String:BodyMetric] = [:]
    private let fallbackDate: String
    private let fallbackSource: String
    private var workbook = false
    private let today = BodyDate.today
    private var records: [BodyRecord] = []
    private var fingerprints: Set<String> = []
    private var warnings: [String] = []
    private var warningCount = 0

    init(metrics: [BodyMetric], date: String, source: String) {
        fallbackDate = date
        fallbackSource = source.trimmingCharacters(in:.whitespacesAndNewlines)
        for metric in metrics {
            for name in [metric.id,metric.name] + metric.aliases { aliases[Self.key(name)] = metric }
        }
    }

    mutating func read(_ input: [[String]], xlsx: Bool) throws -> BodyImportResult {
        let rows = input.map { $0.map { $0.trimmingCharacters(in:.whitespacesAndNewlines) } }
        guard let first = rows.firstIndex(where:{ $0.contains { !$0.isEmpty } }) else {
            throw BodyImportFailure("表格为空，请检查首个工作表或粘贴内容。")
        }
        workbook = xlsx
        if xlsx { warn("只读取 Excel 首个工作表，请核对日期、单位与数值。") }
        let limit = min(first+25,rows.count)
        let vertical = (first..<limit).first { index in
            let kinds = rows[index].compactMap { Meta($0) }
            return kinds.contains(.item) && kinds.contains(.result)
        }
        if let vertical {
            if vertical != first { warn("表头以前的内容未导入，请检查默认日期与来源。") }
            try readVertical(rows,start:vertical+1,header:rows[vertical])
        } else if let index = (first..<limit).first(where:{ isWide(rows[$0]) }) {
            if index != first { warn("第 \(index+1) 行为表头，之前的内容未导入。") }
            try readWide(rows,start:index)
        } else {
            try readVertical(rows,start:first,header:nil)
        }
        if warningCount > warnings.count {
            warnings.append("另有 \(warningCount-warnings.count) 条提示，请检查源文件后分批重试。")
        }
        if records.isEmpty && warningCount == (workbook ? 1 : 0) { warn("没有有效数据。可使用 CSV 模板，或按每行「项目 数值 单位」粘贴。") }
        return BodyImportResult(records:records,warnings:warnings)
    }

    private func isWide(_ row: [String]) -> Bool {
        let labels = row.filter { !$0.isEmpty }
        guard !labels.isEmpty else { return false }
        let names = labels.filter { field($0) != nil }.count
        if names > 1 || (names == 1 && labels.count == 1) { return true }
        let metadata = labels.compactMap { Meta($0) }
        if !metadata.isEmpty && names > 0 { return true }
        if names == 1, labels.count > 1, labels[1].first?.isNumber == false,
           !["-","+","<",">","=","."].contains(String(labels[1].prefix(1))) { return true }
        if metadata.contains(.date) && labels.count > 1 && labels.dropFirst().contains(where:{ $0.first?.isNumber != true }) {
            return metadata.count > 1 || labels.count > 2
        }
        return false
    }

    private mutating func warn(_ message: String) {
        warningCount += 1
        if warnings.count < 64 { warnings.append(message) }
    }

    private mutating func add(_ record: BodyRecord, row: Int) throws {
        guard !record.values.isEmpty else { warn("第 \(row) 行没有可用指标，已跳过。"); return }
        guard fingerprints.insert(record.fingerprint).inserted else {
            warn("第 \(row) 行的日期和数值与文件内已有记录相同，已跳过。"); return
        }
        guard records.count < 500 else { throw BodyImportFailure("单次最多导入 500 条记录，请拆分文件。") }
        records.append(record)
    }

    private mutating func readWide(_ rows:[[String]],start:Int) throws {
        let header = rows[start]
        var seen = Set<String>(), fields = [(Int,Field)](), meta = [Meta:Int]()
        for (index,key) in header.enumerated() {
            if let kind = Meta(key), [.date,.source,.note].contains(kind) {
                guard meta.updateValue(index,forKey:kind) == nil else {
                    throw BodyImportFailure("表头重复，\(key) 出现多次。")
                }
            } else if let field = field(key) {
                guard seen.insert(field.metric.id).inserted else {
                    throw BodyImportFailure("表头重复，有多个 \(field.metric.name) 列。")
                }
                fields.append((index,field))
            } else if !key.isEmpty || rows.dropFirst(start+1).contains(where: { $0.indices.contains(index) && !$0[index].isEmpty }) {
                warn("已忽略未识别的第 \(index+1) 列「\(key.prefix(45))」。")
            }
        }
        guard !fields.isEmpty else { warn("没有匹配到指标列，请参考 CSV 模板中的列名。"); return }
        let count = rows.dropFirst(start+1).filter { $0.contains { !$0.isEmpty } }.count
        guard count <= 500 else { throw BodyImportFailure("单次最多导入 500 行，请拆分文件。") }
        for i in (start+1)..<rows.count {
            let row = rows[i]
            guard row.contains(where:{ !$0.isEmpty }) else { continue }
            guard row.count == header.count || (workbook && row.count < header.count) else {
                warn("第 \(i+1) 行列数与表头不一致，已跳过。"); continue
            }
            do {
                var record = try base(date:cell(row,meta[.date]),source:cell(row,meta[.source]),note:cell(row,meta[.note]))
                for (index,field) in fields where row.indices.contains(index) && !row[index].isEmpty {
                    record.values[field.metric.id] = try measured(row[index],field:field,unit:"")
                }
                try add(record,row:i+1)
            } catch let error as BodyImportFailure {
                warn("第 \(i+1) 行已跳过。\(error.localizedDescription)")
            }
        }
    }

    private struct Group: Hashable {
        let date, source, note: String
    }

    private func cell(_ row:[String],_ i:Int?) -> String {
        guard let i, row.indices.contains(i) else { return "" }
        return row[i]
    }

    private mutating func readVertical(_ rows:[[String]],start:Int,header:[String]?) throws {
        var map = [Meta:Int]()
        if let header {
            for (i,name) in header.enumerated() {
                if let kind = Meta(name) {
                    guard map.updateValue(i,forKey:kind) == nil else {
                        throw BodyImportFailure("项目表头有重复列「\(name)」。")
                    }
                } else if !name.isEmpty {
                    warn("已忽略项目表第 \(i+1) 列「\(name.prefix(45))」。")
                }
            }
        }
        var meta = [Meta:String]()
        var items: [(line:Int,label:String,raw:String,unit:String)] = []
        for i in start..<rows.count {
            let row = rows[i]
            guard row.contains(where:{ !$0.isEmpty }) else { continue }
            let label: String, raw: String, unit: String
            if let header {
                guard row.count == header.count || (workbook && row.count < header.count) else {
                    warn("第 \(i+1) 行列数不符，已跳过。"); continue
                }
                label = cell(row,map[.item]); raw = cell(row,map[.result]); unit = cell(row,map[.unit])
            } else {
                let parts = row.drop(while:{ $0.isEmpty })
                if parts.count == 1, let line = parts.first, let pair = splitLine(line) {
                    label = pair.0; raw = pair.1; unit = ""
                } else if (2...3).contains(parts.count) {
                    label = parts.first ?? ""
                    raw = parts.dropFirst().first ?? ""
                    unit = parts.dropFirst(2).first ?? ""
                } else {
                    warn("第 \(i+1) 行格式无法识别，已跳过。"); continue
                }
            }
            if let kind = Meta(label), [.date,.source,.note].contains(kind) {
                guard meta.updateValue(raw,forKey:kind) == nil, map[kind] == nil else {
                    throw BodyImportFailure("第 \(i+1) 行「\(label.prefix(30))」重复。多份报告请按模板分行导入。")
                }
                continue
            }
            items.append((i,label,raw,unit))
        }
        var groups: [Group:Int] = [:]
        var ordered: [(record:BodyRecord,line:Int)] = []
        for (i,label,raw,unit) in items {
            guard let field = field(label) else {
                warn("第 \(i+1) 行项目「\(label.prefix(40))」未识别，已跳过。"); continue
            }
            let row = rows[i]
            let record: BodyRecord, value: Double
            do {
                record = try base(date:meta[.date] ?? cell(row,map[.date]),
                                  source:meta[.source] ?? cell(row,map[.source]),
                                  note:meta[.note] ?? cell(row,map[.note]))
                value = try measured(raw,field:field,unit:unit)
            } catch {
                warn("第 \(i+1) 行已跳过。\(error.localizedDescription)"); continue
            }
            let key = Group(date:record.date, source:record.source, note:record.note)
            if groups[key] == nil {
                groups[key] = ordered.count
                ordered.append((record,i+1))
            }
            guard let index = groups[key], ordered[index].record.values[field.metric.id] == nil else {
                throw BodyImportFailure("第 \(i+1) 行「\(field.metric.name)」重复。多次测量请用宽表分行导入。")
            }
            ordered[index].record.values[field.metric.id] = value
        }
        for item in ordered { try add(item.record,row:item.line) }
    }

    private func splitLine(_ line: String) -> (String,String)? {
        let text = line.replacingOccurrences(of:"：",with:":")
        var start = text.startIndex
        if text.hasPrefix("自定义:"), let end = text.firstIndex(of:"]") { start = text.index(after:end) }
        let separator = text[start...].firstIndex(where: { $0 == ":" || $0 == "=" })
        let number = text[start...].range(of:#"(?<!\S)[+−-]?(?:\d|\.\d)"#,options:.regularExpression)?.lowerBound
        if let pos = separator, pos < (number ?? text.endIndex) {
            return (String(text[..<pos]).trimmedBody,String(text[text.index(after:pos)...]).trimmedBody)
        }
        if let pos = number { return (String(text[..<pos]).trimmedBody,String(text[pos...]).trimmedBody) }
        if let match = text.range(of:#"(?<=[\p{Han}\]\)])[\-+−]?[0-9]"#,options:.regularExpression) {
            return (String(text[..<match.lowerBound]).trimmedBody,String(text[match.lowerBound...]).trimmedBody)
        }
        if let space = text.firstIndex(where:\.isWhitespace) {
            return (String(text[..<space]).trimmedBody,String(text[space...]).trimmedBody)
        }
        return nil
    }

    private func base(date raw: String, source: String, note: String) throws -> BodyRecord {
        let date = try self.date(raw.isEmpty ? fallbackDate : raw)
        let source = source.isEmpty ? fallbackSource : Self.unescaped(source)
        let note = Self.unescaped(note)
        guard source.count <= 100, note.count <= 500 else {
            throw BodyImportFailure("来源最多 100 字，备注最多 500 字。")
        }
        return BodyRecord(date:date,source:source,note:note,values:[:])
    }

    private static func unescaped(_ text:String) -> String {
        if text.first == "'", let next = text.dropFirst().first, BodyImport.protectedPrefixes.contains(next) {
            return String(text.dropFirst())
        }
        return text
    }

    private func date(_ text:String) throws -> String {
        var day = text.precomposedStringWithCompatibilityMapping
            .replacingOccurrences(of:"年",with:"-").replacingOccurrences(of:"月",with:"-")
            .replacingOccurrences(of:"日",with:"").replacingOccurrences(of:"/",with:"-")
            .replacingOccurrences(of:".",with:"-")
        if let suffix = day.range(of:#"[T ]\d{1,2}:\d{2}(?::\d{2})?(?:-\d+)?(?:Z|[+-]\d\d:\d\d)?$"#,options:.regularExpression) {
            day = String(day[..<suffix.lowerBound])
        }
        if day.utf8.count == 8, day.allSatisfy(\.isNumber) {
            day = "\(day.prefix(4))-\(day.dropFirst(4).prefix(2))-\(day.suffix(2))"
        }
        let parts = day.components(separatedBy:"-")
        if parts.count == 3, parts[0].count == 4, (1...2).contains(parts[1].count), (1...2).contains(parts[2].count),
           let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) {
            let normalized = String(format:"%04d-%02d-%02d",y,m,d)
            if normalized <= today && BodyDate.date(normalized) != nil { return normalized }
        }
        throw BodyImportFailure("请核对日期，使用 1900-01-01 至今天的日期。")
    }

    private static func key(_ s: String) -> String {
        s.precomposedStringWithCompatibilityMapping.lowercased().filter {
            !$0.isWhitespace && $0 != "-" && $0 != "_"
        }
    }

    private func field(_ label:String) -> Field? {
        let text = label.trimmedBody.replacingOccurrences(of:"自定义：",with:"自定义:")
        let customKey = text.replacingOccurrences(of:"［",with:"[").replacingOccurrences(of:"］",with:"]")
        if let custom = BodyMetric.custom(customKey) { return Field(metric:custom,unit:custom.unit) }
        if let metric = aliases[Self.key(text)] { return Field(metric:metric,unit:"") }
        let normalized = text.precomposedStringWithCompatibilityMapping
        for (left,right) in [("[","]"),("(",")")] where normalized.hasSuffix(right) {
            if let split = normalized.lastIndex(of:Character(left)) {
                let name = String(normalized[..<split])
                let unit = String(normalized[split...].dropFirst().dropLast())
                if let metric = aliases[Self.key(name)] { return Field(metric:metric,unit:unit) }
            }
        }
        if let split = normalized.lastIndex(where:\.isWhitespace), let metric = aliases[Self.key(String(normalized[..<split]))] {
            let suffix = String(normalized[split...]).trimmedBody
            let unit = Self.canonical(suffix)
            let target = Self.canonical(metric.unit)
            if unit == target || Self.factors[unit+"→"+target] != nil {
                return Field(metric:metric,unit:suffix)
            }
        }
        return nil
    }

    private func measured(_ input:String, field:Field, unit:String) throws -> Double {
        let metric = field.metric
        let raw = input.precomposedStringWithCompatibilityMapping.replacingOccurrences(of:"−",with:"-").trimmedBody
        guard raw.utf8.count < 256,
              let range = raw.range(of:#"^[+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?"#, options:.regularExpression),
              let number = Double(raw[range]), number.isFinite else {
            throw BodyImportFailure("「\(metric.name)」需要明确的数字。")
        }
        let significand = raw[range].prefix(while:{ $0 != "E" && $0 != "e" })
        if number == 0 && significand.contains(where: { ("1"..."9").contains($0) }) {
            throw BodyImportFailure("「\(metric.name)」数值过小，无法精确读取。")
        }
        let suffix = String(raw[range.upperBound...])
        if metric.id.hasPrefix("自定义:") {
            let stated = [unit,suffix].map { $0.trimmedBody.precomposedStringWithCompatibilityMapping }
            if stated.contains(where: { !$0.isEmpty && $0 != field.unit.precomposedStringWithCompatibilityMapping }) {
                throw BodyImportFailure("「\(metric.name)」自定义单位不一致。")
            }
        }
        let stated = Set([field.unit,unit,suffix].map(Self.canonical).filter { !$0.isEmpty })
        let target = Self.canonical(metric.unit)
        let source = stated.first ?? target
        guard stated.count <= 1 else {
            throw BodyImportFailure("「\(metric.name)」给出了冲突的单位。")
        }
        let result: Double
        if source == target {
            result = number
        } else if let factor = Self.factors[source+"→"+target], !metric.id.hasPrefix("自定义:") {
            result = number * factor
        } else {
            throw BodyImportFailure("「\(metric.name)」不支持单位 \(source.prefix(36))，请核对并使用 \(metric.unit)。")
        }
        guard metric.accepts(result), result != 0 || number == 0 else {
            throw BodyImportFailure("「\(metric.name)」数值不在可录入范围内，请核对数值与单位 \(metric.unit)。")
        }
        return result
    }

    private static let factors: [String:Double] = [
        "m→cm":100, "mm→cm":0.1, "in→cm":2.54, "g→kg":0.001, "lb→kg":0.45359237, "斤→kg":0.5,
        "ml→l":0.001, "mm2→cm2":0.01, "kj→kcal":1/4.184, "g/dl→g/l":10
    ]

    private static func canonical(_ raw:String) -> String {
        let unit = raw.precomposedStringWithCompatibilityMapping.lowercased()
            .filter { !$0.isWhitespace && $0 != "^" }
        switch unit {
        case "厘米","公分": return "cm"
        case "米","公尺": return "m"
        case "毫米": return "mm"
        case "英寸","inch","inches": return "in"
        case "平方厘米": return "cm2"
        case "平方毫米": return "mm2"
        case "千克","公斤","kgs": return "kg"
        case "克": return "g"
        case "磅","lbs","pound","pounds": return "lb"
        case "市斤": return "斤"
        case "升": return "l"
        case "毫升": return "ml"
        case "百分比","percent": return "%"
        case "次/分钟","次/分","次/min","beats/min": return "bpm"
        case "°","度","deg","degrees": return "°"
        case "比值","ratio","1": return "比值"
        case "level","等级": return "级"
        case "千卡","大卡","kcal/天","千卡/天","大卡/天","千卡/日","kcal/d","kcal/day","kcal/日": return "kcal"
        case "千焦","kj/d","kj/day","kj/天","千焦/天","kj/日": return "kj"
        case "umol/l","微摩尔/升": return "μmol/l"
        case "毫摩尔/升": return "mmol/l"
        case "毫米汞柱": return "mmhg"
        case "ml/(kg·min)","ml/(kg*min)","ml·kg−1·min−1": return "ml/kg/min"
        default: return unit
        }
    }
}

private extension String {
    nonisolated var trimmedBody:String { trimmingCharacters(in:.whitespacesAndNewlines) }
}

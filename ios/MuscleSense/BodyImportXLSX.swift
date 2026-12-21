import Foundation
import Compression
import zlib

/// Read only the requested OOXML entries in memory. No files, URLs, macros or formulas are opened.
nonisolated enum BodyImportXLSX {
    static func table(_ data: Data) throws -> [[String]] {
        let zip = try WorkbookArchive(data)
        let reader = SheetParser()
        try reader.read(zip.entry("xl/workbook.xml"), as: .book)
        try reader.read(zip.entry("xl/_rels/workbook.xml.rels"), as: .links)
        guard let path = reader.firstSheet else {
            throw BodyImportFailure("找不到第一个工作表，请另存为 CSV。")
        }
        if zip.contains("xl/sharedStrings.xml") {
            try reader.read(zip.entry("xl/sharedStrings.xml"), as: .strings)
        }
        if zip.contains("xl/styles.xml") {
            try reader.read(zip.entry("xl/styles.xml"), as: .styles)
        }
        try reader.read(zip.entry(path), as: .sheet)
        return reader.rows
    }
}

private nonisolated struct WorkbookArchive {
    private let bytes: [UInt8]
    private var entries: [String:Int] = [:]
    private static let invalid = BodyImportFailure("XLSX 文件损坏、已加密或格式不支持。可另存为 CSV 后重试。")

    init(_ data: Data) throws {
        bytes = Array(data)
        guard bytes.count >= 22 else { throw Self.invalid }
        let start = bytes.count - 22
        guard let end = stride(from:start,through:max(0, start-65535),by:-1).first(where:{
            u32($0) == 0x06054b50 && $0+22+u16($0+20) == bytes.count
        }), u32(end+4) == 0, u16(end+10) <= 2048, u16(end+8) == u16(end+10) else { throw Self.invalid }
        var i = u32(end+16)
        guard i+u32(end+12) == end else { throw Self.invalid }
        for _ in 0..<u16(end+10) {
            guard i+46 <= end, u32(i) == 0x02014b50 else { throw Self.invalid }
            let len = u16(i+28)
            let next = i+46+len+u16(i+30)+u16(i+32)
            guard next <= end, let name = String(bytes:bytes[(i+46)..<(i+46+len)],encoding:.utf8),
                  entries[name] == nil else { throw Self.invalid }
            entries[name] = i
            i = next
        }
    }

    func contains(_ path: String) -> Bool { entries[path] != nil }
    private func u16(_ i: Int) -> Int { Int(bytes[i]) + (Int(bytes[i+1]) << 8) }
    private func u32(_ i: Int) -> Int { u16(i) + (u16(i+2) << 16) }

    func entry(_ path: String) throws -> Data {
        guard let i = entries[path], u16(i+8) & 1 == 0 else { throw Self.invalid }
        let compressed = u32(i+20), size = u32(i+24), header = u32(i+42)
        guard size > 0, size <= 8*1024*1024 else {
            throw BodyImportFailure("工作表解压后过大或内容为空，请导出需要的行到 CSV。")
        }
        guard header+30 <= bytes.count, u32(header) == 0x04034b50, u16(header+8) == u16(i+10)
            else { throw Self.invalid }
        let start = header+30+u16(header+26)+u16(header+28)
        guard start+compressed <= bytes.count, compressed > 0 else { throw Self.invalid }
        let input = Array(bytes[start..<(start+compressed)])
        var output: [UInt8]
        switch u16(i+10) {
        case 0:
            guard input.count == size else { throw Self.invalid }
            output = input
        case 8:
            output = [UInt8](repeating:0,count:size+1)
            let count = compression_decode_buffer(&output,size+1,input,compressed,nil,COMPRESSION_ZLIB)
            guard count == size else { throw Self.invalid }
        default: throw Self.invalid
        }
        guard Int(crc32(0,output,uInt(size))) == u32(i+16) else { throw Self.invalid }
        return Data(output.prefix(size))
    }
}

private nonisolated final class SheetParser: NSObject, XMLParserDelegate {
    enum Part { case book, links, strings, styles, sheet }
    private var part = Part.book
    private var firstID: String?
    private(set) var firstSheet: String?
    private var uses1904 = false
    private var strings: [String] = []
    private var inCellFormats = false
    private var customFormats: [Int:String] = [:]
    private var styles: [Int] = []
    private(set) var rows: [[String]] = []
    private var row: [String] = []
    private var column = 0
    private var type = ""
    private var style = 0
    private var text = ""
    private var capture = false
    private var phonetic = false
    private var error: BodyImportFailure?
    private var cells = 0
    private var expanded = 0

    func read(_ data: Data, as part: Part) throws {
        self.part = part
        // Under OOXML the default XML encoding is UTF-8. Reject DTDs before parsing.
        guard !data.contains(0), let xml = String(data:data,encoding:.utf8),
              !xml.contains("<!DOCTYPE"), !xml.contains("<!ENTITY") else {
            throw BodyImportFailure("该工作簿的 XML 编码或声明不支持，请另存为 CSV。")
        }
        let parser = XMLParser(data:data)
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        parser.delegate = self
        let ok = parser.parse()
        if let error { throw error }
        if !ok { throw BodyImportFailure("工作簿结构异常，无法完整读取。") }
    }

    private func fail(_ parser: XMLParser, _ message: String) {
        if error == nil { error = BodyImportFailure(message) }
        parser.abortParsing()
    }

    private func tag(_ name: String) -> String {
        String(name.split(separator:":").last ?? "")
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes a: [String:String]) {
        let name = tag(name)
        switch (part,name) {
        case (.book,"workbookPr"):
            uses1904 = ["1","true"].contains(a["date1904"])
        case (.book,"sheet") where firstID == nil:
            firstID = a["r:id"] ?? a.first(where: { $0.key.hasSuffix(":id") })?.value
        case (.links,"Relationship") where firstID != nil && a["Id"] == firstID:
            if let target = a["Target"], a["TargetMode"] != "External", !target.contains("..") {
                let path = target.hasPrefix("/") ? String(target.dropFirst()) : "xl/" + target
                if path.hasPrefix("xl/worksheets/") { firstSheet = path }
            }
        case (.styles,"numFmt"):
            if let id = a["numFmtId"].flatMap(Int.init) { customFormats[id] = a["formatCode"]?.lowercased() }
        case (.styles,"cellXfs"): inCellFormats = true
        case (.styles,"xf") where inCellFormats: styles.append(a["numFmtId"].flatMap(Int.init) ?? 0)
        case (.strings,"si"): text = ""
        case (.strings,"rPh"), (.sheet,"rPh"): phonetic = true
        case (.strings,"t"), (.sheet,"t"), (.sheet,"v"): capture = !phonetic
        case (.sheet,"row"): row = []
        case (.sheet,"c"):
            column = row.count
            if let ref = a["r"] {
                var n = 0
                for byte in ref.utf8 {
                    guard (65...90).contains(byte) else { break }
                    n = n*26+Int(byte)-64
                    if n > 256 { break }
                }
                column = n-1
            }
            if column < row.count || column >= 256 { fail(parser,"工作表超过 256 列或单元格顺序异常。"); return }
            type = a["t"] ?? "n"
            style = a["s"].flatMap(Int.init) ?? 0
            text = ""
        case (.sheet,"f"):
            fail(parser,"首个工作表包含公式。请先粘贴为数值或另存为 CSV。")
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard capture else { return }
        text += string
        if text.utf8.count > 16_384 { fail(parser,"工作表单元格内容过长。") }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        guard error == nil else { return }
        switch (part,tag(name)) {
        case (.styles,"cellXfs"): inCellFormats = false
        case (.strings,"rPh"), (.sheet,"rPh"): phonetic = false
        case (.strings,"t"), (.sheet,"t"), (.sheet,"v"): capture = false
        case (.strings,"si"):
            if strings.count >= 100_000 { fail(parser,"工作簿文字过多。"); return }
            strings.append(text)
        case (.sheet,"c"):
            guard let value = value(), column >= row.count else {
                fail(parser,"工作表第 \(rows.count+1) 行有无法读取的单元格。"); return
            }
            cells += column+1-row.count
            expanded += value.utf8.count
            if cells > 140_000 || expanded > 8*1024*1024 { fail(parser,"工作表数据过多，请分批导入。"); return }
            while row.count < column { row.append("") }
            row.append(value)
        case (.sheet,"row"):
            if rows.count >= 5_000 { fail(parser,"工作表超过 5000 行，请分批导入。"); return }
            rows.append(row)
        default: break
        }
    }

    private func value() -> String? {
        if type == "s" {
            guard let index = Int(text), strings.indices.contains(index) else { return nil }
            return strings[index]
        }
        if type == "b" || type == "e" { return "#非数字" }
        guard type == "n", !text.isEmpty, styles.indices.contains(style), let number = Double(text), number.isFinite else { return text }
        let format = styles[style]
        let custom = customFormats[format] ?? ""
        let percent = custom.contains("%") && !custom.contains("\\%") && !custom.contains("\"%\"")
        if [9,10].contains(format) || percent {
            guard abs(number) <= 1e12, let decimal = Decimal(string:text,locale:Locale(identifier:"en_US_POSIX")) else { return nil }
            return NSDecimalNumber(decimal:decimal * 100).stringValue + "%"
        }
        if (14...17).contains(format) || format == 22 || (27...36).contains(format)
            || (50...58).contains(format) || (custom.contains("y") && custom.contains("d")) {
            return Self.date(serial:number,uses1904:uses1904) ?? "#日期无效"
        }
        return text
    }

    static func date(serial: Double, uses1904: Bool) -> String? {
        guard (0..<3_000_000).contains(serial) else { return nil }
        let day = Int(serial)
        guard uses1904 || (day > 0 && day != 60) else { return nil }
        // 1900-style Excel dates include a fictional 29 February.
        let offset = uses1904 ? 24107 : (day < 60 ? 25568 : 25569)
        let date = Date(timeIntervalSince1970:Double(day-offset)*86400)
        var utc = Calendar(identifier:.gregorian)
        utc.timeZone = TimeZone(secondsFromGMT:0)!
        let c = utc.dateComponents([.year,.month,.day],from:date)
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        return String(format:"%04d-%02d-%02d", y, m, d)
    }
}

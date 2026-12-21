import CoreFoundation
import Foundation

nonisolated struct BodyImportFailure: LocalizedError {
    private let reason: String
    init(_ reason: String) { self.reason = reason }
    var errorDescription: String? { reason }
}

nonisolated struct BodyImportResult: Sendable {
    let records: [BodyRecord]
    let warnings: [String]
}

nonisolated enum BodyImport {
    static func parse(_ data: Data, xlsx: Bool, metrics: [BodyMetric], defaultDate: String,
                      defaultSource: String) throws -> BodyImportResult {
        guard !data.isEmpty else { throw BodyImportFailure("没有可读取的内容。") }
        guard data.count <= 5*1024*1024 else { throw BodyImportFailure("文件超过 5 MiB，请分批导入。") }
        var reader = BodyTableReader(metrics:metrics, date:defaultDate, source:defaultSource)
        if xlsx {
            return try reader.read(BodyImportXLSX.table(data),xlsx:true)
        } else {
            let text = try decode(data)
            return try reader.read(rows(text),xlsx:false)
        }
    }

    /// An empty list produces the full import template. Export measurements only, never estimates.
    static func csv(_ records: [BodyRecord], metrics: [BodyMetric]) -> Data {
        let used = Set(records.flatMap { $0.values.keys })
        let columns = metrics.filter { records.isEmpty || used.contains($0.id) }
        let custom = used.subtracting(columns.map(\.id)).sorted()
        let ids = columns.map(\.id) + custom
        let headers = ["date","source","note"] + columns.map { "\($0.id)[\($0.unit)]" } + custom
        var result = "\u{feff}" + headers.map(escaped).joined(separator:",") + "\r\n"
        for r in records {
            let values: [String] = ids.map { id in
                guard let d = r.values[id], d.isFinite else { return "" }
                return String(d)
            }
            result += ([r.date,escaped(r.source),escaped(r.note)] + values).joined(separator:",") + "\r\n"
        }
        return Data(result.utf8)
    }

    static let protectedPrefixes: Set<Character> = ["=","+","-","@","'","＝","＋","－","＠"]
    private static func escaped(_ value: String) -> String {
        let text = value.trimmingCharacters(in:.whitespacesAndNewlines)
        let safe = text.first.map(protectedPrefixes.contains) == true ? "'" + text : text
        if safe.contains(where:{ $0 == "\"" || $0 == "," || $0 == "\t" || $0.isNewline }) {
            return "\"" + safe.replacingOccurrences(of:"\"",with:"\"\"") + "\""
        }
        return safe
    }

    private static func decode(_ data: Data) throws -> String {
        let gb = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        let decoded: String?
        if data.starts(with:[0xff,0xfe]) || data.starts(with:[0xfe,0xff]) {
            decoded = String(data:data,encoding:.utf16)
        } else {
            decoded = String(data:data,encoding:.utf8) ?? String(data:data,encoding:String.Encoding(rawValue:gb))
        }
        guard var text = decoded, !text.contains("\0") else {
            throw BodyImportFailure("无法识别字符编码，请导出为 UTF-8 CSV 或 TSV。")
        }
        if text.first == "\u{feff}" { text.removeFirst() }
        return text.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\r",with:"\n")
    }

    private static func rows(_ text: String) throws -> [[String]] {
        let first = text.split(maxSplits:1,omittingEmptySubsequences:true,whereSeparator:\.isNewline).first ?? ""
        let delimiter = ["\t",",",";","，","；"].first(where:{ first.contains($0) })?.first
        guard let delimiter else {
            let lines = text.split(separator:"\n",maxSplits:5000,omittingEmptySubsequences:false)
            guard lines.count <= 5001, lines.allSatisfy({ $0.utf8.count <= 16_384 }) else {
                throw BodyImportFailure("粘贴内容过长，请按报告分批导入。")
            }
            return lines.map { line in line.split(separator:"\t",omittingEmptySubsequences:false).map(String.init) }
        }

        // RFC 4180 quoting, including escaped quotes and embedded newlines.
        var result: [[String]] = [], row: [String] = []
        var field = "", quoted = false, justClosed = false, count = 0
        func finishCell() throws {
            count += 1
            guard count <= 140_000, field.utf8.count <= 16_384, row.count < 256, result.count <= 5_000 else {
                throw BodyImportFailure("表格过大，请限制在 256 列和 5000 行以内，或拆分后重试。")
            }
            row.append(field.trimmingCharacters(in:.whitespacesAndNewlines))
            field = ""
            justClosed = false
        }
        for ch in text {
            if quoted {
                if ch == "\"" { quoted = false; justClosed = true }
                else { field.append(ch) }
            } else if ch == delimiter || ch == "\n" {
                try finishCell()
                if ch == "\n" { result.append(row); row = [] }
            } else if ch == "\"" && justClosed {
                field.append("\"")
                quoted = true
                justClosed = false
            } else if justClosed {
                if !ch.isWhitespace { throw BodyImportFailure("第 \(result.count+1) 行引号后有多余内容。") }
            } else if ch == "\"" && field.isEmpty {
                quoted = true
            } else {
                field.append(ch)
            }
        }
        guard !quoted else { throw BodyImportFailure("第 \(result.count+1) 行的引号未闭合。") }
        if !row.isEmpty || justClosed || !field.isEmpty { try finishCell(); result.append(row) }
        return result
    }
}

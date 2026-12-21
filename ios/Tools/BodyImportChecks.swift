// From ios/
// xcrun swiftc -swift-version 6 MuscleSense/{BodyData,BodyImport,BodyImportReader,BodyImportXLSX}.swift Tools/BodyImportChecks.swift -o /tmp/body-import && /tmp/body-import
import Foundation
import CoreFoundation

@main struct BodyImportChecks {
    static let day = "2024-03-01"

    static func main() throws {
        let url = URL(filePath:FileManager.default.currentDirectoryPath).deletingLastPathComponent()
            .appending(path:"content/metrics.json")
        let metrics = try JSONDecoder().decode([BodyMetric].self,from:Data(contentsOf:url))

        func parse(_ data: Data, xlsx: Bool = false) throws -> BodyImportResult {
            try BodyImport.parse(data,xlsx:xlsx,metrics:metrics,defaultDate:day,defaultSource:"报告")
        }
        func read(_ text: String) throws -> BodyImportResult { try parse(Data(text.utf8)) }
        func reject(_ data: Data, xlsx: Bool = false, line: UInt = #line) {
            do {
                let parsed = try parse(data,xlsx:xlsx)
                precondition(parsed.records.isEmpty && !parsed.warnings.isEmpty,"Expected rejection at \(line), got \(parsed)")
            } catch { precondition(!error.localizedDescription.isEmpty) }
        }
        func check(_ result: BodyImportResult, _ values: [String:Double], line: UInt = #line) {
            precondition(result.records.count == 1,"Expected one record at \(line), got \(result)")
            let actual = result.records[0].values
            precondition(actual.count == values.count,"Wrong keys at \(line), got \(result)")
            for (id,value) in values {
                precondition(abs((actual[id] ?? .nan)-value) < 1e-8,"Missing value \(id)=\(value) at \(line), got \(result)")
            }
        }

        let standard = "date,source,note,weight[kg],fatPct[%],tScoreSpine[SD],bmdHip[g/cm²]\n"
        let simple = standard + "2024/03/01,医院,复核,68,22,-1.3,0.921"
        let batch = try read(simple + "\n2024-03-01,其他,,68,22,-1.3,0.921\n2024-03-01,B,,67,22,-1.3,0.921")
        precondition(batch.records.count == 2 && batch.warnings.count == 1)
        precondition(batch.records[0].date == day && batch.records[0].source == "医院")
        let vertical = try read("项目\t检验结果\t单位\t参考范围\n日期\t2024年2月29日\t\t\n体重\t140\t斤\t\n股骨颈T值\t-0.6\tSD\t\n空腹血糖\t5.1\tmmol/L\t4-6")
        check(vertical,["weight":70,"tScoreNeck":-0.6,"fastingGlucose":5.1])
        precondition(vertical.records[0].date == "2024-02-29")
        let pasted = try read("日期：2024/3/1\n来源：医院\n身高 1.80 m\nWeight: 160lb\nPBF 0%\nVO₂max 48.3 ml/kg/min\n肌酐 76 µmol/L\n腰椎T值 −1.5\n体脂肪量7kg")
        check(pasted,["height":180,"weight":72.5747792,"fatPct":0,"vo2max":48.3,"creatinine":76,"tScoreSpine":-1.5,"fatMass":7])
        precondition(pasted.records[0].date == day && pasted.records[0].source == "医院")
        check(try read("date,Weight kg,Height m\n2024-03-01,60,1.75"),["weight":60,"height":175])
        let key = "自定义:自测指标[]"
        check(try read("日期,体重(kg),全髋骨密度(g/cm²),自定义：自测指标[]\n20240301,68,1.02,-2.1"),
              ["weight":68,"bmdHip":1.02,key:-2.1])
        check(try read("身高;体重;WC;tbw;vfa;BMR;PhA\n1800mm;68000g;30in;34000mL;1000mm²;4184kJ;4.5度"),
              ["height":180,"weight":68,"waist":76.2,"water":34,"visceralArea":10,"bmr":1000,"phase":4.5])
        let skipped = try read("日期,体重,空腹血糖,不可识别\n2024-02-30,70,4.4,1\n2024-03-01,70,99 mg/dL,1\n2024-03-01,70,4.8,3")
        check(skipped,["weight":70,"fastingGlucose":4.8])
        precondition(skipped.warnings.count == 3)
        for invalid in [
            "date,weight\n9999-11-01,60","日期\t体重\n2025-2-29\t60",
            "体重[kg],腰围\n180 lb,80","体重,Weight\n68,69","肌酐,体重\n5 mmol/L,80",
            "身高,体重\n=1+2,60","体重,腰围\nNaN,65","weight,waist\n65,80,9",
            "体重,腰围\n\"60,80","体重 60 kg\n体重 70 kg","T 值: <1.2","体重 (-70)","体脂率 101%","体脂率 2e-2000","自定义:记录[mg] 20Mg",
            "日期: 不详\n体重: 75","ECW/TBW 42%","体重 70g/L","日期,姓名\n2024-03-01,占位",
            "date,weight\n" + String(repeating:"2024-03-01,60\n",count:501)
        ] { reject(Data(invalid.utf8)) }
        reject(Data(repeating:0,count:5*1024*1024+1))
        reject(Data("not a zip".utf8),xlsx:true)
        let gb = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        check(try parse("体重,腰围\n68,82".data(using:.init(rawValue:gb))!),["weight":68,"waist":82])
        check(try parse("体重\t腰围\n68\t82".data(using:.utf16)!),["weight":68,"waist":82])
        let complete = Dictionary(uniqueKeysWithValues: metrics.map { ($0.id,($0.min + $0.max)/2) })
        let all = BodyRecord(date:day,source:"=example",note:"@例,\"测试\"\n换行",values:complete)
        let protected = BodyRecord(date:day,source:"'示例",note:"-7",values:[key:0,"自定义:自测参考[cm]":12,"tScore":-0.1])
        let csv = BodyImport.csv([all,protected],metrics:metrics)
        let exported = String(decoding:csv,as:UTF8.self)
        precondition(exported.contains("'=example") && exported.contains("'@例") && exported.contains("''示例"))
        let decoded = try parse(csv)
        precondition(decoded.warnings.isEmpty && decoded.records.count == 2)
        for (a,b) in zip([all,protected],decoded.records) {
            precondition(a.source == b.source && a.note == b.note && a.date == b.date && a.values == b.values)
        }
        let template = String(decoding:BodyImport.csv([],metrics:metrics),as:UTF8.self)
        precondition(template.split(separator:",").count == metrics.count+3)
        for metric in metrics {
            for alias in [metric.name,metric.id] + metric.aliases {
                let v = complete[metric.id]!
                check(try read("日期,\(alias)\n2024-03-01,\(v)"),[metric.id:v])
            }
        }
        let workbook = try parse(makeWorkbook(),xlsx:true)
        check(workbook,["weight":63.5,"fatPct":23.1,"zScore":-1.1])
        precondition(workbook.records[0].date == day && workbook.records[0].source == "医院")
        let legacy = try parse(makeWorkbook(legacy:true),xlsx:true)
        precondition(legacy.records[0].date == day)
        reject(try makeWorkbook(formula:true),xlsx:true)
        reject(try makeWorkbook(dtd:true),xlsx:true)
        print("BodyImport checks passed (\(metrics.count) metrics, all aliases, units, dates, validation, CSV, TSV, GB18030, XLSX and safety checks)")
    }

    private static func makeWorkbook(legacy: Bool = false, formula: Bool = false, dtd: Bool = false) throws -> Data {
        let dir = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:dir) }
        func write(_ name:String, _ s:String) throws {
            let file = dir.appending(path:name)
            try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
            try Data(s.utf8).write(to:file)
        }
        try write("xl/workbook.xml","""
            <workbook xmlns:r="https://example.invalid"><workbookPr date1904="\(legacy ? 1 : 0)"/>
            <sheets><sheet name="test" r:id="rId2" /></sheets></workbook>
            """)
        try write("xl/_rels/workbook.xml.rels","""
            <Relationships><Relationship Id="rId2" Target="/xl/worksheets/sheet2.xml"/></Relationships>
            """)
        try write("xl/sharedStrings.xml","""
            <sst><si><t>date</t></si><si><t>source</t></si><si><r><t>医</t></r><r><t>院</t></r></si></sst>
            """)
        try write("xl/styles.xml","""
            <styleSheet><cellXfs><xf numFmtId="0"/><xf numFmtId="14"/><xf numFmtId="10"/></cellXfs></styleSheet>
            """)
        try write("xl/worksheets/sheet2.xml","""
            \(dtd ? "<!DOCTYPE worksheet>" : "")<worksheet><sheetData>
            <row><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c>
            <c r="D1" t="inlineStr"><is><t>体重</t></is></c><c r="E1" t="inlineStr"><is><t>体脂率</t></is></c>
            <c r="F1" t="inlineStr"><is><t>Z值</t></is></c><c r="G1" t="inlineStr"><is><t>肌酐</t></is></c></row>
            <row><c r="A2" s="1"><v>\(legacy ? 43890 : 45352)</v></c><c r="B2" t="s"><v>2</v></c>
            <c r="D2">\(formula ? "<f>60+3.5</f>" : "")<v>63.5</v></c><c r="E2" s="2"><v>0.231</v></c>
            <c r="F2"><v>-1.1</v></c></row></sheetData></worksheet>
            """)
        let task = Process()
        task.currentDirectoryURL = dir
        task.executableURL = URL(filePath:"/usr/bin/zip")
        task.arguments = ["-q","-r","file.xlsx","xl"]
        try task.run()
        task.waitUntilExit()
        return try Data(contentsOf:dir.appending(path:"file.xlsx"))
    }
}

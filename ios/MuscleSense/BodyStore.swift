import Foundation
import Observation

extension TrainingProfile {
    func bodyInputs(on day:String) -> BodyInputs {
        let ageAt = BodyDate.age(birthday,on:day) ?? (birthday == nil && day == BodyDate.today ? Int(age) : nil)
        return BodyInputs(height:bodyValue(height),age:ageAt,gender:gender,activity:bodyValue(activity))
    }

    var basicInfo: String {
        let years = BodyDate.age(birthday,on:BodyDate.today).map(String.init) ?? age
        return [gender == "不填写" ? "" : gender,years.isEmpty ? "" : years + " 岁",
                height.isEmpty ? "" : height+" cm", weight.isEmpty ? "" : weight+" kg"]
            .filter { !$0.isEmpty }.joined(separator:" · ")
    }

    var infoError: String? {
        if birthday == nil && !age.isEmpty && !(1...120).contains(Int(age) ?? -1) { return "年龄请填写 1 至 120 的整数" }
        let checks:[(String,String?,ClosedRange<Double>)] = [
            ("身高（cm）",height,1...300),("档案体重（kg）",weight,0.01...1500),
            ("目标体重（kg）",goalWeight,0.01...1500),("目标体脂率（%）",goalFat,0.01...100),
            ("活动系数（1 至 3）",activity,1...3)]
        for (label,raw,range) in checks {
            if let raw,!raw.isEmpty,!range.contains(bodyValue(raw) ?? -1) { return "请检查"+label }
        }
        return nil
    }
}

nonisolated struct BodyFile: Sendable {
    var data: Data
    var ext: String
    static func load(_ url:URL,limit:Int = 5*1024*1024) throws -> Self {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let h = try FileHandle(forReadingFrom:url)
        defer { try? h.close() }
        let data = try h.read(upToCount:limit+1) ?? Data()
        guard !data.isEmpty, data.count <= limit else { throw BodyFailure(reason:"文件为空或超过 \(limit / 1024 / 1024) MB。") }
        return Self(data:data,ext:url.pathExtension.lowercased())
    }
}

nonisolated struct BodyFailure: LocalizedError {
    let reason:String
    var errorDescription:String? { reason }
}

@Observable @MainActor final class BodyStore {
    let metrics:[BodyMetric]
    let index:[String:BodyMetric]
    private(set) var records:[BodyRecord] = []
    private(set) var unavailable: String?
    private let folder:URL
    #if os(iOS)
    private let writeOptions: Data.WritingOptions = [.atomic,.completeFileProtection]
    #else
    // Standalone macOS command-line checks do not have iOS data-protection entitlements.
    private let writeOptions: Data.WritingOptions = [.atomic]
    #endif
    private var target: URL { folder.appending(path:"measurements-v1.json") }
    static let fileTypes = ["pdf","jpg","jpeg","png","heic","heif"]
    var groups:[String] {
        var seen = Set<String>()
        return metrics.map(\.group).filter { seen.insert($0).inserted }
    }
    var allMetrics:[BodyMetric] {
        var custom = Set<String>()
        for record in records { custom.formUnion(record.values.keys.filter { index[$0] == nil }) }
        return metrics + custom.sorted().compactMap(BodyMetric.custom)
    }
    func metric(_ key:String) -> BodyMetric? { index[key] ?? BodyMetric.custom(key) }
    func items(_ record:BodyRecord) -> [BodyMetric] {
        metrics.filter { record.values[$0.id] != nil } + record.values.keys.sorted().compactMap(BodyMetric.custom)
    }
    func latest(_ key:String) -> BodyRecord? { records.first { $0.values[key] != nil } }

    init(directory: URL? = nil, dictionary:URL? = nil) {
        var name = "BodyMeasurements"
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-isolatedCoach") { name = "UITestBody" }
        #endif
        let base = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
        folder = directory ?? base.appending(path:name)
        let url = dictionary ?? Bundle.main.url(forResource:"metrics",withExtension:"json",subdirectory:"content")
        metrics = url.flatMap { try? JSONDecoder().decode([BodyMetric].self,from:Data(contentsOf:$0)) } ?? []
        index = Dictionary(uniqueKeysWithValues:metrics.map { ($0.id,$0) })
        #if DEBUG
        if directory == nil && name == "UITestBody" && args.contains("-resetCoach") {
            try? FileManager.default.removeItem(at:folder)
        }
        #endif
        if metrics.isEmpty { unavailable = "无法加载体测指标表，暂时不能修改记录。"; return }
        if FileManager.default.fileExists(atPath:target.path) {
            do {
                let saved = try JSONDecoder().decode([BodyRecord].self,from:Data(contentsOf:target))
                guard Set(saved.map(\.id)).count == saved.count else { throw CocoaError(.fileReadCorruptFile) }
                records = saved
            } catch { unavailable = "暂时无法读取体测数据。原始文件已保留，当前为只读模式。" }
        }
    }

    func file(_ key:String?) -> URL? {
        guard let key, let dot = key.lastIndex(of:"."),
              UUID(uuidString:String(key[..<dot])) != nil,
              Self.fileTypes.contains(String(key[key.index(after:dot)...])) else { return nil }
        return folder.appending(path:key)
    }

    private func prepare() throws {
        if let unavailable { throw BodyFailure(reason:unavailable) }
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var dir = folder
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try dir.setResourceValues(flags)
    }
    private func commit(_ updated:[BodyRecord]) throws {
        try prepare()
        let sorted = updated.sorted { $0.date > $1.date }
        try JSONEncoder().encode(sorted).write(to:target,options:writeOptions)
        records = sorted
    }
    func save(_ draft:BodyRecord, fileData:BodyFile? = nil) throws {
        if let problem = draft.issue(index) { throw BodyFailure(reason:problem) }
        var value = draft
        if records.contains(where:{ $0.id != value.id && $0.fingerprint == value.fingerprint }) {
            throw BodyFailure(reason:"同一天已有数值完全相同的记录，请编辑原记录。")
        }
        let old = records.first { $0.id == value.id }
        var written:URL?
        if let fileData {
            let key = UUID().uuidString + "." + fileData.ext
            guard let url = file(key), !fileData.data.isEmpty, fileData.data.count <= 10*1024*1024 else {
                throw BodyFailure(reason:"原件仅支持 10 MB 以内的 PDF、JPEG、PNG 或 HEIC。")
            }
            try prepare()
            try fileData.data.write(to:url,options:writeOptions)
            value.attachment = key
            written = url
        }
        do { try commit([value]+records.filter { $0.id != value.id }) }
        catch { if let written { try? FileManager.default.removeItem(at:written) }; throw error }
        if old?.attachment != value.attachment, let url = file(old?.attachment) { try? FileManager.default.removeItem(at:url) }
    }
    func insert(_ incoming:[BodyRecord]) throws -> Int {
        var known = Set(records.map(\.fingerprint))
        var ids = Set(records.map(\.id))
        var add:[BodyRecord] = []
        for var entry in incoming {
            if let problem = entry.issue(index) { throw BodyFailure(reason:problem) }
            guard known.insert(entry.fingerprint).inserted else { continue }
            if !ids.insert(entry.id).inserted { entry.id = UUID() }
            entry.attachment = nil
            add.append(entry)
        }
        guard !add.isEmpty else { throw BodyFailure(reason:"这些记录已存在，没有重复写入。") }
        try commit(add+records)
        return add.count
    }
    func remove(_ id:UUID) throws {
        let url = file(records.first(where:{ $0.id == id })?.attachment)
        try commit(records.filter { $0.id != id })
        if let url { try? FileManager.default.removeItem(at:url) }
    }
}

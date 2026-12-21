import Foundation

nonisolated struct BodyMetric: Identifiable, Codable, Sendable {
    let id, name, unit, group: String
    let aliases: [String]
    let min, max: Double

    var suffix: String { unit == "比值" ? "" : unit }
    func accepts(_ value: Double) -> Bool { value.isFinite && value >= min && value <= max }

    static func custom(_ key: String) -> Self? {
        guard key.hasPrefix("自定义:"), key.last == "]", let split = key.lastIndex(of:"[") else { return nil }
        let name = String(key[..<split].dropFirst(4))
        let unit = String(key[key.index(after:split)...].dropLast())
        guard !name.isEmpty, name.count <= 40, unit.count <= 20,
              (name+unit).rangeOfCharacter(from:CharacterSet(charactersIn:",[]［］")) == nil,
              (name+unit).rangeOfCharacter(from:.controlCharacters) == nil else { return nil }
        return Self(id:key,name:name,unit:unit,group:"自定义",aliases:[],min:-1e12,max:1e12)
    }
}

nonisolated enum BodyDate {
    static let calendar = Calendar(identifier:.gregorian)
    static func string(_ date: Date) -> String {
        let c = calendar.dateComponents([.year,.month,.day],from:date)
        return String(format:"%04d-%02d-%02d",c.year!,c.month!,c.day!)
    }
    static var today: String { string(.now) }
    static func date(_ key: String) -> Date? {
        let parts = key.split(separator:"-").compactMap { Int($0) }
        guard key.count == 10, parts.count == 3, (1900...9999).contains(parts[0]),
              let day = calendar.date(from:DateComponents(year:parts[0],month:parts[1],day:parts[2],hour:12)),
              string(day) == key else { return nil }
        return day
    }
    static func age(_ birthday:String?, on day:String) -> Int? {
        guard let birthday,let birth = date(birthday),let at = date(day), at >= birth else { return nil }
        return calendar.dateComponents([.year],from:birth,to:at).year
    }
}

nonisolated struct BodyInputs: Codable, Equatable, Sendable {
    var height: Double?
    var age: Int?
    var gender: String?
    var activity: Double?
}

nonisolated struct BodyRecord: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var date: String
    var source: String
    var note: String
    var values: [String:Double]
    var inputs: BodyInputs?
    var attachment: String?

    // Do not include notes or machine names in the duplicate key. Suppress
    // binary round-off when converting a second export of the same report.
    var fingerprint: String {
        date + "|" + values.keys.sorted().map { key in
            "\(key.utf8.count):\(key)=\(String(format:"%.11g",values[key]!))"
        }.joined(separator:"|")
    }
    var calculated: [String:Double] {
        var estimates: [String:Double] = [:]
        let h = values["height"] ?? inputs?.height
        if let w = values["weight"], w > 0 {
            if let h, h > 0 {
                estimates["bmi"] = w / pow(h/100,2)
                if let age = inputs?.age, (19...78).contains(age),
                   let gender = inputs?.gender, ["男","女"].contains(gender) {
                    let resting = 10*w + 6.25*h - 5*Double(age) + (gender == "男" ? 5 : -161)
                    if resting > 0 { estimates["rmr"] = resting }
                }
            }
            if let fat = values["fatMass"] ?? values["fatPct"].map({ w*$0/100 }), (0...w).contains(fat) {
                estimates["fatMass"] = fat
                estimates["ffm"] = w-fat
            }
        }
        if let waist = values["waist"] {
            if let h, h > 0 { estimates["whtr"] = waist/h }
            if let hip = values["hip"], hip > 0 { estimates["whr"] = waist/hip }
        }
        if let rmr = values["rmr"] ?? estimates["rmr"], let pal = inputs?.activity,
           (1...3).contains(pal) {
            estimates["tdee"] = rmr*pal
        }
        return estimates.filter { $0.value.isFinite && values[$0.key] == nil }
    }
    func reading(_ key:String) -> Double? { values[key] ?? calculated[key] }
    func issue(_ index:[String:BodyMetric]) -> String? {
        guard BodyDate.date(date) != nil, date <= BodyDate.today else { return "请检查测量日期，不能晚于今天。" }
        guard !values.isEmpty else { return "请填写至少一项测量结果。" }
        guard source.count <= 100, note.count <= 500 else { return "来源最多 100 字，备注最多 500 字。" }
        var customNames = Set<String>()
        for (key,value) in values {
            guard let metric = index[key] ?? BodyMetric.custom(key) else { return "无法识别项目 \(key)" }
            if metric.group == "自定义" {
                let label = metric.name.precomposedStringWithCompatibilityMapping.lowercased().filter { !$0.isWhitespace && $0 != "_" }
                guard !label.isEmpty,customNames.insert(label).inserted else { return "请检查自定义指标名称是否为空或重复。" }
                if customNames.count > 60 { return "单份报告最多添加 60 个自定义指标。" }
            }
            if !metric.accepts(value) { return "请核对\(metric.name)的数值和单位 \(metric.suffix)" }
        }
        return nil
    }
}

nonisolated func bodyNumber(_ value:Double, digits:Int = 3) -> String {
    if value != 0 && abs(value) < pow(10.0,-Double(digits)) { return String(value) }
    return value.formatted(.number.locale(Locale(identifier:"en_US_POSIX")).precision(.fractionLength(0...digits)).grouping(.never))
}
nonisolated func bodyValue(_ input:String?) -> Double? {
    guard let text = input?.trimmingCharacters(in:.whitespacesAndNewlines),
          !text.contains(","), let d = Double(text), d.isFinite else { return nil }
    return d
}

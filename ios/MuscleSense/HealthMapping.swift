import Foundation

/// Historical samples keep their capture time zone if the provider supplies one.
nonisolated struct HealthPoint: Sendable {
    let date: Date
    let zone: TimeZone?
    let origin: String
    let field: String
    let value: Double
}

nonisolated struct HealthPreview: Sendable {
    var rows: [BodyRecord] = []
    var duplicate = 0
    var invalid = 0
    var truncated = false

    private struct Key: Hashable {
        let date: String
        let field: String
        let value: Double
        init(_ date: String, _ field: String, _ value: Double) {
            self.date = date
            self.field = field
            self.value = (value*1_000_000).rounded()/1_000_000
        }
    }

    // Deduplicate one reading at a time so partial grants and reports containing
    // other fields do not recreate previously imported samples.
    static func matching(_ samples: [HealthPoint], previous: [BodyRecord],
                         metrics: [String:BodyMetric], today: String = BodyDate.today) -> Self {
        var result = Self()
        var seen = Set<Key>()
        for prior in previous {
            for (field, value) in prior.values { seen.insert(Key(prior.date,field,value)) }
        }
        let sorted = samples.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            if $0.origin != $1.origin { return $0.origin < $1.origin }
            return ($0.zone?.identifier ?? "") < ($1.zone?.identifier ?? "")
        }
        var latest: HealthPoint?
        for sample in sorted {
            var calendar = Calendar(identifier:.gregorian)
            calendar.timeZone = sample.zone ?? .current
            let parts = calendar.dateComponents([.year,.month,.day,.hour,.minute,.second],from:sample.date)
            let day = String(format:"%04d-%02d-%02d",parts.year!,parts.month!,parts.day!)
            let key = Key(day,sample.field,sample.value)
            guard day <= today, day >= "1900-01-01", metrics[key.field]?.accepts(key.value) == true else {
                result.invalid += 1; continue
            }
            guard seen.insert(key).inserted else { result.duplicate += 1; continue }
            if latest?.date != sample.date || latest?.zone != sample.zone || latest?.origin != sample.origin ||
                result.rows.last?.values[sample.field] != nil {
                guard result.rows.count < 500 else { result.truncated = true; break }
                let timestamp = String(format:"%02d:%02d:%02d",parts.hour!,parts.minute!,parts.second!)
                let note = timestamp + " " + calendar.timeZone.identifier
                let source = "Apple 健康 · " + String(sample.origin.prefix(80))
                result.rows.append(BodyRecord(date:day,source:source,note:note,values:[:]))
            }
            result.rows[result.rows.count-1].values[sample.field] = key.value
            latest = sample
        }
        return result
    }
}

nonisolated struct HealthWorkout: Identifiable, Sendable {
    let id: UUID
    let start: Date
    let end: Date
    let active: TimeInterval
    var key: String { "musclesense.workout."+id.uuidString }

    init?(id: UUID, start: Date, end: Date?, active: TimeInterval, count: Int, now: Date = .now) {
        guard let end, end <= now, active.isFinite, active >= 1, count > 0,
              active <= end.timeIntervalSince(start)+0.001 else { return nil }
        self.id = id
        self.start = start
        self.end = end
        self.active = active
    }
}

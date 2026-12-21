import Foundation

nonisolated struct RecordingMark: Codable, Identifiable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable { case exercise, set, correction, framing, repetition }
    var id = UUID()
    let kind:Kind
    let time:Double
    let exerciseID:String
    let name:String
    let message:String
    var label:String {
        switch kind {
        case .exercise: name
        case .set,.repetition: name+" · "+message
        case .correction,.framing: message
        }
    }
}

nonisolated struct RecordingEntry: Codable, Identifiable, Equatable, Sendable {
    let id:UUID
    let created:Date
    let day:String
    let sessionID:UUID?
    var marks:[RecordingMark]
    var duration:Double = 0
    var bytes:Int64 = 0
    var note:String?

    var exercises:[RecordingMark] { marks.filter { $0.kind == .exercise } }
    var name:String {
        var seen = Set<String>()
        let names = exercises.compactMap { seen.insert($0.exerciseID).inserted ? $0.name : nil }
        if names.count > 2 { return names.prefix(2).joined(separator:"、")+" 等 \(names.count) 个动作" }
        return names.isEmpty ? "训练录像" : names.joined(separator:"、")
    }
    var issues:Int { marks.filter { $0.kind == .correction }.count }
    var sets:Int { marks.filter { $0.kind == .set }.count }
    func active(at t:Double) -> RecordingMark? { marks.last { $0.kind == .exercise && $0.time <= t } }
    mutating func append(_ kind:RecordingMark.Kind, at t:Double, id:String, name:String, message:String="") {
        guard t.isFinite,t>=0 else { return }
        let next = RecordingMark(kind:kind,time:max(t,marks.last?.time ?? 0),exerciseID:id,name:name,message:message)
        marks.append(next)
    }
    mutating func finish(seconds:Double,size:Int64,detail:String?) {
        duration = seconds.isFinite ? max(0,seconds) : 0
        bytes = size
        marks = marks.filter { $0.time <= duration }
        note = detail
    }
}

nonisolated func recordingClock(_ seconds:Double) -> String {
    let value = seconds.isFinite ? Int(min(999999999,max(0,seconds))) : 0
    if value >= 3600 { return String(format:"%d:%02d:%02d",value/3600,value/60%60,value%60) }
    return String(format:"%02d:%02d",value/60,value%60)
}

/// Record sustained cues, suppress a single noisy frame and repeated prompts.
/// Timing always comes from the video timeline, never from a wall clock.
nonisolated struct CueGate: Sendable {
    private var candidate = ""
    private var start = 0.0
    private var last = -1.0
    private var samples = 0
    private var emitted = false
    private var previous = ""
    private var lastEvent = -100.0

    mutating func push(_ message:String?, framing:Bool, at time:Double) -> Bool {
        guard time.isFinite, time >= 0, time > last else { return false }
        defer { last = time }
        guard let message,!message.isEmpty else { candidate = "";samples = 0;return false }
        if message != candidate || time-last > 0.85 {
            candidate = message; start = time; samples = 1; emitted = false
            return false
        }
        samples += 1
        guard !emitted, samples >= 3, time-start >= (framing ? 1.8 : 0.35),
              time-lastEvent > (message == previous ? 6.0 : 1.5) else { return false }
        previous = message;lastEvent = time;emitted = true
        return true
    }
}


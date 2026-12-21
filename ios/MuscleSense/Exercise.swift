import Foundation
import Observation

enum BodyModel: String, CaseIterable, Identifiable {
    case male, female

    var id: String { rawValue }
    var label: String { self == .male ? "男" : "女" }
    var scale: Float { self == .male ? 1 : 0.963 }
}

struct Muscle: Decodable, Identifiable {
    let id: Int
    let key: String
    let name: String
}

struct Exercise: Decodable, Identifiable {
    let id: String
    let name: String
    let region: String
    let muscle: String
    let secondary: String
    let primaryIds: [Int]
    let secondaryIds: [Int]
    let equipment: String
    let cue: String
    let steps: [String]
    let mistake: String
    let source: URL
    let sourceName: String
    let equipmentIds: [String]?

    var equipmentNames: [String] {
        equipment.split(separator: "、")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    func motionName(for model: BodyModel) -> String { id + "-" + model.rawValue }

    func thumbnail(for model: BodyModel) -> String {
        let asset = switch region {
        case "胸部": "chest"
        case "背部": "back"
        case "腿部": "legs"
        case "肩部": "shoulders"
        case "手臂": "arms"
        case "核心": "core"
        default: ""
        }
        guard !asset.isEmpty else { return "brand_mark" }
        return "muscle_" + asset + (model == .female ? "_female" : "")
    }

    var focus: MuscleFocus {
        switch id {
        case "leg-curl", "seated-leg-curl": return MuscleFocus(0.632, 0.75, 168)
        case "kettlebell-deadlift", "trap-bar-deadlift", "romanian-deadlift": return MuscleFocus(0.78, 0.92, 144)
        case "hip-adduction": return MuscleFocus(0.715, 0.62, 14)
        case "hip-abduction": return MuscleFocus(0.838, 0.65, 125)
        case "glute-bridge", "band-bridge": return MuscleFocus(0.824, 0.68, 164)
        case "calf-raise", "seated-calf-raise": return MuscleFocus(0.245, 0.55, 161)
        case "leg-press": return MuscleFocus(0.667, 0.83, 38)
        case "lateral-raise", "lateral-machine": return MuscleFocus(1.306, 0.52, 58)
        case "db-shrug", "smith-shrug": return MuscleFocus(1.374, 0.57, 173)
        case "rear-fly", "reverse-pec-deck": return MuscleFocus(1.31, 0.57, 142)
        case "triceps-kickback", "skullcrusher", "dip", "assisted-dip", "cable-pushdown":
            return MuscleFocus(1.195, 0.63, 142)
        case "reverse-curl": return MuscleFocus(1.05, 0.68, 47)
        case "back-extension": return MuscleFocus(1.00, 0.94, 164)
        case "hammer-curl": return MuscleFocus(1.10, 0.73, 25)
        default: break
        }
        return switch region {
        case "胸部": MuscleFocus(1.265, 0.51, 12)
        case "背部": MuscleFocus(1.18, 0.62, 165)
        case "腿部": MuscleFocus(0.63, 0.75, 15)
        case "肩部": MuscleFocus(1.285, 0.48, 53)
        case "手臂": MuscleFocus(1.21, 0.57, 32)
        case "核心": MuscleFocus(1.08, 0.59, -10)
        default: .body
        }
    }

    func involves(_ id: Int) -> Bool { primaryIds.contains(id) || secondaryIds.contains(id) }
}

struct MuscleFocus {
    let centerY: Float
    let height: Float
    let yaw: Float
    static let body = MuscleFocus(0.857, 1.82, 0)

    init(_ centerY: Float, _ height: Float, _ degrees: Float) {
        self.centerY = centerY
        self.height = height
        self.yaw = degrees * .pi / 180
    }
}

@Observable
final class ExerciseLibrary {
    private(set) var exercises: [Exercise] = []
    private(set) var muscles: [Muscle] = []
    private(set) var gear: [Gear] = []
    private(set) var saved: Set<String>
    var model: BodyModel {
        didSet { UserDefaults.standard.set(model.rawValue, forKey: "bodyModel") }
    }

    init() {
        let defaults = UserDefaults.standard
        saved = Set(defaults.stringArray(forKey: "savedExerciseIDs") ?? [])
        model = BodyModel(rawValue: defaults.string(forKey: "bodyModel") ?? "") ?? .male
        do {
            muscles = try Self.load("muscles")
            exercises = try Self.load("exercises")
            gear = try Self.load("equipment")
        } catch {
            print("Library unavailable: \(error)")
        }
    }

    private static func load<T: Decodable>(_ name: String) throws -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "content")
        else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }

    func toggle(_ id: String) {
        if !saved.insert(id).inserted { saved.remove(id) }
        UserDefaults.standard.set(saved.sorted(), forKey: "savedExerciseIDs")
    }

    func gear(for item: Exercise) -> [Gear] {
        gear.filter { item.equipmentIds?.contains($0.id) == true || $0.exercises.contains(item.id) }
    }

    func lessons(for station: Gear) -> [Exercise] {
        exercises.filter { station.exercises.contains($0.id) || $0.equipmentIds?.contains(station.id) == true }
    }

    func results(query: String, region: String?, equipment: String? = nil) -> [Exercise] {
        let keyword = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let alsoMatches = Set(gear.filter { !keyword.isEmpty && $0.matches(keyword, includeUse: false) }.map(\.id))
        return exercises.filter { exercise in
            guard region == nil || exercise.region == region else { return false }
            if let equipment, !exercise.equipmentNames.contains(equipment) { return false }
            if keyword.isEmpty { return true }
            let fields = [exercise.name, exercise.muscle, exercise.secondary, exercise.equipment, exercise.region]
            return !alsoMatches.isDisjoint(with: exercise.equipmentIds ?? []) ||
                fields.contains { $0.localizedStandardContains(keyword) } ||
                muscles.contains { exercise.involves($0.id) && $0.name.localizedStandardContains(keyword) }
        }
    }
}

struct Gear: Identifiable, Decodable {
    let id, name, category, muscles, setup, tip: String
    let aliases, exercises: [String]
    let sizeMm: [Int]
    let source: URL

    var asset: String { "gear-" + id }

    func matches(_ text: String, includeUse: Bool = true) -> Bool {
        let fields = [name, id] + aliases + (includeUse ? [muscles, category] : [])
        let parts = text.split(whereSeparator: { $0.isWhitespace || $0 == "-" })
        return parts.allSatisfy { part in fields.contains { $0.localizedStandardContains(String(part)) } }
    }
}

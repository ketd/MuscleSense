// Run from ios/ with a macOS Swift toolchain:
// xcrun swiftc -O MuscleSense/MotionArchive.swift Tools/VerifyMotionArchive.swift -o /tmp/motion-check
// /tmp/motion-check ../content
import Compression
import Foundation

@main
enum CheckArchive {
    private static func uint(_ value: Int) -> Data {
        withUnsafeBytes(of: UInt32(value).littleEndian) { Data($0) }
    }

    private static func sample(vertices: Int, frames: Int) -> Data {
        var data = Data("MSA1".utf8) + uint(vertices) + uint(3) + uint(frames)
        for number: Float in [3, 2, 45, 8, -1, 0, 0, 0.25] {
            data += uint(Int(number.bitPattern))
        }
        data += uint(0) + uint(1) + uint(vertices - 1)
        data += Data(repeating: 255, count: vertices * 4)
        for i in 0..<(frames * vertices * 8) { data.append(UInt8(truncatingIfNeeded: 53 * i + 11)) }
        return data
    }

    private static func compress(_ data: Data, vertices: Int) -> Data {
        var delta = data
        let first = 48 + 12 + 4 * vertices
        for i in stride(from: data.count - 1, through: first + 8 * vertices, by: -1) {
            delta[i] ^= data[i - 8 * vertices]
        }
        let capacity = data.count + 512
        var output = Data(count: capacity)
        let bytes = output.withUnsafeMutableBytes { dst in
            delta.withUnsafeBytes { src in
                compression_encode_buffer(dst.bindMemory(to: UInt8.self).baseAddress!, capacity,
                                          src.bindMemory(to: UInt8.self).baseAddress!, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        precondition(bytes > 0)
        return Data("MSZ1".utf8) + uint(data.count) + output.prefix(bytes)
    }

    private struct Station: Decodable { let id: String; let exercises: [String] }
    private struct Lesson: Decodable { let id: String; let equipmentIds: [String]? }

    private static func checkIndex(_ root: URL, scenes: [URL]) throws {
        let file = root.appendingPathComponent("equipment.json")
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let catalog = try JSONDecoder().decode([Station].self, from: Data(contentsOf: file))
        let records = try Data(contentsOf: root.appendingPathComponent("exercises.json"))
        let lessons = try JSONDecoder().decode([Lesson].self, from: records)
        let stations = Set(catalog.map(\.id))
        let moves = Set(lessons.map(\.id))
        precondition(stations.count == catalog.count && moves.count == lessons.count)
        for item in catalog {
            let expected = Set(lessons.filter { $0.equipmentIds?.contains(item.id) == true }.map(\.id))
            precondition(Set(item.exercises) == expected, "Inconsistent links for " + item.id)
        }
        precondition(lessons.allSatisfy { Set($0.equipmentIds ?? []).isSubset(of: stations) })
        var models = Set(stations.map { "gear-" + $0 })
        var thumbnails = models
        for id in moves {
            for gender in ["male", "female"] {
                let name = id + "-" + gender
                models.insert(name)
                thumbnails.insert("preview-" + name)
            }
        }
        precondition(models == Set(scenes.map { $0.deletingPathExtension().lastPathComponent }))
        for name in thumbnails {
            let url = root.appendingPathComponent(name + ".png")
            let header = try Data(contentsOf: url).prefix(8)
            precondition(header.elementsEqual([137, 80, 78, 71, 13, 10, 26, 10]), name)
        }
        print("Checked \(catalog.count) equipment entries, \(lessons.count) lessons and \(thumbnails.count) thumbnails.")
    }

    static func main() throws {
        for n in [3, 4, 8, 17, 42] {
            for k in [1, 2, 9, 32] {
                let plain = sample(vertices: n, frames: k)
                let packed = compress(plain, vertices: n)
                precondition(MotionArchive(plain)?.data == plain)
                precondition(MotionArchive(packed)?.data == plain)
                precondition(MotionArchive(packed.prefix(packed.count / 2)) == nil)
                var broken = packed
                broken.replaceSubrange(4..<8, with: uint(plain.count - 1))
                precondition(MotionArchive(broken) == nil)
                broken.replaceSubrange(4..<8, with: uint(80 * 1024 * 1024 + 1))
                precondition(MotionArchive(broken) == nil)
                var invalid = plain
                invalid.replaceSubrange(48..<52, with: uint(n))
                precondition(MotionArchive(invalid) == nil)
                precondition(MotionArchive(compress(invalid, vertices: n)) == nil)
            }
        }
        guard CommandLine.arguments.count > 1 else { return }
        let fm = FileManager.default
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        let scenes = try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil).filter { $0.pathExtension == "msa" }
        precondition(!scenes.isEmpty)
        try checkIndex(root, scenes: scenes)
        for file in scenes {
            let source = try Data(contentsOf: file)
            guard let decoded = MotionArchive(source) else { fatalError(file.lastPathComponent) }
            if file.lastPathComponent.hasPrefix("gear-") { precondition(decoded.frameCount == 1) }
            if CommandLine.arguments.count > 2 {
                let reference = URL(fileURLWithPath: CommandLine.arguments[2]).appendingPathComponent(file.lastPathComponent)
                let expected = try Data(contentsOf: reference)
                precondition(decoded.data == expected, file.lastPathComponent)
            }
        }
        print("Checked 20 generated fixtures and \(scenes.count) bundled scenes.")
    }
}

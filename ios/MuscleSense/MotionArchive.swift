import Compression
import Foundation

/// One scene, stored as MSA1 or as MSZ1 with raw DEFLATE and frame deltas.
/// The layout is validated before any frame address or Metal buffer is used.
nonisolated struct MotionArchive {
    static let headerSize = 48
    private static let byteLimit = 80 * 1024 * 1024

    let data: Data
    let vertexCount, indexCount, frameCount: Int
    let duration, span, yaw, elevation: Float
    let shadow: SIMD4<Float>

    init?(_ input: Data) {
        let compressed = input.prefix(4).elementsEqual("MSZ1".utf8)
        var bytes: Data
        if compressed {
            guard let plain = Self.inflate(input) else { return nil }
            bytes = plain
        } else {
            bytes = input
        }
        guard bytes.count >= Self.headerSize, bytes.count <= Self.byteLimit,
              bytes.prefix(4).elementsEqual("MSA1".utf8) else { return nil }
        let header = bytes.withUnsafeBytes { raw in
            (0..<12).map { UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: $0 * 4, as: UInt32.self)) }
        }
        let n = Int(header[1]), indices = Int(header[2]), frames = Int(header[3])
        func number(_ i: Int) -> Float { Float(bitPattern: header[i]) }
        guard (1...250_000).contains(n), (3...1_500_000).contains(indices),
              indices.isMultiple(of: 3), (1...32).contains(frames),
              bytes.count == Self.headerSize + indices * 4 + n * (4 + frames * 8),
              (4...11).allSatisfy({ number($0).isFinite }),
              number(4) > 0, number(5) > 0, number(11) >= 0 else { return nil }

        let valid = bytes.withUnsafeBytes { raw in
            for index in 0..<indices {
                let offset = Self.headerSize + index * 4
                let value = raw.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
                if UInt32(littleEndian: value) >= header[1] { return false }
            }
            return true
        }
        guard valid else { return nil }

        if compressed && frames > 1 {
            Self.restore(&bytes, first: Self.headerSize + (indices + n) * 4, stride: n * 8)
        }
        data = bytes
        vertexCount = n
        indexCount = indices
        frameCount = frames
        duration = number(4)
        span = number(5)
        yaw = number(6)
        elevation = number(7)
        shadow = SIMD4(number(9), number(8), number(10), number(11))
    }

    private static func inflate(_ input: Data) -> Data? {
        guard input.count > 8 else { return nil }
        return input.withUnsafeBytes { raw -> Data? in
            let size = Int(UInt32(littleEndian: raw.loadUnaligned(fromByteOffset: 4, as: UInt32.self)))
            guard (headerSize...byteLimit).contains(size) else { return nil }
            // One spare byte distinguishes a full, valid stream from a truncated output buffer.
            var output = Data(count: size + 1)
            let actual = output.withUnsafeMutableBytes { target in
                compression_decode_buffer(
                    target.bindMemory(to: UInt8.self).baseAddress!, size + 1,
                    raw.bindMemory(to: UInt8.self).baseAddress!.advanced(by: 8), raw.count - 8,
                    nil, COMPRESSION_ZLIB
                )
            }
            guard actual == size else { return nil }
            output.removeLast()
            return output
        }
    }

    private static func restore(_ data: inout Data, first: Int, stride: Int) {
        // The first pose is literal. Each later record XORs against its *restored*
        // predecessor. A frame may begin on a four-byte boundary, so use unaligned
        // loads, and never let a vector straddle a frame boundary.
        data.withUnsafeMutableBytes { (raw: UnsafeMutableRawBufferPointer) in
            var start = first + stride
            while start < raw.count {
                let end = start + stride
                while start + 64 <= end {
                    let current = raw.loadUnaligned(fromByteOffset: start, as: SIMD16<UInt32>.self)
                    let previous = raw.loadUnaligned(fromByteOffset: start - stride, as: SIMD16<UInt32>.self)
                    raw.storeBytes(of: current ^ previous, toByteOffset: start, as: SIMD16<UInt32>.self)
                    start += 64
                }
                while start < end {
                    let current = raw.loadUnaligned(fromByteOffset: start, as: UInt32.self)
                    let previous = raw.loadUnaligned(fromByteOffset: start - stride, as: UInt32.self)
                    raw.storeBytes(of: current ^ previous, toByteOffset: start, as: UInt32.self)
                    start += 4
                }
            }
        }
    }
}

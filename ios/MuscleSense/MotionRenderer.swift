import MetalKit

/// MSA1 packs a shared topology and a sequence of full three-dimensional poses.
/// Validate before submitting any indices or offsets to Metal.
nonisolated struct MotionMesh {
    let name: String
    let buffer: MTLBuffer
    let indexCount: Int
    let vertexCount: Int
    let frameCount: Int
    let duration: Double
    let span: Float
    let yaw: Float
    let elevation: Float
    let shadow: SIMD4<Float>
    var colorOffset: Int { indexCount * 4 }
    var frameOffset: Int { colorOffset + vertexCount * 4 }

    @concurrent static func load(_ name: String, device: MTLDevice) async -> sending MotionMesh? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "msa", subdirectory: "content"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              !Task.isCancelled, let archive = MotionArchive(data), !Task.isCancelled
        else { return nil }
        return archive.data.withUnsafeBytes { bytes in
            let header = MotionArchive.headerSize
            guard let start = bytes.baseAddress?.advanced(by: header),
                  let buffer = device.makeBuffer(bytes: start, length: bytes.count - header, options: .storageModeShared)
            else { return nil }
            return MotionMesh(name: name, buffer: buffer, indexCount: archive.indexCount,
                              vertexCount: archive.vertexCount, frameCount: archive.frameCount,
                              duration: Double(archive.duration), span: archive.span, yaw: archive.yaw,
                              elevation: archive.elevation, shadow: archive.shadow)
        }
    }
}

/// Angles are relative to the suggested view so the framing survives body changes.
struct MotionCamera {
    var yaw: Float = 0
    var tilt: Float = 0
    var zoom: Float = 1
    var shift = SIMD2<Float>.zero

    mutating func rotate(_ dx: Float, _ dy: Float, from initial: Float) {
        yaw = (yaw - dx * 320).truncatingRemainder(dividingBy: 360)
        tilt = min(80, max(-80, initial + tilt + dy * 165)) - initial
    }

    mutating func reframe(_ delta: SIMD2<Float>, scale: Float = 1, anchor: SIMD2<Float> = .zero) {
        let previous = zoom
        zoom = min(3.5, max(1, zoom * scale))
        let bound = SIMD2<Float>(repeating: (zoom - 1) * 0.5)
        // Keep the point under the fingertips fixed even as the zoom reaches its limit.
        let target = anchor + (shift - anchor) * (zoom / previous) + delta
        shift = simd_clamp(target, -bound, bound)
    }
}

@MainActor
final class MotionRenderer {
    static let shared = MotionRenderer()
    let device: MTLDevice
    let sampleCount: Int
    private let queue: MTLCommandQueue
    private let subject: MTLRenderPipelineState
    private let backdrop: MTLRenderPipelineState
    private let depth: MTLDepthStencilState

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        let samples = device.supportsTextureSampleCount(4) ? 4 : 1
        func pipeline(_ name: String) -> MTLRenderPipelineState? {
            let config = MTLRenderPipelineDescriptor()
            config.vertexFunction = library.makeFunction(name: name + "Vertex")
            config.fragmentFunction = library.makeFunction(name: name + "Fragment")
            config.colorAttachments[0].pixelFormat = .bgra8Unorm
            config.depthAttachmentPixelFormat = .depth32Float
            config.rasterSampleCount = samples
            return try? device.makeRenderPipelineState(descriptor: config)
        }
        let config = MTLDepthStencilDescriptor()
        config.isDepthWriteEnabled = true
        config.depthCompareFunction = .less
        guard let subject = pipeline("motion"), let backdrop = pipeline("studio"),
              let depth = device.makeDepthStencilState(descriptor: config) else { return nil }
        self.device = device
        self.sampleCount = samples
        self.queue = queue
        self.subject = subject
        self.backdrop = backdrop
        self.depth = depth
    }

    private struct ViewParameters {
        var right, up, toward: SIMD4<Float>
        var framing, shadow: SIMD4<Float>
    }

    func draw(in view: MTKView, mesh: MotionMesh, camera: MotionCamera, progress: Double) {
        guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        // One set of vertices spans the ascent. Reverse on the return stroke.
        let key = Float(mesh.frameCount - 1) * Float(0.5 - 0.5 * cos(progress * 2 * .pi))
        let i = Int(key)
        let j = min(i + 1, mesh.frameCount - 1)
        let yaw = (mesh.yaw + camera.yaw) * .pi / 180
        let pitch = min(80, max(-80, mesh.elevation + camera.tilt)) * .pi / 180
        let right = SIMD3(cos(yaw), 0, -sin(yaw))
        let toward = SIMD3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
        let size = SIMD2(Float(drawable.texture.width), Float(drawable.texture.height))
        let ratio = min(size.x, size.y) / size
        let scale = ratio * (2 * camera.zoom / mesh.span)
        let translation = 2 * ratio * camera.shift
        var params = ViewParameters(right: SIMD4(right, key - Float(i)), up: SIMD4(simd_cross(toward, right), 0),
                                    toward: SIMD4(toward, 0),
                                    framing: SIMD4(scale.x, scale.y, translation.x, translation.y),
                                    shadow: mesh.shadow)
        encoder.setVertexBytes(&params, length: MemoryLayout<ViewParameters>.stride, index: 0)
        encoder.setRenderPipelineState(backdrop)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.setRenderPipelineState(subject)
        encoder.setDepthStencilState(depth)
        encoder.setVertexBuffer(mesh.buffer, offset: mesh.colorOffset, index: 1)
        encoder.setVertexBuffer(mesh.buffer, offset: mesh.frameOffset + mesh.vertexCount * 8 * i, index: 2)
        encoder.setVertexBuffer(mesh.buffer, offset: mesh.frameOffset + mesh.vertexCount * 8 * j, index: 3)
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: mesh.indexCount, indexType: .uint32,
                                      indexBuffer: mesh.buffer, indexBufferOffset: 0)
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
    }
}

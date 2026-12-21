import MetalKit

/// One shared GPU pipeline and two mesh buffers. Each view owns its own pick texture.
@MainActor
final class AtlasRenderer {
    static let shared = AtlasRenderer()

    private struct Mesh {
        let buffer: MTLBuffer
        let indexOffset: Int
        let count: Int

        init?(_ body: BodyModel, device: MTLDevice) {
            guard let url = Bundle.main.url(forResource: "atlas-" + body.rawValue,
                                            withExtension: "bin", subdirectory: "content"),
                  let data = try? Data(contentsOf: url, options: .mappedIfSafe), data.count > 8 else { return nil }
            let vertices = Int(data.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
            let indices = Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self) })
            let offset = vertices * 16
            guard vertices > 0, indices > 0, indices % 3 == 0, offset + indices * 4 + 8 == data.count,
                  let memory = data.withUnsafeBytes({ bytes in
                      bytes.baseAddress.flatMap {
                          device.makeBuffer(bytes: $0.advanced(by: 8), length: bytes.count - 8, options: .storageModeShared)
                      }
                  }) else { return nil }
            buffer = memory
            count = indices
            indexOffset = offset
        }
    }

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let depth: MTLDepthStencilState
    private var models: [BodyModel: Mesh] = [:]

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }
        let state = MTLRenderPipelineDescriptor()
        state.vertexFunction = library.makeFunction(name: "atlasVertex")
        state.fragmentFunction = library.makeFunction(name: "atlasFragment")
        state.colorAttachments[0].pixelFormat = .bgra8Unorm
        state.colorAttachments[1].pixelFormat = .r8Uint
        state.depthAttachmentPixelFormat = .depth32Float
        let descriptor = MTLDepthStencilDescriptor()
        descriptor.isDepthWriteEnabled = true
        descriptor.depthCompareFunction = .less
        guard let pipeline = try? device.makeRenderPipelineState(descriptor: state),
              let depth = device.makeDepthStencilState(descriptor: descriptor) else { return nil }
        self.device = device
        self.queue = queue
        self.pipeline = pipeline
        self.depth = depth
        for body in BodyModel.allCases { models[body] = Mesh(body, device: device) }
    }

    func supports(_ body: BodyModel) -> Bool { models[body] != nil }

    final class SelectionMap {
        fileprivate var texture: MTLTexture?
        fileprivate var commands: MTLCommandBuffer?

        func read(_ tap: CGPoint, in bounds: CGRect) -> Int? {
            guard bounds.contains(tap), let texture, let commands else { return nil }
            commands.waitUntilCompleted()
            guard commands.status == .completed else { return nil }
            let x = min(texture.width - 1, Int(tap.x * CGFloat(texture.width) / bounds.width))
            let y = min(texture.height - 1, Int(tap.y * CGFloat(texture.height) / bounds.height))
            var id: UInt8 = 0
            texture.getBytes(&id, bytesPerRow: 1, from: MTLRegionMake2D(x, y, 1, 1), mipmapLevel: 0)
            return (1...109).contains(id) ? Int(id) : nil
        }
    }

    func draw(view: MTKView, body: BodyModel, camera: SIMD4<Float>, roles: [UInt8], selection: SelectionMap) {
        guard let mesh = models[body], let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable, let commands = queue.makeCommandBuffer() else { return }
        let width = drawable.texture.width
        let height = drawable.texture.height
        if selection.texture?.width != width || selection.texture?.height != height {
            let spec = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Uint, width: width,
                                                                 height: height, mipmapped: false)
            spec.usage = .renderTarget
            spec.storageMode = .shared
            selection.texture = device.makeTexture(descriptor: spec)
        }
        guard let texture = selection.texture else { return }
        pass.colorAttachments[1].texture = texture
        pass.colorAttachments[1].loadAction = .clear
        pass.colorAttachments[1].clearColor = MTLClearColorMake(0, 0, 0, 0)
        pass.colorAttachments[1].storeAction = .store
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        var settings = camera
        settings.w = Float(height) / Float(width)
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setVertexBuffer(mesh.buffer, offset: 0, index: 0)
        encoder.setVertexBytes(&settings, length: MemoryLayout.size(ofValue: settings), index: 1)
        roles.withUnsafeBytes { bytes in
            if let base = bytes.baseAddress { encoder.setVertexBytes(base, length: bytes.count, index: 2) }
        }
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: mesh.count, indexType: .uint32,
                                      indexBuffer: mesh.buffer, indexBufferOffset: mesh.indexOffset)
        encoder.endEncoding()
        commands.present(drawable)
        commands.commit()
        selection.commands = commands
    }
}

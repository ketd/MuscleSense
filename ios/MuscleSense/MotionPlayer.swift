import MetalKit
import SwiftUI

/// A monotonic clock shared between Metal and the transport. Changing speed,
/// switching models or hiding the scene first anchors the current phase.
struct DemoPlayback {
    var playing = true
    var slow = false
    var camera = MotionCamera()
    private var anchor = 0.0
    private var lastChange = 0.0
    private(set) var rate = 0.0

    var fraction: Double {
        guard rate != 0 else { return anchor }
        return (anchor + (CACurrentMediaTime() - lastChange) * rate).truncatingRemainder(dividingBy: 1)
    }

    mutating func seek(_ position: Double) {
        anchor = min(1, max(0, position))
        lastChange = CACurrentMediaTime()
    }

    mutating func setRate(_ newValue: Double) {
        guard rate != newValue else { return }
        seek(fraction)
        rate = newValue
    }
}

struct MotionPlayer: View {
    let name: String
    @Binding var playback: DemoPlayback
    var inspection = false
    @Environment(\.scenePhase) private var phase
    @State private var mesh: MotionMesh?
    @State private var failed = false
    @State private var scrubbing = false
    @State private var showHint = true
    private var loaded: Bool { mesh?.name == name }
    private var rate: Double {
        guard !inspection, loaded, let mesh, mesh.frameCount > 1, phase == .active, playback.playing, !scrubbing else { return 0 }
        return (playback.slow ? 0.5 : 1) / mesh.duration
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Color.paper
                if loaded, let mesh, let renderer = MotionRenderer.shared {
                    stage(renderer, mesh)
                } else if failed {
                    Label("暂时无法显示 3D 演示", systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                } else {
                    ProgressView().accessibilityLabel("正在加载模型")
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxHeight: 450)
            .clipShape(RoundedRectangle(cornerRadius: 18))

            if !inspection { controls.disabled(!loaded) }
        }
        .task(id: name) {
            failed = false
            scrubbing = false
            mesh = nil
            if let renderer = MotionRenderer.shared {
                let next = await MotionMesh.load(name, device: renderer.device)
                guard !Task.isCancelled else { return }
                mesh = next
            }
            failed = mesh == nil
        }
        .onChange(of: rate, initial: true) { playback.setRate(rate) }
        .onDisappear { playback.setRate(0) }
    }

    private func stage(_ renderer: MotionRenderer, _ mesh: MotionMesh) -> some View {
        MotionSurface(renderer: renderer, mesh: mesh, playback: $playback)
            .accessibilityElement()
            .accessibilityLabel(inspection ? "三维器械模型" : (playback.playing ? "暂停 3D 演示" : "播放 3D 演示"))
            .accessibilityIdentifier("demo-" + name)
            .accessibilityAddTraits(inspection ? .isImage : .isButton)
            .accessibilityValue(viewDescription)
            .accessibilityAction {
                if inspection { playback.camera = MotionCamera() }
                else { playback.playing.toggle() }
            }
            .accessibilityAction(named: "向左旋转") { playback.camera.yaw -= 30 }
            .accessibilityAction(named: "向右旋转") { playback.camera.yaw += 30 }
            .accessibilityAction(named: "放大") { playback.camera.reframe(.zero, scale: 1.35) }
            .accessibilityAction(named: "缩小") { playback.camera.reframe(.zero, scale: 1 / 1.35) }
            .overlay(alignment: .topTrailing) {
                Button { playback.camera = MotionCamera() } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 38, height: 38)
                        .background(.regularMaterial, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("恢复初始视角")
                .accessibilityIdentifier("resetMotion")
                .padding(7)
            }
            .overlay(alignment: .topLeading) {
                let zoomed = playback.camera.zoom > 1.02
                VStack(alignment: .leading, spacing: 4) {
                    Label(zoomed ? "双指移动" : "拖动旋转", systemImage: zoomed ? "hand.draw" : "rotate.3d")
                    Label(zoomed ? "捏合缩放" : "双指缩放", systemImage: "arrow.up.left.and.arrow.down.right")
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.ink.opacity(0.74))
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding(8)
                .allowsHitTesting(false)
                .opacity(showHint ? 1 : 0)
                .task(id: zoomed) {
                    showHint = true
                    try? await Task.sleep(for: .seconds(3))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.2)) { showHint = false }
                }
            }
    }

    private var viewDescription: String {
        let camera = playback.camera
        return "\(Int(camera.yaw.rounded()))°，\(Int(camera.tilt.rounded()))°，\(Int((camera.zoom * 100).rounded()))%"
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button { playback.playing.toggle() } label: {
                Image(systemName: playback.playing ? "pause.fill" : "play.fill")
                    .font(.headline).frame(width: 44, height: 44)
            }
            .accessibilityLabel(playback.playing ? "暂停" : "继续播放")

            TimelineView(.animation(minimumInterval: 1 / 20, paused: rate == 0)) { _ in
                Slider(value: Binding(get: { playback.fraction }, set: { playback.seek($0) }),
                       in: 0...1, onEditingChanged: { scrubbing = $0 })
                    .tint(Color.muscle)
                    .accessibilityLabel("演示进度")
            }

            Button { playback.slow.toggle() } label: {
                Text(playback.slow ? "0.5×" : "1×")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .frame(width: 58, height: 32).background(Color.paper, in: Capsule())
                    .frame(height: 44)
            }
            .accessibilityIdentifier("speed")
            .accessibilityLabel(playback.slow ? "恢复原速" : "半速播放")
            .accessibilityValue(playback.slow ? "0.5×" : "1×")
        }
    }
}

private struct MotionSurface: UIViewRepresentable {
    let renderer: MotionRenderer
    let mesh: MotionMesh
    @Binding var playback: DemoPlayback

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: renderer.device)
        view.sampleCount = renderer.sampleCount
        view.depthStencilPixelFormat = .depth32Float
        view.preferredFramesPerSecond = 60
        view.clearColor = MTLClearColorMake(244 / 255, 245 / 255, 247 / 255, 1)
        let coordinator = context.coordinator
        view.delegate = coordinator

        let orbit = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.orbit))
        orbit.maximumNumberOfTouches = 1
        let move = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.move))
        move.minimumNumberOfTouches = 2
        let zoom = UIPinchGestureRecognizer(target: coordinator, action: #selector(Coordinator.zoom))
        for gesture in [orbit, move, zoom] {
            gesture.delegate = coordinator
            view.addGestureRecognizer(gesture)
        }
        if mesh.frameCount > 1 {
            view.addGestureRecognizer(UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tap)))
        }
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        context.coordinator.surface = self
        let stopped = playback.rate == 0 || mesh.frameCount == 1
        if view.isPaused != stopped || view.enableSetNeedsDisplay != stopped {
            view.isPaused = stopped
            view.enableSetNeedsDisplay = stopped
        }
        if stopped { view.setNeedsDisplay() }
    }

    static func dismantleUIView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    final class Coordinator: NSObject, MTKViewDelegate, UIGestureRecognizerDelegate {
        var surface: MotionSurface
        init(_ surface: MotionSurface) { self.surface = surface }

        // Pinch and two-finger translation share a focal movement. A drag on
        // the model owns its gesture; the surrounding page remains scrollable.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            gestureRecognizer.view === other.view
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.view is UIScrollView
        }

        @objc func orbit(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view, view.bounds.width > 0, view.bounds.height > 0 else { return }
            let delta = gesture.translation(in: view)
            surface.playback.camera.rotate(Float(delta.x / view.bounds.width), Float(delta.y / view.bounds.height),
                                           from: surface.mesh.elevation)
            gesture.setTranslation(.zero, in: view)
        }

        @objc func move(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view else { return }
            let size = min(view.bounds.width, view.bounds.height)
            guard size > 0 else { return }
            let delta = gesture.translation(in: view)
            surface.playback.camera.reframe(SIMD2(Float(delta.x / size), Float(-delta.y / size)))
            gesture.setTranslation(.zero, in: view)
        }

        @objc func zoom(_ gesture: UIPinchGestureRecognizer) {
            guard let view = gesture.view else { return }
            let size = min(view.bounds.width, view.bounds.height)
            guard size > 0 else { return }
            let point = gesture.location(in: view)
            let anchor = SIMD2(Float((point.x - view.bounds.midX) / size),
                               Float((view.bounds.midY - point.y) / size))
            surface.playback.camera.reframe(.zero, scale: Float(gesture.scale), anchor: anchor)
            gesture.scale = 1
        }

        @objc func tap() { surface.playback.playing.toggle() }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { view.setNeedsDisplay() }

        func draw(in view: MTKView) {
            let playback = surface.playback
            surface.renderer.draw(in: view, mesh: surface.mesh, camera: playback.camera, progress: playback.fraction)
        }
    }
}

import MetalKit
import SwiftUI

struct MuscleAtlas: View {
    @Environment(ExerciseLibrary.self) private var library
    var exercise: Exercise?
    var selected: Muscle?
    var reveal: Bool = false
    var startFromBack = false
    var trainingCounts: [Int:Int]? = nil
    var onPick: ((Int?) -> Void)?
    @State private var angle: Float = 0
    @State private var zoom: Float = 1
    @State private var pan: Float = 0

    private var focus: MuscleFocus {
        exercise?.focus ?? (startFromBack ? MuscleFocus(0.857, 1.82, 180) : .body)
    }
    private var scale: Float { library.model.scale }
    private var height: Float { focus.height * scale / zoom }
    private var degrees: Int { Int((angle * 180 / .pi).rounded()) % 360 }
    private var roles: [UInt8] {
        var table = [UInt8](repeating: 0, count: 256)
        for id in exercise?.primaryIds ?? [] where (1...109).contains(id) { table[id] = 1 }
        for id in exercise?.secondaryIds ?? [] where (1...109).contains(id) { table[id] = 2 }
        if let trainingCounts, let most = trainingCounts.values.max() {
            for (id,count) in trainingCounts where (1...109).contains(id) && count > 0 {
                table[id] = count*2 >= most ? 1 : 2
            }
        }
        if let selected, (1...109).contains(selected.id) { table[selected.id] = reveal ? 3 : 1 }
        return table
    }

    var body: some View {
        ZStack {
            Color.paper
            if let renderer = AtlasRenderer.shared, renderer.supports(library.model) {
                let camera = SIMD4(focus.yaw + angle, (focus.centerY + pan) * scale, height, 0)
                AtlasSurface(renderer: renderer, model: library.model, camera: camera, roles: roles,
                             allowVertical: exercise == nil || zoom > 1,
                             onMove: move, onZoom: magnify, onPick: onPick)
                    .accessibilityElement()
                    .accessibilityLabel((exercise?.muscle ?? "全身") + "三维模型")
                    .accessibilityIdentifier("atlas")
                    .accessibilityValue("\(degrees)°")
                    .accessibilityAdjustableAction { action in angle += action == .increment ? .pi/6 : -.pi/6 }
                controls
            } else if let exercise {
                Image(exercise.thumbnail(for: library.model)).resizable().scaledToFit()
                    .accessibilityLabel(exercise.muscle)
            } else {
                ContentUnavailableView("当前设备无法显示三维模型", systemImage: "cube")
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var controls: some View {
        VStack {
            HStack(alignment: .top) {
                if exercise == nil {
                    Button {
                        angle = cos(angle + focus.yaw) >= 0 ? .pi - focus.yaw : -focus.yaw
                    } label: {
                        Label(cos(angle + focus.yaw) >= 0 ? "看背面" : "看正面", systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.medium)).padding(.horizontal, 12).frame(height: 40)
                            .background(.regularMaterial, in: Capsule())
                    }
                    .accessibilityIdentifier("flipAtlas")
                }
                Spacer()
                VStack(spacing: 0) {
                    tool("plus", "放大") { magnify(1.35) }.disabled(zoom >= 3.5)
                    tool("minus", "缩小") { magnify(1 / 1.35) }.disabled(zoom <= 1)
                }
                .background(.regularMaterial, in: Capsule())
            }
            Spacer()
            HStack {
                Label(exercise == nil ? "点选肌肉" : "左右滑动旋转",
                      systemImage: exercise == nil ? "hand.tap" : "arrow.left.and.right")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(.regularMaterial, in: Capsule())
                    .allowsHitTesting(false)
                Spacer()
                tool("arrow.counterclockwise", "恢复初始角度") {
                    zoom = 1
                    angle = 0
                    pan = 0
                }
                .background(.regularMaterial, in: Circle())
                .accessibilityIdentifier("reset")
            }
        }
        .buttonStyle(.plain)
        .padding(10)
    }

    private func tool(_ symbol: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(title)
    }

    private func magnify(_ factor: Float) {
        zoom = min(3.5, max(1, zoom * factor))
        pan = clamp(pan)
    }

    private func move(_ dx: Float, _ dy: Float) {
        angle += dx * .pi * 1.7
        pan = clamp(pan + dy * height / scale)
    }

    private func clamp(_ shift: Float) -> Float {
        let limit = (focus.height - focus.height / zoom) / 2
        return min(limit, max(-limit, shift))
    }
}

private struct AtlasSurface: UIViewRepresentable {
    let renderer: AtlasRenderer
    let model: BodyModel
    let camera: SIMD4<Float>
    let roles: [UInt8]
    let allowVertical: Bool
    let onMove: (Float, Float) -> Void
    let onZoom: (Float) -> Void
    let onPick: ((Int?) -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: renderer.device)
        view.depthStencilPixelFormat = .depth32Float
        view.clearColor = MTLClearColorMake(244 / 255, 245 / 255, 247 / 255, 1)
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        let delegate = context.coordinator
        view.delegate = delegate
        let pan = UIPanGestureRecognizer(target: delegate, action: #selector(Coordinator.pan))
        pan.maximumNumberOfTouches = 1
        pan.delegate = delegate
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(UIPinchGestureRecognizer(target: delegate, action: #selector(Coordinator.pinch)))
        if onPick != nil {
            view.addGestureRecognizer(UITapGestureRecognizer(target: delegate, action: #selector(Coordinator.tap)))
        }
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        context.coordinator.surface = self
        view.setNeedsDisplay()
    }

    final class Coordinator: NSObject, MTKViewDelegate, UIGestureRecognizerDelegate {
        let map = AtlasRenderer.SelectionMap()
        var surface: AtlasSurface
        init(_ surface: AtlasSurface) { self.surface = surface }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            return surface.allowVertical || abs(v.x) > abs(v.y)
        }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            !surface.allowVertical && otherGestureRecognizer.view is UIScrollView
        }

        @objc func pan(_ pan: UIPanGestureRecognizer) {
            guard let view = pan.view, view.bounds.width > 0, view.bounds.height > 0 else { return }
            let delta = pan.translation(in: view)
            surface.onMove(Float(delta.x / view.bounds.width), Float(delta.y / view.bounds.height))
            pan.setTranslation(.zero, in: view)
        }

        @objc func pinch(_ pinch: UIPinchGestureRecognizer) {
            surface.onZoom(Float(pinch.scale))
            pinch.scale = 1
        }

        @objc func tap(_ tap: UITapGestureRecognizer) {
            guard let view = tap.view else { return }
            surface.onPick?(map.read(tap.location(in: view), in: view.bounds))
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { view.setNeedsDisplay() }

        func draw(in view: MTKView) {
            surface.renderer.draw(view: view, body: surface.model, camera: surface.camera, roles: surface.roles, selection: map)
        }
    }
}

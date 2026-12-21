import AVFoundation
import CoreImage
import Vision

nonisolated struct PoseFailure: LocalizedError {
    var reason: String
    init(_ reason: String) { self.reason = reason }
    var errorDescription: String? { reason }
}

nonisolated struct PoseFrame: Sendable {
    let image: CGImage
    let status: PoseStatus
    let progress: Double?
}

/// Used only by one serial capture queue or one background movie task.
/// The skeleton and preview always refer to the exact same upright pixels.
nonisolated final class PoseRecognition {
    private var meter: PoseMeter
    private let context = CIContext(options:[.cacheIntermediates:false])
    private let request = VNDetectHumanBodyPoseRequest()
    private var previous = -Double.infinity
    private var failedDetections = 0

    init(_ exercise: PoseExercise) { meter = PoseMeter(exercise) }

    func analyze(_ sample: CMSampleBuffer, orientation:CGImagePropertyOrientation,
                 mirror:Bool, duration:Double? = nil) throws -> PoseFrame? {
        let time = sample.presentationTimeStamp.seconds
        guard time.isFinite,time-previous >= 1/15.0-0.001,
              let pixels = sample.imageBuffer else { return nil }
        previous = time
        let oriented = CIImage(cvPixelBuffer:pixels).oriented(orientation)
        let display = mirror ? oriented.oriented(.upMirrored) : oriented
        let scale = min(1, 960/max(display.extent.width,display.extent.height))
        let shrink = display.transformed(by:CGAffineTransform(scaleX:scale,y:scale))
        guard let image = context.createCGImage(shrink,from:shrink.extent.integral) else {
            throw PoseFailure("无法显示这个画面，请换一段视频。")
        }
        let handler = VNImageRequestHandler(cgImage:image,orientation:.up)
        do {
            try handler.perform([request])
            failedDetections = 0
        } catch {
            failedDetections += 1
            if failedDetections >= 3 { throw PoseFailure("设备暂时无法分析人体姿态。请关闭其他相机应用后重试。") }
            return nil
        }
        let width = Double(image.width),height = Double(image.height)
        let bodies = request.results ?? []
        var body = PoseObservation(width:width,height:height,people:bodies.count)
        if bodies.count == 1, let points = try? bodies.first?.recognizedPoints(.all) {
            func side(_ names:[VNHumanBodyPoseObservation.JointName]) -> PoseSkeleton {
                var landmarks = PoseSkeleton()
                for (key,name) in zip(PoseJoint.allCases,names) {
                    if let p = points[name],p.confidence>0 {
                        // Vision coordinates are normalized with the origin at bottom left.
                        landmarks[key] = PosePoint(x:p.location.x*width,y:(1-p.location.y)*height,confidence:Double(p.confidence))
                    }
                }
                return landmarks
            }
            body.left = side([.leftShoulder,.leftElbow,.leftWrist,.leftHip,.leftKnee,.leftAnkle])
            body.right = side([.rightShoulder,.rightElbow,.rightWrist,.rightHip,.rightKnee,.rightAnkle])
        }
        let status = meter.read(body,at:time)
        return PoseFrame(image:image,status:status,progress:duration.map { max(0,min(1,time/$0)) })
    }

    static func cameraOrientation(_ degrees: CGFloat) -> CGImagePropertyOrientation {
        guard degrees.isFinite else { return .up }
        return switch (Int((degrees/90).rounded())%4+4)%4 {
        case 1: .right
        case 2: .down
        case 3: .left
        default: .up
        }
    }

    static func movieOrientation(_ t:CGAffineTransform) -> CGImagePropertyOrientation {
        if abs(t.a)>abs(t.b) {
            if t.a < 0 { return t.d < 0 ? .down : .upMirrored }
            return t.d < 0 ? .downMirrored : .up
        }
        if t.b > 0 { return t.c > 0 ? .leftMirrored : .right }
        return t.c > 0 ? .left : .rightMirrored
    }

    /// Iterate in presentation order using source timestamps, independent of
    /// analysis throughput. No audio samples are requested or played.
    @concurrent static func readMovie(_ url: URL, exercise:PoseExercise,
                          display:@Sendable (PoseFrame) async -> Void) async throws -> PoseStatus {
        let asset = AVURLAsset(url:url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite,duration > 0,duration <= 180 else {
            throw PoseFailure("请选择 3 分钟以内的训练视频。")
        }
        guard let track = try await asset.loadTracks(withMediaType:.video).first else {
            throw PoseFailure("未找到视频轨道，请换一段视频。")
        }
        let transform = try await track.load(.preferredTransform)
        let orientation = movieOrientation(transform)
        let reader = try AVAssetReader(asset:asset)
        let output = AVAssetReaderTrackOutput(track:track, outputSettings:[
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw PoseFailure("无法读取该视频格式。") }
        reader.add(output)
        guard reader.startReading() else { throw PoseFailure("视频解码失败，请尝试其他视频。") }
        defer { if reader.status == .reading { reader.cancelReading() } }
        let processor = PoseRecognition(exercise)
        var last: PoseStatus?
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            let frame = try autoreleasepool {
                try processor.analyze(sample,orientation:orientation,mirror:false,duration:duration)
            }
            if let frame {
                last = frame.status
                await display(frame)
            }
        }
        try Task.checkCancellation()
        guard reader.status == .completed,let last else { throw PoseFailure("没有可分析的画面，请选择另一段视频。") }
        return last
    }
}

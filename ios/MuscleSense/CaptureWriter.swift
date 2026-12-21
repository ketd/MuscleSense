import AVFoundation
import ImageIO

nonisolated struct CaptureProduct: Sendable {
    let url: URL?
    let duration: Double
    let message: String?

    static func failed(_ reason: String) -> Self {
        Self(url: nil, duration: 0, message: reason)
    }
}

nonisolated struct CaptureProblem: LocalizedError {
    let reason: String
    var errorDescription: String? { reason }
    init(_ reason: String) { self.reason = reason }
}

/// All mutation occurs on the serial video output queue. Once finish() is called
/// there are no further appends. Its completion receives ownership of the output.
nonisolated final class CaptureWriter: @unchecked Sendable {
    typealias RemainingSpace = @Sendable (URL) throws -> Int
    private let target: URL
    private let remaining: RemainingSpace
    private var writer: AVAssetWriter?
    private var input: AVAssetWriterInput?
    private var first: CMTime?
    private var last: CMTime?
    private var lastCheck: Double = -.infinity
    private var congestedAt: Double?
    private var finishing = false
    private var createdFile = false
    private(set) var elapsed: Double = 0

    init(target:URL, remaining:@escaping RemainingSpace = CaptureWriter.capacity) {
        self.target = target
        self.remaining = remaining
    }

    static func capacity(_ folder:URL) throws -> Int {
        let values = try folder.resourceValues(forKeys:[.volumeAvailableCapacityKey])
        guard let bytes = values.volumeAvailableCapacity else {
            throw CaptureProblem("无法检查设备剩余空间，请稍后再试。")
        }
        return bytes
    }

    /// Keep room to close the container and persist the recording index.
    func preflight() throws {
        guard target.isFileURL, target.pathExtension.lowercased() == "mov",
              !FileManager.default.fileExists(atPath:target.path) else {
            throw CaptureProblem("录像路径不可用，请重新开始。")
        }
        if try remaining(target.deletingLastPathComponent()) < 200*1024*1024 {
            throw CaptureProblem("可用空间不足 200 MB，请先释放空间。")
        }
    }

    /// Use a display matrix so the video encoder always receives native camera
    /// pixels. Keep the first orientation throughout the shot, including chapters.
    static func transform(_ orientation:CGImagePropertyOrientation,
                          width w:CGFloat, height h:CGFloat, mirror:Bool) -> CGAffineTransform {
        let t:CGAffineTransform
        switch orientation {
        case .up: t = .identity
        case .upMirrored: t = CGAffineTransform(a:-1,b:0,c:0,d:1,tx:w,ty:0)
        case .down: t = CGAffineTransform(a:-1,b:0,c:0,d:-1,tx:w,ty:h)
        case .downMirrored: t = CGAffineTransform(a:1,b:0,c:0,d:-1,tx:0,ty:h)
        case .right: t = CGAffineTransform(a:0,b:1,c:-1,d:0,tx:h,ty:0)
        case .rightMirrored: t = CGAffineTransform(a:0,b:-1,c:-1,d:0,tx:h,ty:w)
        case .left: t = CGAffineTransform(a:0,b:-1,c:1,d:0,tx:0,ty:w)
        case .leftMirrored: t = CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)
        @unknown default: t = .identity
        }
        guard mirror else { return t }
        return t.concatenating(CGAffineTransform(a:-1,b:0,c:0,d:1,tx:t.a == 0 ? h : w,ty:0))
    }

    private func begin(_ sample:CMSampleBuffer, orientation:CGImagePropertyOrientation, mirror:Bool) throws {
        guard let pixels = sample.imageBuffer else { throw CaptureProblem("首帧不可用。") }
        let w = CVPixelBufferGetWidth(pixels), h = CVPixelBufferGetHeight(pixels)
        try preflight()
        let asset = try AVAssetWriter(outputURL:target,fileType:.mov)
        writer = asset
        // QuickTime fragments permit recovery of playable portions after interruptions.
        asset.movieFragmentInterval = CMTime(seconds:5,preferredTimescale:600)
        let settings:[String:Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: w, AVVideoHeightKey: h,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 2_600_000,
                AVVideoMaxKeyFrameIntervalKey: 60,
                AVVideoAllowFrameReorderingKey: false
            ] as [String:Any]
        ]
        let video = AVAssetWriterInput(mediaType:.video,outputSettings:settings,sourceFormatHint:sample.formatDescription)
        video.expectsMediaDataInRealTime = true
        video.transform = Self.transform(orientation,width:CGFloat(w),height:CGFloat(h),mirror:mirror)
        guard asset.canAdd(video) else { throw CaptureProblem("此设备暂时无法编码 H.264 视频。") }
        asset.add(video)
        input = video
        guard asset.startWriting() else { throw CaptureProblem("未能开始录像，请检查设备空间。") }
        createdFile = true
        #if os(iOS)
        // Remain writable just long enough to finalize a shot if the user locks the phone.
        try FileManager.default.setAttributes([.protectionKey:FileProtectionType.completeUnlessOpen],
                                              ofItemAtPath:target.path)
        #endif
        asset.startSession(atSourceTime:sample.presentationTimeStamp)
        first = sample.presentationTimeStamp
    }

    /// A bounded back-pressure policy keeps analysis and encoding independent.
    /// A busy encoder can drop a frame but cannot grow a queue of retained buffers.
    @discardableResult func append(_ sample:CMSampleBuffer, orientation:CGImagePropertyOrientation,
                                  mirror:Bool) throws -> Bool {
        let time = sample.presentationTimeStamp
        guard !finishing, time.seconds.isFinite, sample.isValid, sample.dataReadiness == .ready,
              sample.imageBuffer != nil, last.map({ time > $0 }) ?? true else { return false }
        if writer == nil { try begin(sample,orientation:orientation,mirror:mirror) }
        guard let writer, writer.status == .writing, let input, let first else {
            throw CaptureProblem("录像写入中断，请检查存储空间。")
        }
        let relative = CMTimeSubtract(time,first).seconds
        guard relative.isFinite, relative >= 0 else { return false }
        if relative >= lastCheck + 2 {
            if try remaining(target.deletingLastPathComponent()) < 100*1024*1024 {
                throw CaptureProblem("可用空间不足，已提前停止录像。")
            }
            lastCheck = relative
        }
        guard input.isReadyForMoreMediaData else {
            if let blocked = congestedAt {
                if relative - blocked > 2 { throw CaptureProblem("视频编码持续繁忙，已提前停止录像。") }
            } else { congestedAt = relative }
            return false
        }
        congestedAt = nil
        guard input.append(sample) else { throw CaptureProblem("录像写入中断，请检查存储空间。") }
        last = time
        elapsed = relative
        return true
    }

    func finish(message:String?, completion:@escaping @Sendable (CaptureProduct) -> Void) {
        guard !finishing else { return }
        finishing = true
        let url = target
        guard let writer, createdFile, last != nil else {
            if writer?.status == .writing { writer?.cancelWriting() }
            if createdFile { try? FileManager.default.removeItem(at:url) }
            completion(.failed(message ?? "没有录到画面，本次未保存。"))
            return
        }
        let inspect:@Sendable () -> Void = { [self] in
            let finalized = self.writer?.status == .completed
            let approximate = elapsed
            Task {
                let recovered = !finalized ? "录像异常结束，仅保留可回放片段。" : nil
                let duration = try? await AVURLAsset(url:url).load(.duration).seconds
                let seconds = duration ?? (finalized ? approximate : 0)
                guard seconds.isFinite, seconds > 0 else {
                    // Preserve non-empty fragments for the recording journal's
                    // recovery pass after an interruption or locked-file error.
                    completion(.failed(message ?? "未能验证录像，请在录像库中检查。"))
                    return
                }
                #if os(iOS)
                try? FileManager.default.setAttributes([.protectionKey:FileProtectionType.complete],
                                                        ofItemAtPath:url.path)
                #endif
                completion(CaptureProduct(url:url,duration:seconds,message:recovered ?? message))
            }
        }
        if writer.status == .writing {
            input?.markAsFinished()
            writer.finishWriting(completionHandler:inspect)
        } else { inspect() }
    }
}

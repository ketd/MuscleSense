#if DEBUG || os(macOS)
import AVFoundation
import ImageIO
import Accelerate

/// A local, silent sample source. Production iOS builds never include this.
nonisolated enum CaptureFixture {
    static func source() -> URL? {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-isolatedCoach"), args.contains("-fixtureCamera") else { return nil }
        return FileManager.default.temporaryDirectory.appending(path:"record-fixture.mp4")
    }

    /// Decode in presentation order. Shift timestamps across loops without modifying
    /// shared buffers or reading any microphone, photo library or camera.
    @concurrent static func replay(_ url: URL, loops:Int? = nil, pace: Bool = true,
                                   receive: @Sendable (CMSampleBuffer, CGImagePropertyOrientation) throws -> Void) async throws {
        let asset = AVURLAsset(url:url)
        let duration = try await asset.load(.duration)
        guard duration.seconds.isFinite, duration.seconds > 0,
              let track = try await asset.loadTracks(withMediaType:.video).first else {
            throw CaptureProblem("没有可播放的测试画面。")
        }
        let orientation = PoseRecognition.movieOrientation(try await track.load(.preferredTransform))
        var origin:ContinuousClock.Instant?
        var last = -Double.infinity
        var offset:CMTime = .zero
        var count = 0
        while loops.map({ count < $0 }) ?? true {
            try Task.checkCancellation()
            let reader = try AVAssetReader(asset:asset)
            let output = AVAssetReaderTrackOutput(track:track,outputSettings:[
                kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA
            ])
            output.alwaysCopiesSampleData = false
            guard reader.canAdd(output) else { throw CaptureProblem("模拟镜头无法读取片段。") }
            reader.add(output)
            guard reader.startReading() else { throw CaptureProblem("模拟镜头启动失败。") }
            defer { if reader.status == .reading { reader.cancelReading() } }
            var sawImage = false
            while let sample = output.copyNextSampleBuffer() {
                try Task.checkCancellation()
                let time = CMTimeAdd(sample.presentationTimeStamp,offset)
                guard time.seconds.isFinite else { continue }
                guard time.seconds-last >= 1.0/15.0-0.001 else { continue }
                last = time.seconds
                if pace,let startClock=origin {
                    let deadline = startClock.advanced(by:.seconds(time.seconds))
                    // Simulator video codecs may cold-start slowly. Rebase the test
                    // clock instead of starving the writer by skipping late frames.
                    if deadline.duration(to:.now) > .milliseconds(140) {
                        origin = .now.advanced(by:.seconds(-time.seconds))
                    } else {
                        try await Task.sleep(until:deadline,clock:.continuous)
                    }
                }
                try autoreleasepool { try receive(cameraFrame(sample,at:time),orientation) }
                if origin == nil { origin = .now.advanced(by:.seconds(-time.seconds)) }
                sawImage = true
            }
            guard reader.status == .completed,sawImage else { throw CaptureProblem("模拟镜头无法读完片段。") }
            offset = CMTimeAdd(offset,duration)
            count += 1
        }
    }

    /// The simulator's decoder can have a much smaller buffer pool than the
    /// encoder's reorder window. Make camera-owned pixel storage so the writer
    /// and Vision cannot pin decoder buffers. Preserve original source time.
    private static func cameraFrame(_ sample:CMSampleBuffer,at time:CMTime) throws -> CMSampleBuffer {
        let failure = CaptureProblem("模拟镜头无法转换画面。")
        guard let src = sample.imageBuffer else { throw failure }
        let width = CVPixelBufferGetWidth(src), height = CVPixelBufferGetHeight(src)
        let scale = min(1,640.0/Double(max(width,height)))
        let w = max(2,Int(Double(width)*scale)/2*2)
        let h = max(2,Int(Double(height)*scale)/2*2)
        var pixels:CVPixelBuffer?
        let attrs = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        let result = CVPixelBufferCreate(nil,w,h,kCVPixelFormatType_32BGRA,attrs,&pixels)
        guard result==kCVReturnSuccess,let pixels else { throw failure }
        do {
            CVPixelBufferLockBaseAddress(src,.readOnly)
            CVPixelBufferLockBaseAddress(pixels,[])
            defer {
                CVPixelBufferUnlockBaseAddress(src,.readOnly)
                CVPixelBufferUnlockBaseAddress(pixels,[])
            }
            var source = vImage_Buffer(data:CVPixelBufferGetBaseAddress(src),height:vImagePixelCount(height),
                                     width:vImagePixelCount(width),rowBytes:CVPixelBufferGetBytesPerRow(src))
            var dest = vImage_Buffer(data:CVPixelBufferGetBaseAddress(pixels),height:vImagePixelCount(h),
                                     width:vImagePixelCount(w),rowBytes:CVPixelBufferGetBytesPerRow(pixels))
            guard source.data != nil,dest.data != nil,
                vImageScale_ARGB8888(&source,&dest,nil,vImage_Flags(kvImageNoFlags)) == kvImageNoError else { throw failure }
        }
        var format:CMVideoFormatDescription?
        let made = CMVideoFormatDescriptionCreateForImageBuffer(allocator:nil,imageBuffer:pixels,formatDescriptionOut:&format)
        guard made==noErr,let format else { throw failure }
        var timing = CMSampleTimingInfo(duration:sample.duration,presentationTimeStamp:time,decodeTimeStamp:.invalid)
        var copy:CMSampleBuffer?
        let code = CMSampleBufferCreateReadyWithImageBuffer(allocator:nil,imageBuffer:pixels,
                        formatDescription:format,sampleTiming:&timing,sampleBufferOut:&copy)
        guard code == noErr,let copy else { throw failure }
        return copy
    }
}
#endif

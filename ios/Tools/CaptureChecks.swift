// From ios/ on macOS:
// xcrun swiftc -swift-version 6 MuscleSense/{CaptureWriter,CaptureFixture,PoseMeter,PoseRecognition}.swift Tools/CaptureChecks.swift -o /tmp/capture-check && /tmp/capture-check
// An optional first argument plays a local synthetic motion test video through
// two fixture loops, encoded as one recording. No user media or camera required.
import AVFoundation
import ImageIO

@main
struct CaptureChecks {
    private static func sample(_ frame:Int) throws -> CMSampleBuffer {
        let attrs = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        var pixels:CVPixelBuffer?
        let success = CVPixelBufferCreate(nil,160,120,kCVPixelFormatType_32BGRA,attrs,&pixels)
        guard success==kCVReturnSuccess,let pixels else { throw CaptureProblem("pixel allocation") }
        CVPixelBufferLockBaseAddress(pixels,[])
        memset(CVPixelBufferGetBaseAddress(pixels),Int32(frame%255),CVPixelBufferGetDataSize(pixels))
        CVPixelBufferUnlockBaseAddress(pixels,[])
        var format:CMVideoFormatDescription?
        let made = CMVideoFormatDescriptionCreateForImageBuffer(allocator:nil,imageBuffer:pixels,formatDescriptionOut:&format)
        guard made==noErr,let format else { throw CaptureProblem("format") }
        var timing = CMSampleTimingInfo(duration:CMTime(value:1,timescale:30),
            presentationTimeStamp:CMTime(value:Int64(30_000+frame),timescale:30),decodeTimeStamp:.invalid)
        var buffer:CMSampleBuffer?
        let code = CMSampleBufferCreateReadyWithImageBuffer(allocator:nil,imageBuffer:pixels,
            formatDescription:format,sampleTiming:&timing,sampleBufferOut:&buffer)
        guard code==noErr,let buffer else { throw CaptureProblem("sample") }
        return buffer
    }

    private static func finalize(_ writer:CaptureWriter,reason:String?=nil) async -> CaptureProduct {
        await withCheckedContinuation { continuation in
            writer.finish(message:reason) { continuation.resume(returning:$0) }
            writer.finish(message:"duplicate") { _ in preconditionFailure("duplicate callback") }
        }
    }

    private static func checkTrack(_ product:CaptureProduct,seconds:Double,transform:CGAffineTransform?=nil) async throws {
        guard let url = product.url else { throw CaptureProblem(product.message ?? "missing recording") }
        let asset = AVURLAsset(url:url)
        let playable = try await asset.load(.isPlayable)
        let tracks = try await asset.load(.tracks)
        let actual = try await asset.load(.duration).seconds
        print("MOV",url.lastPathComponent,playable,actual,"seconds,",tracks.count,"tracks")
        precondition(playable && tracks.count == 1 && tracks[0].mediaType == .video)
        precondition(abs(actual-seconds)<0.1 && abs(product.duration-actual)<0.05)
        if let transform {
            let orientation = try await tracks[0].load(.preferredTransform)
            precondition(orientation == transform)
        }
        let frames = AVAssetImageGenerator(asset:asset)
        frames.appliesPreferredTrackTransform = true
        for fraction in [0.1,0.8] {
            let decoded = try await frames.image(at:CMTime(seconds:actual*fraction,preferredTimescale:600))
            precondition(decoded.image.width > 0 && decoded.image.height > 0)
        }
    }

    static func main() async throws {
        let fm=FileManager.default
        let base=fm.temporaryDirectory.appending(path:UUID().uuidString)
        try fm.createDirectory(at:base,withIntermediateDirectories:true)
        defer { try? fm.removeItem(at:base) }
        let dest=base.appending(path:"rotation.mov")
        let space=1024*1024*300
        let tooLow=CaptureWriter(target:dest) { _ in space/2 }
        do { try tooLow.preflight();preconditionFailure("must reject low space") }
        catch is CaptureProblem {}
        let noFile=await finalize(tooLow)
        precondition(noFile.url == nil && !fm.fileExists(atPath:dest.path))

        let saved=CaptureWriter(target:dest)
        for frame in 0..<196 {
            let buffer=try sample(frame)
            let accepted=try saved.append(buffer,orientation:frame==0 ? .right : .left,mirror:true)
            if frame==0 { precondition(fm.fileExists(atPath:dest.path)) }
            if accepted {
                let rejected=try saved.append(buffer,orientation:.down,mirror:false)
                precondition(!rejected)
            }
            try await Task.sleep(for:.milliseconds(5))
        }
        let first=await finalize(saved)
        let mirror=CaptureWriter.transform(.right,width:160,height:120,mirror:true)
        precondition(mirror == .init(a:0,b:1,c:1,d:0,tx:0,ty:0))
        try await checkTrack(first,seconds:196.0/30.0,transform:mirror)
        // Compress a sparse 190-second capture clock. The short-video import
        // limit must never end or split an active camera recording.
        let longTake=CaptureWriter(target:base.appending(path:"continuous.mov"))
        for second in 0...190 {
            try longTake.append(sample(second*30),orientation:.up,mirror:false)
            try await Task.sleep(for:.milliseconds(6))
        }
        try await checkTrack(await finalize(longTake),seconds:190+1.0/30.0)

        let refusal=CaptureWriter(target:dest)
        do { try refusal.preflight();preconditionFailure("would overwrite recording") }
        catch is CaptureProblem {}
        _=await finalize(refusal)
        precondition(fm.fileExists(atPath:dest.path))

        let lowSpaceMarker=base.appending(path:"low-space")
        let interrupted=CaptureWriter(target:base.appending(path:"interrupted.mov")) { folder in
            FileManager.default.fileExists(atPath:folder.appending(path:"low-space").path) ? 0 : space
        }
        var reason:String?
        for frame in 0..<90 {
            if frame==5 { try Data().write(to:lowSpaceMarker) }
            do { try interrupted.append(sample(frame),orientation:.up,mirror:false) }
            catch { reason=error.localizedDescription; break }
            try await Task.sleep(for:.milliseconds(5))
        }
        precondition(reason?.contains("空间不足")==true)
        let partial=await finalize(interrupted,reason:reason)
        try await checkTrack(partial,seconds:2)
        precondition(partial.message==reason)
        for orientation in [CGImagePropertyOrientation.up,.down,.upMirrored,.downMirrored,.right,.left,.rightMirrored,.leftMirrored] {
            for mirror in [true,false] {
                let t=CaptureWriter.transform(orientation,width:160,height:120,mirror:mirror)
                let bounds=CGRect(x:0,y:0,width:160,height:120).applying(t)
                precondition(bounds.origin == .zero && bounds.width*bounds.height == 160*120)
            }
        }
        if CommandLine.arguments.count>1 {
            let url=URL(filePath:CommandLine.arguments[1])
            let seconds=try await AVURLAsset(url:url).load(.duration).seconds
            let movie=CaptureWriter(target:base.appending(path:"loop.mov"))
            try await CaptureFixture.replay(url,loops:2) { sample,orientation in
                try movie.append(sample,orientation:orientation,mirror:false)
            }
            try await checkTrack(await finalize(movie),seconds:seconds*2)
        }
        print("Capture OK · timestamp origin, rotation, mirroring, silent track, low space, interruptions, single finalize")
    }
}

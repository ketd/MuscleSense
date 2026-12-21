import AVFoundation
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import CoreImage

/// Only the capture queue owns the session and writer. The analysis queue
/// accepts at most one immutable sample at a time, so Vision never stalls MOV
/// writes or accumulates a backlog of frames.
private nonisolated final class PoseCamera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private struct Frame: @unchecked Sendable {
        let sample: CMSampleBuffer
        let orientation: CGImagePropertyOrientation
        let key: UUID
        let elapsed: Double
    }
    private let queue = DispatchQueue(label:"com.musclesense.pose.capture",qos:.userInitiated)
    private let inference = DispatchQueue(label:"com.musclesense.pose.analysis",qos:.userInitiated)
    private let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let front:Bool
    private let widest:Bool
    private let configured:@MainActor @Sendable (String) -> Void
    private var analysis:PoseRecognition
    private var retryAfter = -Double.infinity
    private var exerciseKey:UUID
    private let mayRecord:Bool
    private var writer:CaptureWriter?
    private var started=false
    private let display:@MainActor @Sendable (PoseFrame,Double,UUID) -> Void
    private let tick:@MainActor @Sendable (Double) -> Void
    private let closing:@MainActor @Sendable () -> Void
    private let finished:@MainActor @Sendable (CaptureProduct) -> Void
    private var observing:[NSObjectProtocol] = []
    private var rotation:AVCaptureDevice.RotationCoordinator?
    private var fixedOrientation:CGImagePropertyOrientation?
    private var active = false
    private var lastFrame = ContinuousClock.now
    private var lastTick = -Double.infinity
    private var firstTime:Double?
    private let presentation = DispatchSemaphore(value:1)
    private let clockPending = DispatchSemaphore(value:1)
    #if DEBUG
    private var testTask:Task<Void,Never>?
    #endif

    init(front:Bool,widest:Bool,exercise:PoseExercise,key:UUID,mayRecord:Bool,
         configured:@escaping @MainActor @Sendable (String)->Void,
         display:@escaping @MainActor @Sendable (PoseFrame,Double,UUID)->Void,
         tick:@escaping @MainActor @Sendable (Double)->Void,
         closing:@escaping @MainActor @Sendable ()->Void,
         finished:@escaping @MainActor @Sendable (CaptureProduct)->Void) {
        self.front = front
        self.widest = widest
        self.configured = configured
        self.analysis = PoseRecognition(exercise)
        self.exerciseKey = key
        self.mayRecord = mayRecord
        self.display = display
        self.tick = tick
        self.closing = closing
        self.finished = finished
    }

    func open() {
        queue.async { [self] in
            active = true
            do {
                #if DEBUG
                if let fixture = CaptureFixture.source() {
                    testTask = Task { [weak self] in
                        do {
                            try await CaptureFixture.replay(fixture) { [weak self] sample,orientation in
                                guard let self else { throw CancellationError() }
                                self.queue.sync { self.process(sample,orientation:orientation) }
                            }
                        } catch is CancellationError {}
                        catch { self?.stop("模拟镜头不可用，请检查测试文件。") }
                    }
                    watchdog()
                    return
                }
                #endif
                let lens = try configure()
                DispatchQueue.main.async { [configured] in configured(lens) }
                let center = NotificationCenter.default
                for event in [AVCaptureSession.wasInterruptedNotification,AVCaptureSession.runtimeErrorNotification] {
                    let token = center.addObserver(forName:event,object:session,queue:nil) { [weak self] _ in
                        self?.stop("相机已被系统中断，请准备好后重新开始。")
                    }
                    observing.append(token)
                }
                session.startRunning()
                lastFrame = .now
                watchdog()
            } catch {
                end(error.localizedDescription)
            }
        }
    }

    private func watchdog() {
        queue.asyncAfter(deadline:.now()+2) { [weak self] in
            guard let self,self.active else { return }
            if self.lastFrame.duration(to:.now) > .seconds(5) {
                self.end("相机没有继续提供画面，已停止采集。")
            } else { self.watchdog() }
        }
    }

    private func configure() throws -> String {
        session.beginConfiguration()
        session.automaticallyConfiguresApplicationAudioSession = false
        defer { session.commitConfiguration() }
        if front {
            let lenses = SelfieLenses.discover()
            if let wide = lenses.wider, widest || lenses.standard == nil {
                do {
                    try attach(wide.device,format:wide.format)
                    if wide.device.isCenterStageActive { return "前置 · 人物居中" }
                    return wide.device.deviceType == .builtInUltraWideCamera ? "前置超广角" : "前置广角"
                } catch {
                    // Keep the user's ordinary front camera available if the
                    // wider format cannot deliver simultaneous video output.
                    guard lenses.standard != nil else { throw error }
                }
            }
            guard let device = lenses.standard else { throw PoseFailure("没有可用的前置镜头，请切换后置镜头。") }
            try attach(device,format:nil)
            if device.isCenterStageActive { return "前置 · 人物居中" }
            return widest && lenses.wider != nil ? "已回退标准前置" : "前置标准"
        }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:.back)
        else { throw PoseFailure("没有可用的后置镜头，请切换前置镜头。") }
        try attach(device,format:nil)
        return "后置"
    }

    private func attach(_ device:AVCaptureDevice,format:AVCaptureDevice.Format?) throws {
        let input = try AVCaptureDeviceInput(device:device)
        guard session.canAddInput(input) else { throw PoseFailure("相机暂不可用，请关闭其他相机应用后重试。") }
        session.addInput(input)
        var connected = false
        defer {
            if !connected {
                if session.outputs.contains(output) { session.removeOutput(output) }
                session.removeInput(input)
            }
        }
        if format == nil {
            if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
            else if session.canSetSessionPreset(.medium) { session.sessionPreset = .medium }
        }
        if front { try SelfieLenses.configure(device,format:format) }
        output.alwaysDiscardsLateVideoFrames = true
        guard session.canAddOutput(output) else { throw PoseFailure("相机不支持视频分析，请选择本地视频。") }
        session.addOutput(output)
        guard let connection = output.connection(with:.video),
              output.availableVideoPixelFormatTypes.contains(kCVPixelFormatType_32BGRA) else {
            throw PoseFailure("无法读取视频画面。")
        }
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA]
        if front && connection.isVideoStabilizationSupported {
            connection.preferredVideoStabilizationMode = .off
        }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = false
        }
        if connection.isVideoRotationAngleSupported(0) { connection.videoRotationAngle = 0 }
        rotation = AVCaptureDevice.RotationCoordinator(device:device,previewLayer:nil)
        output.setSampleBufferDelegate(self,queue:queue)
        connected = true
    }

    func captureOutput(_ output:AVCaptureOutput, didOutput sampleBuffer:CMSampleBuffer,
                       from connection:AVCaptureConnection) {
        let orientation = PoseRecognition.cameraOrientation(rotation?.videoRotationAngleForHorizonLevelCapture ?? 0)
        process(sampleBuffer,orientation:orientation)
    }

    private func process(_ sample:CMSampleBuffer,orientation:CGImagePropertyOrientation) {
        guard active,sample.presentationTimeStamp.seconds.isFinite else { return }
        lastFrame = .now
        let seconds = sample.presentationTimeStamp.seconds
        if firstTime == nil { firstTime = seconds }
        if writer != nil && fixedOrientation == nil { fixedOrientation = orientation }
        let upright = fixedOrientation ?? orientation
        do {
            if let writer, try !writer.append(sample,orientation:upright,mirror:front) { return }
        } catch {
            end((error as? CaptureProblem)?.reason ?? "视频写入失败，请检查录像目录和剩余空间。")
            return
        }
        lastFrame = .now
        let elapsed = writer?.elapsed ?? max(0,seconds - (firstTime ?? seconds))
        if started, elapsed - lastTick >= 0.2, clockPending.wait(timeout:.now()) == .success {
            lastTick = elapsed
            DispatchQueue.main.async { [tick,clockPending] in
                tick(elapsed)
                clockPending.signal()
            }
        }
        guard presentation.wait(timeout:.now()) == .success else { return }
        let packet = Frame(sample:sample,orientation:upright,key:exerciseKey,elapsed:elapsed)
        inference.async { [self] in
            let frame = autoreleasepool { () -> PoseFrame? in
                if packet.elapsed < retryAfter { return rawPreview(packet) }
                do { return try analysis.analyze(packet.sample,orientation:packet.orientation,mirror:front) }
                catch {
                    // A framework analysis error must not discard a user's recording.
                    guard mayRecord else { stop(error.localizedDescription);return nil }
                    retryAfter = packet.elapsed+5
                    return rawPreview(packet)
                }
            }
            guard let frame else { presentation.signal();return }
            // Only the CGImage and timestamp travel to the main actor. Release
            // the capture buffer on the inference queue even if the UI is busy.
            let seconds = packet.elapsed, key = packet.key
            DispatchQueue.main.async { [display,presentation] in
                display(frame,seconds,key)
                presentation.signal()
            }
        }
    }

    private var previewContext:CIContext?
    private var lastPreview = -Double.infinity
    private func rawPreview(_ frame:Frame) -> PoseFrame? {
        guard frame.elapsed-lastPreview >= 1/15.0-0.001 else { return nil }
        lastPreview = frame.elapsed
        guard let pixels = frame.sample.imageBuffer else { return nil }
        let raw = CIImage(cvPixelBuffer:pixels).oriented(frame.orientation)
        let picture = front ? raw.oriented(.upMirrored) : raw
        if previewContext == nil { previewContext = CIContext(options:[.cacheIntermediates:false]) }
        guard let image = previewContext?.createCGImage(picture,from:picture.extent.integral) else { return nil }
        var status = PoseStatus()
        status.message = "设备暂时无法分析姿态，录像仍在继续。"
        return PoseFrame(image:image,status:status,progress:nil)
    }

    /// Keep the camera open. No pre-roll sample reaches the file or the
    /// fresh counter. A new key also rejects the last in-flight preview.
    func start(_ exercise:PoseExercise,key:UUID,url:URL?) {
        queue.async { [self] in
            guard active,!started else { return }
            started=true
            firstTime=nil
            exerciseKey=key
            writer=url.map { CaptureWriter(target:$0) }
            inference.async { [self] in
                analysis=PoseRecognition(exercise)
                retryAfter = -.infinity
                lastPreview = -.infinity
            }
        }
    }

    func update(_ exercise:PoseExercise,key:UUID) {
        queue.async { [self] in
            guard active else { return }
            exerciseKey = key
            inference.async { [self] in analysis = PoseRecognition(exercise);retryAfter = -.infinity }
        }
    }

    func stop(_ reason:String? = nil) { queue.async { [self] in end(reason) } }

    private func end(_ reason:String?) {
        guard active else { return }
        active = false
        #if DEBUG
        testTask?.cancel()
        testTask = nil
        #endif
        for token in observing { NotificationCenter.default.removeObserver(token) }
        observing.removeAll()
        output.setSampleBufferDelegate(nil,queue:nil)
        rotation = nil
        if let writer {
            DispatchQueue.main.async { [closing] in closing() }
            writer.finish(message:reason) { [finished] product in
                DispatchQueue.main.async { finished(product) }
            }
        } else if let reason {
            DispatchQueue.main.async { [finished] in finished(.failed(reason)) }
        }
        if session.isRunning { session.stopRunning() }
    }
}

/// PhotosPicker supplies only the selected asset. The provider's URL expires
/// when the import block returns, so keep a protected, short-lived local copy.
private nonisolated final class PoseMovie: Transferable, Sendable {
    let url:URL
    private static let prefix = "ms-pose-import-"
    init(_ url:URL) { self.url = url }
    deinit { try? FileManager.default.removeItem(at:url) }

    static func purgeAbandonedCopies() {
        let fm = FileManager.default
        let pending = (try? fm.contentsOfDirectory(at:fm.temporaryDirectory,includingPropertiesForKeys:nil)) ?? []
        for path in pending where path.lastPathComponent.hasPrefix(prefix) {
            let key = path.deletingPathExtension().lastPathComponent.dropFirst(prefix.count)
            if UUID(uuidString:String(key)) != nil { try? fm.removeItem(at:path) }
        }
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType:.movie) { item in
            let fm = FileManager.default
            let size = try item.file.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
            guard size > 0,size <= 250*1024*1024 else {
                throw PoseFailure("视频为空或超过 250 MB，请先剪短。")
            }
            let suffix = item.file.pathExtension.lowercased()
            let target = fm.temporaryDirectory.appending(path:prefix+UUID().uuidString)
                .appendingPathExtension(["mov","mp4","m4v"].contains(suffix) ? suffix : "mov")
            let movie = PoseMovie(target)
            try fm.copyItem(at:item.file,to:target)
            try fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:target.path)
            return movie
        }
    }
}

/// Retain a single completion independently of SwiftUI's screen lifetime.
/// A background assertion covers finalizing the container only, never filming.
@MainActor private final class RecordingJob {
    private var callback:(@MainActor (URL?,Double,String?) -> Void)?
    private var background:UIBackgroundTaskIdentifier = .invalid

    func attach(_ callback:@escaping @MainActor (URL?,Double,String?) -> Void) {
        self.callback = callback
    }

    func protectSave() {
        guard callback != nil,background == .invalid else { return }
        background = UIApplication.shared.beginBackgroundTask(withName:"保存训练录像") { [weak self] in
            self?.endAssertion()
        }
    }

    private func endAssertion() {
        guard background != .invalid else { return }
        UIApplication.shared.endBackgroundTask(background)
        background = .invalid
    }

    func deliver(_ result:CaptureProduct) {
        guard let callback else { return }
        self.callback = nil
        callback(result.url,result.duration,result.message)
        endAssertion()
    }
}

@Observable @MainActor final class PoseController {
    enum Mode: Equatable {
        case setup, permission, camera, loading, movie, completed, denied, failed
    }
    private(set) var exercise:PoseExercise
    private(set) var mode = Mode.setup
    private(set) var frame: PoseFrame?
    private(set) var final: PoseStatus?
    private(set) var error = ""
    private(set) var front = true
    private(set) var useWidest = true
    private(set) var frontOptions = SelfieLenses.Options.checking
    private(set) var activeLens = ""
    private(set) var preparation:CaptureCountdown?
    private var pending:RecordingJob?
    var preparing:Bool { preparation != nil }
    var preparingVideo:Bool { pending != nil }
    private(set) var recording = false
    private(set) var saving = false
    private(set) var elapsed:Double = 0
    private(set) var frameElapsed:Double = 0
    @ObservationIgnored private var camera:PoseCamera?
    @ObservationIgnored private var worker:Task<Void,Never>?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var exerciseKey = UUID()
    @ObservationIgnored private var job:RecordingJob?

    var busy:Bool { saving || [.camera,.movie,.permission,.loading].contains(mode) }
    var status:PoseStatus? { final ?? frame?.status }
    init(initial:String?) {
        exercise = initial.flatMap(PoseExercise.init(rawValue:)) ?? .squat
    }

    deinit {
        worker?.cancel()
        camera?.stop()
    }

    func select(_ new:PoseExercise) {
        guard new != exercise,!saving else { return }
        if mode == .camera { switchExercise(new);return }
        guard !busy else { return }
        reset()
        exercise = new
    }

    func switchExercise(_ new:PoseExercise) {
        guard !saving,exercise != new else { return }
        guard mode == .camera else { select(new);return }
        guard let camera else { return }
        exercise = new
        exerciseKey = UUID()
        frame = nil
        frameElapsed = elapsed
        camera.update(new,key:exerciseKey)
    }

    func setWidest(_ widest: Bool) {
        guard front,frontOptions == .selectable,job == nil,!saving,
              !busy || mode == .camera,widest != useWidest else { return }
        useWidest = widest
        if mode == .camera { startCamera(record:preparingVideo) }
    }

    func toggleLens() {
        guard job == nil,!saving else { return }
        let running = mode == .camera
        front.toggle()
        if running { startCamera(record:preparingVideo) }
        else { reset() }
    }

    func startCamera(record:Bool=false) {
        guard job == nil,!saving else { return }
        reset()
        pending = record ? RecordingJob() : nil
        authorize(pending)
    }

    func checkPreview() {
        guard var state=preparation else { return }
        state.checkFreshness(now:ProcessInfo.processInfo.systemUptime)
        if state.phase != preparation?.phase { preparation=state }
    }

    func startRecording(to url:URL,onFinish:@escaping @MainActor (URL?,Double,String?) -> Void) {
        guard let pending,preparing,camera != nil,!saving else {
            onFinish(nil,0,"相机已关闭，请重新开始。")
            return
        }
        pending.attach(onFinish)
        job=pending
        self.pending=nil
        activate(url:url)
    }

    func startAnalysis() {
        guard preparing,pending==nil else { return }
        activate(url:nil)
    }

    private func activate(url:URL?) {
        guard let camera else { return }
        exerciseKey=UUID()
        preparation=nil
        frame=nil
        frameElapsed=0
        elapsed=0
        recording = url != nil
        camera.start(exercise,key:exerciseKey,url:url)
    }

    private func authorize(_ request:RecordingJob?) {
        let ticket = generation
        #if DEBUG
        if CaptureFixture.source() != nil {
            open(request,ticket:ticket)
            return
        }
        #endif
        mode = .permission
        worker = Task { [weak self] in
            let authorized = await AVCaptureDevice.requestAccess(for:.video)
            guard let self else { request?.deliver(.failed("已取消录像。"));return }
            guard self.generation == ticket,!Task.isCancelled else { return }
            guard authorized else {
                self.unavailable("没有相机权限，本次未录制。",denied:true)
                return
            }
            self.open(request,ticket:ticket)
        }
    }

    private func unavailable(_ text:String,denied:Bool = false) {
        let request = job
        job = nil
        pending=nil
        preparation=nil
        worker = nil
        mode = denied ? .denied : .failed
        error = text
        request?.deliver(.failed(text))
    }

    private func open(_ request:RecordingJob?,ticket:UUID) {
        worker = nil
        let capture = PoseCamera(front:front,widest:useWidest,exercise:exercise,key:exerciseKey,mayRecord:request != nil) {
            [weak self] lens in
            guard let self,self.generation == ticket else { return }
            self.activeLens = lens
        } display: {
            [weak self] frame,time,key in
            guard let self,self.generation == ticket,self.exerciseKey == key,!self.saving else { return }
            self.frame = frame
            if self.preparing {
                let hint = frame.status.totalFrames == 0 ? "暂时无法识别，可点立即开始录像" : frame.status.setupHint
                self.preparation?.observe(hint:hint,frame:time,now:ProcessInfo.processInfo.systemUptime)
                return
            }
            self.frameElapsed = time
            self.elapsed = max(self.elapsed,time)
        } tick: { [weak self] time in
            guard let self,self.generation == ticket,!self.saving else { return }
            self.elapsed = max(self.elapsed,time)
        } closing: { [weak self] in
            request?.protectSave()
            guard let self,self.generation == ticket else { return }
            self.saving = true
            self.recording = false
        } finished: { [weak self] result in
            if let self,self.generation == ticket {
                self.captureEnded(result)
            }
            request?.deliver(result)
        }
        self.camera = capture
        preparation=CaptureCountdown()
        mode = .camera
        capture.open()
    }

    private func captureEnded(_ result:CaptureProduct) {
        generation = UUID()
        final = preparing ? nil : frame?.status
        pending=nil
        preparation=nil
        frame = nil
        recording = false
        saving = false
        camera = nil
        job = nil
        elapsed = result.duration
        error = result.message ?? ""
        mode = result.url == nil ? .failed : .completed
    }
    func analyze(_ item:PhotosPickerItem) {
        guard job == nil,!saving else { return }
        reset()
        mode = .loading
        let ticket = generation
        let selected = exercise
        worker = Task { [weak self] in
            do {
                guard let file = try await item.loadTransferable(type:PoseMovie.self) else {
                    throw PoseFailure("无法读取这个视频，请先将视频下载到本机。")
                }
                defer { try? FileManager.default.removeItem(at:file.url) }
                guard self?.generation == ticket,!Task.isCancelled else { return }
                self?.mode = .movie
                let result = try await PoseRecognition.readMovie(file.url,exercise:selected) { [weak self] frame in
                    await self?.accept(frame,ticket:ticket)
                }
                guard self?.generation == ticket,!Task.isCancelled else { return }
                self?.finish(result)
            } catch {
                guard !Task.isCancelled,self?.generation == ticket else { return }
                self?.fail((error as? PoseFailure)?.reason ?? "无法读取该视频，请确认文件已下载且格式可用。")
            }
        }
    }

    private func accept(_ frame:PoseFrame,ticket:UUID) {
        if ticket == generation { self.frame = frame }
    }

    func stop() {
        if preparing { reset();return }
        if job != nil { stopRecording(); return }
        if mode == .camera,let status = frame?.status { finish(status) }
        else { reset() }
    }

    private func stopRecording(_ reason:String? = nil) {
        guard let request = job,!saving else { return }
        guard let camera else {
            generation = UUID()
            worker?.cancel()
            worker = nil
            job = nil
            mode = .setup
            request.deliver(.failed(reason ?? "已取消录像。"))
            return
        }
        request.protectSave()
        saving = true
        recording = false
        camera.stop(reason)
    }

    func reset() {
        if job != nil { stopRecording();return }
        generation = UUID()
        worker?.cancel()
        worker = nil
        camera?.stop()
        camera = nil
        activeLens = ""
        preparation=nil
        pending=nil
        frame = nil
        final = nil
        elapsed = 0
        frameElapsed = 0
        error = ""
        mode = .setup
    }
    private func fail(_ text:String) {
        reset()
        mode = .failed
        error = text
    }
    private func finish(_ status:PoseStatus) {
        reset()
        final = status
        mode = .completed
    }

    func onPhase(_ phase:ScenePhase) {
        if phase == .background && busy || phase == .inactive && mode == .camera {
            if job != nil { stopRecording("已离开前台，录像提前结束。") }
            else { reset() }
        }
    }
    func prepare() async {
        PoseMovie.purgeAbandonedCopies()
        #if DEBUG
        if CaptureFixture.source() != nil { return }
        #endif
        frontOptions = await SelfieLenses.options()
    }
}

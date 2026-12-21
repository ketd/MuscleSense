package com.musclesense.app

import android.graphics.Bitmap
import android.graphics.Matrix
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import androidx.camera.core.CameraSelector
import androidx.camera.core.CameraState
import androidx.camera.core.ImageAnalysis
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.compose.foundation.background
import java.util.concurrent.Executors
import androidx.camera.video.Quality
import androidx.camera.video.QualitySelector
import androidx.camera.view.CameraController
import androidx.camera.view.LifecycleCameraController
import androidx.camera.view.PreviewView
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.Observer
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.pose.Pose
import com.google.mlkit.vision.pose.PoseDetection
import com.google.mlkit.vision.pose.defaults.PoseDetectorOptions
import kotlinx.coroutines.*
import java.util.concurrent.TimeUnit
import kotlin.math.min

private data class PoseFrame(
    val width: Int, val height: Int, val points: Map<Int,PosePoint>,
    val timestamp: Long, val bitmap: Bitmap? = null,
)

private fun Pose?.toFrame(w: Int,h: Int,at: Long,image:Bitmap? = null, map:(FloatArray)->Unit = {}): PoseFrame {
    val filtered = mutableMapOf<Int,PosePoint>()
    for (mark in this?.allPoseLandmarks.orEmpty()) {
        val xy = floatArrayOf(mark.position.x,mark.position.y)
        map(xy)
        val point = PosePoint(xy[0],xy[1],mark.inFrameLikelihood)
        if (point.visible(w,h)) filtered[mark.landmarkType] = point
    }
    return PoseFrame(w,h,filtered,at,image)
}

private fun newTracker() = PoseDetection.getClient(
    PoseDetectorOptions.Builder()
        .setDetectorMode(PoseDetectorOptions.STREAM_MODE)
        .build()
)

// Some devices cannot bind preview + analysis + recording concurrently.
// On those, run the same local tracker on sampled PreviewView frames.
internal enum class CameraMode { Concurrent, PreviewSample, AnalysisOnly }

@Composable
internal fun LivePose(
    front: Boolean, wide: Boolean, retryStandard: Boolean, counter:PoseCounter,
    preparing: Boolean, recording: Boolean, onReading:(PoseReading,String?)->Unit, fail:(String)->Unit,
    onCamera:(LifecycleCameraController?,SelfieView)->Unit, onUnavailable:(Boolean)->Unit,
    captureMode: CameraMode, paused:Boolean,
) {
    val ctx = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current
    val view = remember(ctx,front) {
        PreviewView(ctx).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FIT_CENTER
        }
    }
    var frame by remember(view) { mutableStateOf<PoseFrame?>(null) }
    val currentFail by rememberUpdatedState(fail)
    val currentResult by rememberUpdatedState(onReading)
    val currentCounter by rememberUpdatedState(counter)
    val frozen by rememberUpdatedState(paused)
    val waitingForStart by rememberUpdatedState(preparing)
    val isRecording by rememberUpdatedState(recording)
    val cameraChanged by rememberUpdatedState(onCamera)
    val fallback by rememberUpdatedState(onUnavailable)
    var sampling by remember(view) { mutableStateOf(false) }
    var updatedAt by remember(view) { mutableLongStateOf(SystemClock.elapsedRealtime()) }
    var chosen by remember(view) { mutableStateOf<Int?>(null) }
    var pairedView by remember(view) { mutableStateOf(false) }
    var tryingWide by remember(view) { mutableStateOf(false) }
    var readyForFrames by remember(view) { mutableStateOf(false) }

    // Always evaluate readiness against the same pixels shown to the user.
    // Neither the preparation frames nor the countdown feed the rep counter.
    fun present(result: PoseFrame, analyzer: PoseCounter) {
        if (frozen || analyzer !== currentCounter || result.timestamp == frame?.timestamp) return
        frame=result
        updatedAt=SystemClock.elapsedRealtime()
        val hint = if (!isRecording) setupHint(analyzer.action,result.points,result.width,result.height) else null
        val sample = if (waitingForStart) PoseReading() else
            analyzer.update(result.points,result.width,result.height,result.timestamp)
        chosen=sample.side
        pairedView=sample.pairedView
        currentResult(sample,hint)
    }

    Box(Modifier.fillMaxSize()) {
        AndroidView(factory={ view },modifier=Modifier.fillMaxSize())
        // The encoder reads its own CameraX surface. Only the preview shows
        // the exact image that produced this skeleton, never an older line
        // drawing over a newer camera frame.
        if(!paused)frame?.let { f->
            Box(Modifier.fillMaxSize().background(Color.Black)) {
                f.bitmap?.let { Image(it.asImageBitmap(),"本机姿态分析",Modifier.fillMaxSize(),contentScale=ContentScale.Fit) }
                Skeleton(f,if(counter.action.hasRules)chosen else null,counter.action.needsBothArms || pairedView)
            }
        }
    }
    LaunchedEffect(counter,paused) {
        frame=null
        chosen=null
        counter.pause()
    }
    // Handle permission loss, disabled camera and failed async initialization.
    LaunchedEffect(view) {
        while (isActive) {
            delay(600)
            val gap = SystemClock.elapsedRealtime()-updatedAt
            if(frozen){updatedAt=SystemClock.elapsedRealtime();continue}
            if (gap > 1500L && frame != null) {
                frame = null
                currentCounter.pause()
                currentResult(currentCounter.update(emptyMap(),0,0,0),"画面已中断，请重新入镜。")
            }
            if (gap > 12_000L) {
                fallback(tryingWide)
                break
            }
        }
    }
    LaunchedEffect(view,sampling) {
        if(!sampling)return@LaunchedEffect
        val tracker=newTracker()
        try {
            while(isActive) {
                delay(150L)
                if(frozen || view.previewStreamState.value != PreviewView.StreamState.STREAMING) continue
                val analyzer=currentCounter
                val previous = if (waitingForStart) frame?.bitmap else null
                val image=view.bitmap ?: continue
                val at=SystemClock.elapsedRealtime()
                val result=withContext(Dispatchers.Default) {
                    // PreviewView can still return its last bitmap during a camera stall.
                    // Do not advance the countdown by polling a frozen preview.
                    if (previous != null && previous.sameAs(image)) return@withContext null
                    val pose=Tasks.await(tracker.process(InputImage.fromBitmap(image,0)),10,TimeUnit.SECONDS)
                    pose.toFrame(image.width,image.height,at,image)
                } ?: continue
                present(result,analyzer)
            }
        } catch(cancel:CancellationException){throw cancel}
          catch(_:Exception){currentFail("画面分析已中断，请调整机位重试。")}
        finally {tracker.close()}
    }
    DisposableEffect(view,lifecycle) {
        val main = ContextCompat.getMainExecutor(ctx)
        var alive = true
        val worker=Executors.newSingleThreadExecutor()
        var controller:LifecycleCameraController? = null
        var tracker:com.google.mlkit.vision.pose.PoseDetector? = null
        var stream:androidx.lifecycle.LiveData<CameraState>? = null
        fun unavailable() {
            if (!alive) return
            alive = false
            fallback(tryingWide)
        }
        val observer = Observer<CameraState> { state ->
            if (state.error != null) unavailable()
        }
        try {
            val control = LifecycleCameraController(ctx)
            controller = control

            val provider = if (front && !retryStandard) ProcessCameraProvider.getInstance(ctx) else null
            // Hardware zoom must not change accidentally after recording starts.
            control.isPinchToZoomEnabled = false
            if(captureMode!=CameraMode.AnalysisOnly) {
                control.videoCaptureQualitySelector=QualitySelector.fromOrderedList(listOf(Quality.HD,Quality.SD,Quality.FHD,Quality.LOWEST))
            }
            control.setEnabledUseCases(when(captureMode){
                CameraMode.Concurrent -> CameraController.IMAGE_ANALYSIS or CameraController.VIDEO_CAPTURE
                CameraMode.PreviewSample -> CameraController.VIDEO_CAPTURE
                CameraMode.AnalysisOnly -> CameraController.IMAGE_ANALYSIS
            })
            if(captureMode!=CameraMode.PreviewSample) {
                val detector = newTracker()
                tracker = detector
                control.setImageAnalysisBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                control.setImageAnalysisAnalyzer(worker) { proxy ->
                    val analyzer=currentCounter
                    try {
                        if(frozen || !readyForFrames)return@setImageAnalysisAnalyzer
                        val raw=proxy.toBitmap()
                        val at=proxy.imageInfo.timestamp/1_000_000
                        val transform=Matrix().apply {
                            setRotate(proxy.imageInfo.rotationDegrees.toFloat())
                            if(front)postScale(-1f,1f)
                        }
                        // toBitmap() returns the whole buffer. Apply the shared CameraX
                        // viewport crop before rotation, so analysis and recording agree.
                        val crop = proxy.cropRect
                        val image=Bitmap.createBitmap(raw,crop.left,crop.top,crop.width(),crop.height(),transform,true)
                        if(raw!==image)raw.recycle()
                        val pose=Tasks.await(detector.process(InputImage.fromBitmap(image,0)),10,TimeUnit.SECONDS)
                        val next=pose.toFrame(image.width,image.height,at,image)
                        main.execute {
                            if(alive) present(next,analyzer)
                        }
                    } catch(_:Exception) {
                        main.execute { if(alive)unavailable() }
                    } finally { proxy.close() }
                }
            }
            fun connect(option: SelfieLens<CameraSelector>?) {
                if (!alive) return
                val lens = option?.takeIf { wide }
                tryingWide = lens != null
                val selector = lens?.selector ?: if (front) CameraSelector.DEFAULT_FRONT_CAMERA
                    else CameraSelector.DEFAULT_BACK_CAMERA
                fun connected() {
                    if (!alive) return
                    readyForFrames = true
                    sampling = captureMode == CameraMode.PreviewSample
                    val framing = when {
                        retryStandard -> SelfieView.Fallback
                        lens != null -> SelfieView.Wide
                        option == null -> SelfieView.StandardOnly
                        else -> SelfieView.Standard
                    }
                    cameraChanged(control.takeUnless { captureMode == CameraMode.AnalysisOnly }, framing)
                }
                try {
                    if (!control.hasCamera(selector)) return unavailable()
                    control.cameraSelector = selector
                    view.controller = control
                    control.bindToLifecycle(lifecycle)
                    stream = control.cameraInfo?.cameraState
                    stream?.observe(lifecycle,observer)
                    if (lens != null && lens.zoom < 1f) {
                        val applied = control.setZoomRatio(lens.zoom)
                        applied.addListener({
                            try { applied.get(); connected() }
                            catch (_:Exception) { unavailable() }
                        },main)
                    } else connected()
                } catch (_:Exception) { unavailable() }
            }
            val ready = control.initializationFuture
            ready.addListener({
                if (alive) {
                    try {
                        ready.get()
                        if (provider == null) connect(null) else provider.addListener({
                            if (alive) connect(runCatching { wideSelfieLens(provider.get().availableCameraInfos) }.getOrNull())
                        },main)
                    } catch (_:Exception) { unavailable() }
                }
            },main)
        } catch (_:Exception) { unavailable() }
        onDispose {
            alive = false
            stream?.removeObserver(observer)
            readyForFrames = false
            cameraChanged(null,SelfieView.Pending)
            view.controller = null
            controller?.unbind()
            controller?.clearImageAnalysisAnalyzer()
            worker.shutdown()
            tracker?.close()
            currentCounter.pause()
        }
    }
}

@Composable
internal fun ClipPose(
    uri:Uri, counter:PoseCounter, onReading:(PoseReading,Float)->Unit,
    finish:()->Unit, fail:(String)->Unit,
) {
    val context = LocalContext.current
    var frame by remember(uri) { mutableStateOf<PoseFrame?>(null) }
    var selected by remember(uri) { mutableStateOf<Int?>(null) }
    var pairedView by remember(uri) { mutableStateOf(false) }
    // The sampled frame and the skeleton are rendered together, even on slower phones.
    Box(Modifier.fillMaxSize()) {
        frame?.let { current ->
            current.bitmap?.let {
                Image(it.asImageBitmap(),"所选视频的取样画面",Modifier.fillMaxSize(),contentScale=ContentScale.Fit)
            }
            Skeleton(current,if(counter.action.hasRules)selected else null,counter.action.needsBothArms || pairedView)
        }
    }
    LaunchedEffect(uri,counter) {
        try {
            withContext(Dispatchers.IO) {
                val video = MediaMetadataRetriever()
                try {
                    require(uri.scheme == "content")
                    context.contentResolver.openFileDescriptor(uri,"r")?.use { video.setDataSource(it.fileDescriptor) }
                        ?: throw IllegalArgumentException()
                    val length = video.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0
                    val width = video.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 0
                    val height = video.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 0
                    if (length !in 200..60_000 || width < 32 || height < 32 || width.toLong()*height > 10_000_000 ||
                        (Build.VERSION.SDK_INT < 27 && width.toLong()*height > 2_100_000)) {
                        withContext(Dispatchers.Main) { fail("请选择时长不超过 60 秒的普通分辨率视频。") }
                        return@withContext
                    }
                    val detector = newTracker()
                    try {
                        var time = 0L
                        while (time < length) {
                            ensureActive()
                            val tick = SystemClock.elapsedRealtime()
                            val image = if (Build.VERSION.SDK_INT >= 27)
                                video.getScaledFrameAtTime(time*1000,MediaMetadataRetriever.OPTION_CLOSEST,720,720)
                            else video.getFrameAtTime(time*1000,MediaMetadataRetriever.OPTION_CLOSEST)
                            requireNotNull(image)
                            // Wait off the UI thread; process just one bitmap at a time.
                            val pose = Tasks.await(detector.process(InputImage.fromBitmap(image,0)),15,TimeUnit.SECONDS)
                            val current = pose.toFrame(image.width,image.height,time,image)
                            withContext(Dispatchers.Main) {
                                val sample = counter.update(current.points,current.width,current.height,current.timestamp)
                                frame = current
                                selected = sample.side
                                pairedView = sample.pairedView
                                onReading(sample, (time.toFloat()/length).coerceIn(0f,1f))
                            }
                            time += 100
                            delay((100 - (SystemClock.elapsedRealtime()-tick)).coerceAtLeast(0L))
                        }
                        withContext(Dispatchers.Main) { finish() }
                    } finally { detector.close() }
                } finally { video.release() }
            }
        } catch (cancel:CancellationException) {
            throw cancel
        } catch (_:Exception) {
            fail("未能分析这段视频。请确认文件完整、格式可播放，再选择本机短视频。")
        }
    }
}

private val links = listOf(
    SHOULDER to ELBOW, ELBOW to WRIST, SHOULDER to HIP, HIP to KNEE, KNEE to ANKLE
)

@Composable
private fun Skeleton(frame:PoseFrame,chosen:Int?,both:Boolean=false) {
    Canvas(Modifier.fillMaxSize()) {
        val scale = min(size.width/frame.width,size.height/frame.height)
        val left = (size.width - scale*frame.width)/2
        val top = (size.height - scale*frame.height)/2
        fun dot(id:Int):Offset? = frame.points[id]?.let { Offset(left+it.x*scale,top+it.y*scale) }
        fun drawLimb(id1:Int,id2:Int,active:Boolean) {
            val a = dot(id1) ?: return
            val b = dot(id2) ?: return
            val color = if (active) Color(0xff42efbc) else Color.White.copy(alpha=.55f)
            val stroke = density * (if (active) 3f else 1.5f)
            drawLine(Color.Black.copy(alpha=.42f),a,b,stroke+1.5f*density,StrokeCap.Round)
            drawLine(color,a,b,stroke,StrokeCap.Round)
            if (active) for (joint in listOf(a,b)) {
                drawCircle(Color.Black.copy(alpha=.55f),density*5,joint)
                drawCircle(color,density*3.5f,joint)
            }
        }
        drawLimb(SHOULDER,SHOULDER+1,false)
        drawLimb(HIP,HIP+1,false)
        for (side in listOf(0,1).sortedBy { it == chosen }) {
            for ((a,b) in links) drawLimb(a+side,b+side,side==chosen || (both && chosen!=null))
        }
    }
}

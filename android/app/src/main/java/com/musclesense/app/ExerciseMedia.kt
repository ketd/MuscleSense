package com.musclesense.app

import android.util.Log
import android.view.Choreographer
import androidx.activity.compose.LocalActivity
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.AndroidEmbeddedExternalSurface
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import java.util.concurrent.Executors

@Composable
internal fun ColumnScope.ExerciseMedia(exercise: Exercise, model: BodyModel, onModelChange: (BodyModel) -> Unit) {
    var demo by rememberSaveable(exercise.id) { mutableStateOf(true) }
    val camera = rememberSaveable(exercise.id) { mutableStateOf(MotionCamera()) }
    val playback = rememberSaveable(exercise.id) { mutableStateOf(Playback()) }
    val position = rememberSaveable(exercise.id) { mutableFloatStateOf(0f) }
    Row(
        Modifier.fillMaxWidth().padding(bottom = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Segments(
            options = listOf("3D 演示", "肌肉图谱"),
            selected = if (demo) 0 else 1,
            onSelect = { demo = it == 0 },
            modifier = Modifier.weight(1f),
        )
        ModelPicker(model, onModelChange)
    }
    val maxSize = (LocalConfiguration.current.screenHeightDp.dp * .48f).coerceIn(180.dp, 384.dp)
    val frame = Modifier.align(Alignment.CenterHorizontally).sizeIn(maxWidth = maxSize).fillMaxWidth().aspectRatio(1f)
    if (demo) {
        key(exercise.id, model) {
            MotionPlayer(exercise.motionFile(model), exercise.name, frame, camera, playback, position)
        }
    } else {
        AtlasSurface(model, frame, exercise = exercise)
    }
}

@Composable
internal fun MotionPlayer(
    filename: String,
    name: String,
    frame: Modifier,
    camera: MutableState<MotionCamera>,
    playback: MutableState<Playback>,
    position: MutableFloatState,
    staticScene: Boolean = false,
) {
    val assets = LocalContext.current.assets
    val lifecycle = (LocalActivity.current as LifecycleOwner).lifecycle
    val lifecycleState by lifecycle.currentStateFlow.collectAsState()
    val requests = remember { Channel<Unit>(Channel.CONFLATED) }
    var clip by remember { mutableStateOf<MotionClip?>(null) }
    var failed by remember { mutableStateOf(false) }
    var seeking by remember { mutableStateOf(false) }
    val controls = playback.value
    val action = if (controls.paused) "播放演示" else "暂停演示"
    fun toggle() { playback.value = playback.value.copy(paused = !playback.value.paused) }

    // The UI clock owns progress. A busy GPU drops redundant draw requests instead of
    // accumulating work or slowing down playback. Paused scenes redraw only on input.
    val running = !staticScene && controls.canPlay(lifecycleState == Lifecycle.State.RESUMED, seeking)
    val duration = clip?.durationSec
    if (running && duration != null) {
        DisposableEffect(controls, duration) {
            val clock = Choreographer.getInstance()
            val tick = object : Choreographer.FrameCallback {
                var active = true
                var last = 0L
                override fun doFrame(time: Long) {
                    if (!active) return
                    if (last != 0L) {
                        position.floatValue = controls.advance(position.floatValue, time - last, duration)
                        requests.trySend(Unit)
                    }
                    last = time
                    clock.postFrameCallback(this)
                }
            }
            clock.postFrameCallback(tick)
            onDispose {
                // A callback already batched for the current vsync cannot be removed.
                // Invalidate it before it has a chance to post itself again.
                tick.active = false
                clock.removeFrameCallback(tick)
            }
        }
    }

    Box(frame.clip(RoundedCornerShape(18.dp)).background(Soft), contentAlignment = Alignment.Center) {
        if (!failed) {
            AndroidEmbeddedExternalSurface(Modifier.matchParentSize()) {
                onSurface { surface, width, height ->
                    var viewport by mutableStateOf(IntSize(width, height))
                    surface.onChanged { w, h ->
                        viewport = IntSize(w, h)
                        requests.trySend(Unit)
                    }
                    surface.onDestroyed { clip = null }
                    try {
                        Executors.newSingleThreadExecutor().asCoroutineDispatcher().use { dispatcher ->
                            withContext(dispatcher) {
                                MotionRenderer().use { renderer ->
                                    val header = renderer.prepare(surface, assets, filename)
                                    var first = true
                                    requests.trySend(Unit)
                                    for (request in requests) {
                                        val (w, h) = viewport
                                        if (!surface.isValid || w <= 0 || h <= 0) continue
                                        renderer.draw(w, h, camera.value, position.floatValue)
                                        if (first) {
                                            first = false
                                            withContext(Dispatchers.Main.immediate) { clip = header }
                                        }
                                    }
                                }
                            }
                        }
                    } catch (e: CancellationException) {
                        throw e
                    } catch (e: Exception) {
                        ensureActive()
                        Log.w("MotionScene", "Cannot display $filename", e)
                        clip = null
                        failed = true
                    }
                }
            }
        }
        val loaded = clip
        when {
            failed -> Text(if (staticScene) "暂时无法加载器械模型" else "暂时无法加载 3D 演示，可切换到肌肉图谱", Modifier.padding(20.dp), color = Muted)
            loaded == null -> CircularProgressIndicator(Modifier.size(28.dp))
            else -> {
                fun changeCamera(next: MotionCamera) {
                    camera.value = next
                    requests.trySend(Unit)
                }
                MotionGestures(
                    name, action, camera, loaded.elevation, ::changeCamera, if (staticScene) null else ::toggle,
                )
                var showHint by remember { mutableStateOf(true) }
                LaunchedEffect(Unit) {
                    delay(3_000)
                    showHint = false
                }
                AnimatedVisibility(
                    visible = showHint && camera.value == MotionCamera(),
                    modifier = Modifier.align(Alignment.BottomStart),
                    exit = fadeOut(),
                ) {
                    Text(
                        "拖动旋转 · 双指缩放", fontSize = 12.sp, lineHeight = 17.sp,
                        modifier = Modifier.padding(10.dp)
                            .background(Color.White.copy(alpha = .88f), CircleShape)
                            .padding(horizontal = 10.dp, vertical = 5.dp),
                    )
                }
                IconButton(
                    onClick = { changeCamera(MotionCamera()) },
                    modifier = Modifier.align(Alignment.TopEnd).padding(4.dp)
                        .semantics { contentDescription = "复位视角" },
                ) {
                    Box(Modifier.size(36.dp).background(Color.White.copy(alpha = .92f), CircleShape),
                        contentAlignment = Alignment.Center) { LineIcon(Symbol.Reset, Ink, 18.dp) }
                }
            }
        }
    }
    if (!failed && !staticScene) {
        Row(Modifier.fillMaxWidth().heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically) {
            IconButton(
                enabled = clip != null, onClick = ::toggle,
                modifier = Modifier.semantics { contentDescription = action },
            ) { LineIcon(if (controls.paused) Symbol.Play else Symbol.Pause, Ink) }
            MotionSlider(position, clip != null, Modifier.weight(1f), onSeek = {
                seeking = true
                position.floatValue = it.coerceIn(0f, 1f)
                requests.trySend(Unit)
            }, onDone = { seeking = false })
            TextButton(
                enabled = clip != null,
                onClick = { playback.value = controls.copy(slow = !controls.slow) },
                modifier = Modifier.semantics { contentDescription = if (controls.slow) "恢复原速" else "切换半速" },
            ) {
                Text(if (controls.slow) "0.5×" else "1×", color = if (controls.slow) Accent else Ink,
                    fontWeight = FontWeight.Bold)
            }
        }
    }
}

// Isolate the frequently changing value from composition of the rest of the detail screen.
@Composable
private fun MotionSlider(
    position: FloatState,
    enabled: Boolean,
    modifier: Modifier,
    onSeek: (Float) -> Unit,
    onDone: () -> Unit,
) {
    Slider(
        value = position.floatValue,
        colors = SliderDefaults.colors(inactiveTrackColor = DividerColor),
        enabled = enabled,
        onValueChange = onSeek,
        onValueChangeFinished = onDone,
        modifier = modifier.semantics { contentDescription = "演示进度" },
    )
}

@Composable
private fun BoxScope.MotionGestures(
    name: String,
    action: String,
    camera: State<MotionCamera>,
    elevation: Float,
    onChange: (MotionCamera) -> Unit,
    onToggle: (() -> Unit)?,
) {
    Box(
        Modifier.matchParentSize()
            .pointerInput(elevation) {
                awaitEachGesture {
                    val down = awaitFirstDown().position
                    val start = camera.value
                    var dragging = false
                    var multi = false
                    do {
                        val event = awaitPointerEvent()
                        if (event.changes.any { it.isConsumed }) break
                        multi = multi || event.changes.size > 1
                        // Use displacement since first contact, including the final up.
                        // Coalesced touch events must not shorten an orbit.
                        val motion = event.changes.first().position - down
                        if (multi || motion.getDistance() > viewConfiguration.touchSlop) dragging = true
                        if (dragging) {
                            // Start inside the model to orbit in either axis. Outside, the
                            // surrounding vertical scroll view keeps its normal behavior.
                            if (event.changes.size > 1) {
                                val center = event.calculateCentroid(useCurrent = false)
                                val pan = event.calculatePan()
                                if (center != Offset.Unspecified) {
                                    onChange(camera.value.pinch(
                                        event.calculateZoom(),
                                        center.x / size.width - .5f, center.y / size.height - .5f,
                                        pan.x / size.width, pan.y / size.height,
                                    ))
                                }
                            } else if (!multi) {
                                onChange(start.orbit(motion.x / size.width, motion.y / size.height, elevation))
                            }
                            event.changes.forEach { it.consume() }
                        } else if (onToggle != null && event.changes.none { it.pressed }) {
                            event.changes.forEach { it.consume() }
                            onToggle()
                        }
                    } while (event.changes.any { it.pressed })
                }
            }
            .semantics {
                contentDescription = name + if (onToggle == null) "三维器械" else "三维动作"
                if (onToggle != null) onClick(label = action) { onToggle(); true }
                customActions = listOf(
                    CustomAccessibilityAction("向左旋转") { onChange(camera.value.orbit(-.125f, 0f, elevation)); true },
                    CustomAccessibilityAction("向右旋转") { onChange(camera.value.orbit(.125f, 0f, elevation)); true },
                    CustomAccessibilityAction("放大") { onChange(camera.value.pinch(1.4f)); true },
                    CustomAccessibilityAction("缩小") { onChange(camera.value.pinch(1 / 1.4f)); true },
                )
            },
    )
}

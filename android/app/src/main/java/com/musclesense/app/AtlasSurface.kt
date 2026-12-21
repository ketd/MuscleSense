package com.musclesense.app

import android.util.Log
import androidx.compose.foundation.AndroidEmbeddedExternalSurface
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculatePan
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.listSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.conflate
import java.util.concurrent.Executors
import kotlin.math.abs

internal data class AtlasTap(val x: Float, val y: Float)

private data class Frame(
    val size: IntSize,
    val camera: AtlasCamera,
    val primary: List<Int>,
    val secondary: List<Int>,
    val tap: AtlasTap?,
    val xray: Boolean,
)

private val cameraSaver = listSaver<AtlasCamera, Float>(
    save = { listOf(it.yaw, it.zoom, it.shift) },
    restore = { AtlasCamera(it[0], it[1], it[2]) },
)

@Composable
internal fun AtlasSurface(
    model: BodyModel,
    modifier: Modifier,
    exercise: Exercise? = null,
    selected: Int? = null,
    xray: Boolean = false,
    primaryOverride: List<Int>? = null,
    secondaryOverride: List<Int>? = null,
    onPick: ((Int) -> Unit)? = null,
) {
    val assets = LocalContext.current.assets
    val focus = atlasView(exercise?.region, exercise?.id)
    val home = AtlasCamera(focus.yaw)
    var camera by rememberSaveable(exercise?.id, stateSaver = cameraSaver) { mutableStateOf(home) }
    val primary by rememberUpdatedState(primaryOverride ?: exercise?.primaryIds ?: listOfNotNull(selected))
    val secondary by rememberUpdatedState(secondaryOverride ?: exercise?.secondaryIds.orEmpty())
    val pick by rememberUpdatedState(onPick)
    val reveal by rememberUpdatedState(xray)
    LaunchedEffect(selected, xray) {
        if (xray) camera = home
    }

    fun transform(degrees: Float = 0f, zoom: Float = 1f, pan: Float = 0f) {
        camera = camera.transformed(degrees, zoom, pan)
    }

    Box(
        modifier.clip(RoundedCornerShape(18.dp)).background(Soft),
        contentAlignment = Alignment.Center,
    ) {
        key(model) {
            var tap by remember { mutableStateOf<AtlasTap?>(null) }
            var ready by remember { mutableStateOf(false) }
            var failed by remember { mutableStateOf(false) }

            if (!failed) {
                AndroidEmbeddedExternalSurface(Modifier.matchParentSize()) {
                    onSurface { surface, width, height ->
                        var viewport by mutableStateOf(IntSize(width, height))
                        surface.onChanged { w, h -> viewport = IntSize(w, h) }
                        surface.onDestroyed { ready = false }
                        try {
                            // EGL requires a single thread, including during teardown.
                            Executors.newSingleThreadExecutor().asCoroutineDispatcher().use { dispatcher ->
                                withContext(dispatcher) {
                                    AtlasRenderer().use { renderer ->
                                        renderer.prepare(surface, assets, model)
                                        snapshotFlow { Frame(viewport, camera, primary, secondary, tap, reveal) }
                                            .conflate().collect { frame ->
                                                val (w, h) = frame.size
                                                if (!surface.isValid || w <= 0 || h <= 0) return@collect
                                                val projected = frame.camera.projected(focus, w.toFloat() / h, model)
                                                val id = renderer.draw(
                                                    w, h, projected, frame.primary, frame.secondary, frame.tap, frame.xray,
                                                )
                                                if (!ready || id != null) withContext(Dispatchers.Main.immediate) {
                                                    ready = true
                                                    if (id != null && tap == frame.tap) {
                                                        tap = null
                                                        pick?.invoke(id)
                                                    }
                                                }
                                            }
                                    }
                                }
                            }
                        } catch (e: CancellationException) {
                            throw e
                        } catch (e: Exception) {
                            Log.w("MuscleAtlas", "Cannot display the 3D view", e)
                            failed = true
                        }
                    }
                }
            }

            when {
                failed && exercise != null -> MuscleImage(exercise, model, 224.dp, Modifier.matchParentSize())
                failed -> Text("无法显示三维模型，请通过肌肉列表查看动作", color = Muted, modifier = Modifier.padding(20.dp))
                !ready -> CircularProgressIndicator(modifier = Modifier.size(28.dp))
                else -> {
                    // Leave vertical drags to the exercise scroll view until the
                    // user zooms in. The full atlas has its own fixed viewport.
                    Box(
                        Modifier.matchParentSize()
                            .pointerInput(Unit) {
                                detectTapGestures(
                                    onTap = { if (pick != null) tap = AtlasTap(it.x / size.width, it.y / size.height) },
                                    onDoubleTap = { camera = home },
                                )
                            }
                            .pointerInput(Unit) {
                                awaitEachGesture {
                                    awaitFirstDown(requireUnconsumed = false)
                                    var accumulated = androidx.compose.ui.geometry.Offset.Zero
                                    var dragging = false
                                    do {
                                        val event = awaitPointerEvent()
                                        if (event.changes.any { it.isConsumed }) break
                                        val pan = event.calculatePan()
                                        accumulated += pan
                                        if (!dragging) {
                                            if (event.changes.size > 1) dragging = true
                                            else if (accumulated.getDistance() >= viewConfiguration.touchSlop) {
                                                if (exercise != null && camera.zoom == 1f &&
                                                    abs(accumulated.y) > abs(accumulated.x)) break
                                                dragging = true
                                            }
                                        }
                                        if (dragging) {
                                            transform(pan.x * 260f / size.width, event.calculateZoom(), pan.y / size.height)
                                            event.changes.forEach { it.consume() }
                                        }
                                    } while (event.changes.any { it.pressed })
                                }
                            }
                            .semantics {
                                contentDescription = model.label + "性" + (exercise?.muscle ?: "全身") + "三维图谱"
                                customActions = listOf(
                                    CustomAccessibilityAction("向左旋转") { transform(-30f); true },
                                    CustomAccessibilityAction("向右旋转") { transform(30f); true },
                                )
                            },
                    )
                    Column(
                        Modifier.align(Alignment.CenterEnd).padding(end = 8.dp)
                            .background(Color.White.copy(alpha = 0.91f), RoundedCornerShape(18.dp)),
                    ) {
                        AtlasButton("放大", Symbol.Plus, camera.zoom < 4f) { transform(zoom = 1.4f) }
                        AtlasButton("缩小", Symbol.Minus, camera.zoom > 1f) { transform(zoom = 1 / 1.4f) }
                        AtlasButton("复位", Symbol.Reset) { camera = home }
                    }
                    if (exercise == null) {
                        val front = ((camera.yaw % 360f + 360f) % 360f).let { it < 90f || it >= 270f }
                        Segments(
                            options = listOf("正面", "背面"),
                            selected = if (front) 0 else 1,
                            onSelect = { camera = camera.copy(yaw = it * 180f) },
                            modifier = Modifier.align(Alignment.TopStart).padding(8.dp).width(132.dp),
                        )
                    } else {
                        Text(
                            "拖动旋转 · 双指缩放", fontSize = 12.sp,
                            modifier = Modifier.align(Alignment.BottomStart).padding(12.dp)
                                .background(Color.White.copy(alpha = .9f), RoundedCornerShape(12.dp))
                                .padding(horizontal = 10.dp, vertical = 4.dp),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun AtlasButton(name: String, icon: Symbol, enabled: Boolean = true, onClick: () -> Unit) {
    IconButton(
        onClick = onClick, enabled = enabled,
        modifier = Modifier.semantics { contentDescription = name },
    ) {
        LineIcon(icon, if (enabled) Ink else Muted.copy(alpha = .45f))
    }
}

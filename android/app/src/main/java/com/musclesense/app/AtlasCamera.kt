package com.musclesense.app

import kotlin.math.max

/** World values are based on the male asset. Apply model.scale only on projection. */
internal data class AtlasView(val centerY: Float, val height: Float, val yaw: Float)

internal fun atlasView(region: String?, exerciseId: String? = null): AtlasView = when (exerciseId) {
    "calf-raise" -> AtlasView(0.28f, 0.51f, 163f)
    "glute-bridge" -> AtlasView(0.81f, 0.56f, 156f)
    "leg-curl", "kettlebell-deadlift" -> AtlasView(0.68f, 0.78f, 163f)
    "trap-bar-deadlift", "leg-press" -> AtlasView(0.69f, 0.79f, 60f)
    "leg-extension" -> AtlasView(0.665f, 0.61f, 16f)
    "incline-press" -> AtlasView(1.316f, 0.50f, 15f)
    else -> when (region) {
        "胸部" -> AtlasView(1.26f, 0.51f, 12f)
        "背部" -> AtlasView(1.18f, 0.62f, 165f)
        "腿部" -> AtlasView(0.63f, 0.75f, 15f)
        "肩部" -> AtlasView(1.285f, 0.48f, 53f)
        "手臂" -> AtlasView(1.21f, 0.57f, 32f)
        "核心" -> AtlasView(1.08f, 0.59f, -10f)
        else -> AtlasView(0.86f, 1.82f, 0f)
    }
}

internal data class AtlasCamera(val yaw: Float, val zoom: Float = 1f, val shift: Float = 0f) {
    fun transformed(degrees: Float, zoomFactor: Float, scrollFraction: Float): AtlasCamera {
        val newZoom = (zoom * zoomFactor).coerceIn(1f, 4f)
        val panLimit = (1f - 1f / newZoom) / 2f
        return AtlasCamera(
            yaw = (yaw + degrees) % 360f,
            zoom = newZoom,
            shift = (shift + scrollFraction / zoom).coerceIn(-panLimit, panLimit),
        )
    }

    fun projected(view: AtlasView, aspect: Float, model: BodyModel): AtlasView {
        val minWidth = if (view.height > 1f) 0.76f else 0.56f
        val span = max(view.height, minWidth / aspect)
        return AtlasView(
            centerY = (view.centerY + span * shift) * model.scale,
            height = span * model.scale / zoom,
            yaw = yaw,
        )
    }
}

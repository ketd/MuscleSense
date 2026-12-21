package com.musclesense.app

import android.hardware.camera2.CameraCharacteristics
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.CameraInfo
import androidx.camera.core.CameraSelector

internal enum class SelfieView { Pending, Standard, Wide, StandardOnly, Fallback }

// Compare projected fields of view relative to the default front camera at 1×.
// The native factor ranks lenses; only the supported zoom is sent to CameraX.
internal data class SelfieLens<T>(val selector: T, val nativeFactor: Float, val zoom: Float)

internal fun <T> widestSelfie(candidates: List<SelfieLens<T>>): SelfieLens<T>? =
    candidates.asSequence().filter {
        it.nativeFactor.isFinite() && it.nativeFactor > 0f && it.zoom > 0f && it.zoom <= 1f &&
            it.nativeFactor * it.zoom < 1f
    }.minByOrNull { it.nativeFactor * it.zoom }

@androidx.annotation.OptIn(ExperimentalCamera2Interop::class)
private fun CameraInfo.focalRatio(): Float? = runCatching {
    val info = Camera2CameraInfo.from(this)
    val sensor = info.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)
        ?: return null
    val focal = info.getCameraCharacteristic(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
        ?.firstOrNull() ?: return null
    (focal / sensor.width).takeIf { it.isFinite() && it > 0f }
}.getOrNull()

@androidx.annotation.OptIn(ExperimentalCamera2Interop::class)
internal fun wideSelfieLens(available: List<CameraInfo>): SelfieLens<CameraSelector>? {
    val fronts = CameraSelector.DEFAULT_FRONT_CAMERA.filter(available)
    val primary = fronts.firstOrNull() ?: return null
    val base = primary.focalRatio()
    val lenses = mutableListOf<SelfieLens<CameraSelector>>()
    for (camera in fronts) {
        val minimum = camera.zoomState.value?.minZoomRatio ?: 1f
        val native = if (camera == primary) 1f else {
            val ratio = camera.focalRatio()
            if (ratio != null && base != null) ratio / base else camera.intrinsicZoomRatio
        }
        lenses += SelfieLens(camera.cameraSelector, native, minimum)

        // Prefer the logical camera's own seamless zoom-out when present.
        // CameraX 1.5.3 does not expose zoomState on physical CameraInfo objects.
        if (minimum < 1f || base == null || !camera.isLogicalMultiCameraSupported) continue
        val logicalId = Camera2CameraInfo.from(camera).cameraId
        for (physical in camera.physicalCameraInfos) {
            val ratio = physical.focalRatio() ?: continue
            if (ratio >= base || physical.lensFacing != CameraSelector.LENS_FACING_FRONT) continue
            val physicalId = Camera2CameraInfo.from(physical).cameraId
            val selector = CameraSelector.Builder()
                .requireLensFacing(CameraSelector.LENS_FACING_FRONT)
                .addCameraFilter { infos -> infos.filter { Camera2CameraInfo.from(it).cameraId == logicalId } }
                .setPhysicalCameraId(physicalId)
                .build()
            lenses += SelfieLens(selector, ratio / base, 1f)
        }
    }
    return widestSelfie(lenses)
}

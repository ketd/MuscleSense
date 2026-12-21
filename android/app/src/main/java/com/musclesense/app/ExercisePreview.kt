package com.musclesense.app

import android.graphics.BitmapFactory
import android.util.LruCache
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.IOException

// 288 px RGBA bitmaps. Cache roughly one model's catalogue, including returns from detail.
private val previews = object : LruCache<String, ImageBitmap>(8 * 1024 * 1024) {
    override fun sizeOf(key: String, value: ImageBitmap) = value.width * value.height * 4
}

@Composable
internal fun ExercisePreview(exercise: Exercise, model: BodyModel, size: Dp) {
    AssetPreview(exercise.previewFile(model), Modifier.size(size)) { MuscleImage(exercise, model, size) }
}

@Composable
internal fun AssetPreview(file: String, modifier: Modifier, fallback: @Composable () -> Unit = {}) {
    val assets = LocalContext.current.assets
    key(file) {
        val preview by produceState<ImageBitmap?>(previews.get(file)) {
            if (value == null) {
                value = withContext(Dispatchers.IO) {
                    try {
                        assets.open(file).use { BitmapFactory.decodeStream(it) }?.asImageBitmap()
                            ?.also { previews.put(file, it) }
                    } catch (_: IOException) {
                        null
                    }
                }
            }
        }
        Box(modifier.clip(RoundedCornerShape(16.dp)).background(Soft)) {
            val image = preview
            if (image != null) {
                Image(image, contentDescription = null, modifier = Modifier.matchParentSize())
            } else {
                fallback()
            }
        }
    }
}

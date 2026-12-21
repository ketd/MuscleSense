package com.musclesense.app

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconToggleButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

internal val Ink = Color(0xFF191B20)
internal val Muted = Color(0xFF646B76)
internal val Soft = Color(0xFFF4F5F7)
internal val Auxiliary = Color(0xFFF7AB35)
internal val Accent = Color(0xFFF35425)
internal val DividerColor = Color(0xFFECEEF0)

@Composable
internal fun MuscleImage(exercise: Exercise, model: BodyModel, size: Dp, modifier: Modifier = Modifier) {
    val female = model == BodyModel.Female
    val drawable = when (exercise.region) {
        "胸部" -> if (female) R.drawable.muscle_chest_female else R.drawable.muscle_chest
        "背部" -> if (female) R.drawable.muscle_back_female else R.drawable.muscle_back
        "腿部" -> if (female) R.drawable.muscle_legs_female else R.drawable.muscle_legs
        "肩部" -> if (female) R.drawable.muscle_shoulders_female else R.drawable.muscle_shoulders
        "手臂" -> if (female) R.drawable.muscle_arms_female else R.drawable.muscle_arms
        "核心" -> if (female) R.drawable.muscle_core_female else R.drawable.muscle_core
        else -> R.drawable.brand_mark
    }
    Box(
        modifier.clip(RoundedCornerShape(16.dp)).background(Soft),
        contentAlignment = Alignment.Center,
    ) {
        Image(painterResource(drawable), contentDescription = null, modifier = Modifier.size(size))
    }
}

@Composable
internal fun PageHeader(title: String, onBack: () -> Unit, action: @Composable () -> Unit = {}) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 60.dp).padding(horizontal = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconButton(onClick = onBack, modifier = Modifier.semantics { contentDescription = "返回" }) {
            LineIcon(Symbol.Back, Ink, 24.dp)
        }
        Text(
            title,
            Modifier.weight(1f).semantics { heading() },
            textAlign = TextAlign.Center,
            fontWeight = FontWeight.Bold,
            fontSize = 18.sp,
        )
        Box(Modifier.size(48.dp)) { action() }
    }
}

@Composable
internal fun FavoriteButton(name: String, saved: Boolean, onToggle: () -> Unit) {
    IconToggleButton(
        checked = saved,
        onCheckedChange = { onToggle() },
        modifier = Modifier.semantics { contentDescription = if (saved) "取消收藏$name" else "收藏$name" },
    ) {
        LineIcon(Symbol.Bookmark, if (saved) Accent else Muted, 23.dp, filled = saved)
    }
}

internal enum class Symbol { Dumbbell, Sliders, Back, Bookmark, Search, Close, External, Cube, Play, Pause, Reset, Plus, Minus, Chevron }

@Composable
internal fun LineIcon(symbol: Symbol, tint: Color, iconSize: Dp = 20.dp, filled: Boolean = false) {
    Canvas(Modifier.size(iconSize)) {
        val ratio = size.width / 24f
        val stroke = Stroke(width = 1.8f, cap = StrokeCap.Round, join = StrokeJoin.Round)
        withTransform({ scale(ratio, ratio, Offset.Zero) }) {
            fun segment(x: Float, y: Float, endX: Float, endY: Float) {
                drawLine(tint, Offset(x, y), Offset(endX, endY), stroke.width, StrokeCap.Round)
            }
            when (symbol) {
                Symbol.Dumbbell -> {
                    segment(7f, 12f, 17f, 12f)
                    for (x in listOf(6f, 18f)) {
                        segment(x, 5f, x, 19f)
                        val side = if (x < 12f) -1 else 1
                        segment(x + side * 3, 8f, x + side * 3, 16f)
                        segment(x, 12f, x + side * 4, 12f)
                    }
                }
                Symbol.Sliders -> {
                    segment(3f, 7f, 6f, 7f)
                    segment(11f, 7f, 21f, 7f)
                    drawCircle(tint, 2.5f, Offset(8.5f, 7f), style = stroke)
                    segment(3f, 17f, 13f, 17f)
                    segment(18f, 17f, 21f, 17f)
                    drawCircle(tint, 2.5f, Offset(15.5f, 17f), style = stroke)
                }
                Symbol.Bookmark -> {
                    val path = Path().apply {
                        moveTo(5f, 21f)
                        lineTo(5f, 5f)
                        quadraticTo(5f, 3f, 7f, 3f)
                        lineTo(17f, 3f)
                        quadraticTo(19f, 3f, 19f, 5f)
                        lineTo(19f, 21f)
                        lineTo(12f, 16.5f)
                        close()
                    }
                    drawPath(path, tint, style = if (filled) Fill else stroke)
                }
                Symbol.Cube -> {
                    val path = Path().apply {
                        moveTo(12f, 2f); lineTo(21f, 7f); lineTo(21f, 17f)
                        lineTo(12f, 22f); lineTo(3f, 17f); lineTo(3f, 7f); close()
                        moveTo(3f, 7f); lineTo(12f, 12f); lineTo(21f, 7f)
                        moveTo(12f, 12f); lineTo(12f, 22f)
                    }
                    drawPath(path, tint, style = stroke)
                }
                Symbol.Play -> {
                    drawPath(Path().apply {
                        moveTo(6f, 3f); lineTo(21f, 12f); lineTo(6f, 21f); close()
                    }, tint)
                }
                Symbol.Pause -> {
                    for (x in listOf(8f, 16f)) drawLine(tint, Offset(x, 5f), Offset(x, 19f), 4f, StrokeCap.Round)
                }
                Symbol.Reset -> {
                    drawArc(tint, 210f, 299f, false, Offset(4f, 4f), androidx.compose.ui.geometry.Size(16f, 16f), style = stroke)
                    segment(4f, 3f, 4f, 9f)
                    segment(4f, 9f, 10f, 9f)
                }
                Symbol.Plus, Symbol.Minus -> {
                    segment(5f, 12f, 19f, 12f)
                    if (symbol == Symbol.Plus) segment(12f, 5f, 12f, 19f)
                }
                Symbol.Chevron -> {
                    segment(9f, 4f, 17f, 12f)
                    segment(17f, 12f, 9f, 20f)
                }
                Symbol.Back -> {
                    segment(15f, 4f, 7f, 12f)
                    segment(7f, 12f, 15f, 20f)
                }
                Symbol.Search -> {
                    drawCircle(tint, 7.5f, Offset(10.5f, 10.5f), style = stroke)
                    segment(16f, 16f, 21f, 21f)
                }
                Symbol.Close -> {
                    segment(6f, 6f, 18f, 18f)
                    segment(6f, 18f, 18f, 6f)
                }
                Symbol.External -> {
                    segment(5f, 19f, 19f, 5f)
                    segment(5f, 5f, 19f, 5f)
                    segment(19f, 5f, 19f, 19f)
                }
            }
        }
    }
}

@Composable
internal fun ModelPicker(model: BodyModel, onModelChange: (BodyModel) -> Unit) {
    Segments(
        options = BodyModel.entries.map { it.label },
        selected = model.ordinal,
        onSelect = { onModelChange(BodyModel.entries[it]) },
        modifier = Modifier.width(104.dp),
    )
}

@Composable
internal fun Segments(
    options: List<String>,
    selected: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier.selectableGroup().background(Soft, RoundedCornerShape(14.dp)).padding(4.dp),
    ) {
        options.forEachIndexed { index, label ->
            val active = selected == index
            Box(
                Modifier.weight(1f).clip(RoundedCornerShape(10.dp))
                    .background(if (active) Color.White else Color.Transparent)
                    .selectable(selected = active, role = Role.Tab) { onSelect(index) }
                    .heightIn(min = 40.dp).padding(horizontal = 2.dp, vertical = 4.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    label,
                    fontSize = 15.sp,
                    lineHeight = 20.sp,
                    color = if (active) Ink else Muted,
                    fontWeight = if (active) FontWeight.SemiBold else FontWeight.Normal,
                    textAlign = TextAlign.Center,
                )
            }
        }
    }
}

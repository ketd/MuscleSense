package com.musclesense.app

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.util.Locale

internal fun Double.kilos(): String =
    DecimalFormat("0.##", DecimalFormatSymbols(Locale.ROOT)).format(this)

internal fun trainingTime(seconds: Long): String {
    val clock = String.format(Locale.ROOT, "%02d:%02d", seconds / 60 % 60, seconds % 60)
    return if (seconds >= 3600) "${seconds / 3600}:$clock" else clock
}

internal fun WorkoutSet.resultText(): String = when {
    timed -> "$reps 秒"
    kg > 0 -> "${kg.kilos()} kg × $reps 次"
    else -> "$reps 次"
}

@Composable
internal fun RecordScreen(
    record: WorkoutRecord,
    exercises: List<Exercise>,
    model: BodyModel,
    onMove: (String) -> Unit,
    onBack: () -> Unit,
) {
    val catalog = remember(exercises) { exercises.associateBy { it.id } }
    val performed = remember(record) { record.moves.filter { it.count > 0 } }
    Column(Modifier.fillMaxSize()) {
        PageHeader("训练记录", onBack)
        LazyColumn(
            contentPadding = PaddingValues(start = 20.dp, end = 20.dp, bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            item {
                CoachCard(color = Night) {
                    Text("${record.date.year}年${record.date.label()}  ·  已保存", color = Color.White.copy(.76f), fontSize = 13.sp)
                    Text(record.title, color = Color.White, fontSize = 23.sp, fontWeight = FontWeight.Bold)
                    HorizontalDivider(color = Color.White.copy(.14f), modifier = Modifier.padding(vertical = 4.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        @Composable fun RowScope.stat(name: String, value: String) {
                            Column(Modifier.weight(1f)) {
                                Text(value, color = Color.White, fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
                                Text(name, color = Color.White.copy(.76f), fontSize = 12.sp)
                            }
                        }
                        stat("有效时长", trainingTime(record.seconds))
                        stat("完成组数", "${record.totalSets} / ${record.expectedSets}")
                        stat("总容量 kg", record.kg.kilos())
                    }
                }
                Caption("容量按已完成的重量 × 次数计算，计时组不计入。", Modifier.padding(top = 9.dp))
            }
            if (record.notes.isNotBlank()) item {
                CoachCard(color = Peach) {
                    Caption("训练笔记", color = Ember)
                    Text(record.notes, color = Ink, fontSize = 15.sp, lineHeight = 23.sp)
                }
            }
            items(performed) { move ->
                // A mid-session substitution can leave completed rows under both exercise IDs.
                val byExercise = move.sets.withIndex().filter { it.value.done }.groupBy { it.value.exerciseId }
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    byExercise.forEach { (id, rows) ->
                        val exercise = catalog[id]
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            if (exercise != null) ExercisePreview(exercise, model, 60.dp)
                            Column(Modifier.weight(1f)) {
                                Text(exercise?.name ?: id, color = Ink, fontWeight = FontWeight.Bold,
                                    maxLines = 2, overflow = TextOverflow.Ellipsis, fontSize = 17.sp)
                                val plan = if (move.target.id == id) "目标" else
                                    "原定 ${catalog[move.target.id]?.name ?: move.target.id}"
                                Caption("$plan · ${move.target.description()}")
                            }
                            if (exercise != null) LinkText("看 3D") { onMove(id) }
                        }
                        Column(Modifier.fillMaxWidth().clip(Shape16).background(Soft).padding(horizontal = 14.dp)) {
                            rows.forEachIndexed { i, (index, row) ->
                                if (i > 0) HorizontalDivider(color = DividerColor)
                                Row(Modifier.fillMaxWidth().heightIn(min = 43.dp), verticalAlignment = Alignment.CenterVertically) {
                                    Text("${index + 1} · ${row.kind}", color = Muted, fontSize = 13.sp)
                                    Text(row.resultText(), Modifier.weight(1f).padding(horizontal = 10.dp),
                                        color = Ink, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                                    row.rpe?.let { Caption("RPE $it", color = Leaf) }
                                }
                            }
                        }
                    }
                }
            }
            item { CoachButton("返回", bg = Ink, onClick = onBack) }
        }
    }
}

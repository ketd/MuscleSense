package com.musclesense.app

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun WorkoutSheet(
    title: String, close: () -> Unit, scrolling: Boolean = true, content: @Composable ColumnScope.() -> Unit,
) {
    ModalBottomSheet(
        onDismissRequest = close, containerColor = Color.White,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
    ) {
        val scroll = if (scrolling) Modifier.verticalScroll(rememberScrollState()) else Modifier
        Column(Modifier.fillMaxWidth().imePadding().then(scroll).padding(start = 20.dp, end = 20.dp, bottom = 18.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)) {
            SectionTitle(title, "取消", close)
            content()
        }
    }
}

@Composable
internal fun SetEditor(
    index: Int, move: WorkoutMove, row: WorkoutSet, paused: Boolean, close: () -> Unit,
    save: (WorkoutSet, Boolean, Boolean) -> Unit, delete: () -> Unit,
) {
    var weight by rememberSaveable { mutableStateOf(if (row.kg > 0) row.kg.kilos() else "") }
    var count by rememberSaveable { mutableStateOf(row.reps.toString()) }
    var rpe by rememberSaveable { mutableStateOf(row.rpe) }
    var kind by rememberSaveable { mutableStateOf(row.kind) }
    var reuse by rememberSaveable { mutableStateOf(false) }
    val kg = if (row.timed || weight.isBlank()) 0.0 else weight.toDoubleOrNull()
    val reps = count.toIntOrNull()
    val valid = kg != null && kg in 0.0..9999.99 && reps != null && reps in 1..9999
    val following = move.sets.drop(index + 1).any { !it.done && it.exerciseId == row.exerciseId }
    fun apply(done: Boolean) {
        if (valid) save(row.copy(kg = kg!!, reps = reps!!, rpe = rpe, kind = kind), reuse, done)
    }
    WorkoutSheet("第 ${index + 1} 组", close) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            if (!row.timed) InputBox(weight, "重量 kg（可空）", Modifier.weight(1f), KeyboardType.Decimal) { entered ->
                val value = entered.replace(',', '.')
                if (value.matches(Regex("[0-9]{0,4}(\\.[0-9]{0,2})?"))) weight = value
            }
            InputBox(count, if (row.timed) "时长（秒）" else "次数", Modifier.weight(1f), KeyboardType.Number) {
                count = it.filter(Char::isDigit).take(4)
            }
        }
        if (!valid) Caption("请填写有效的正整数次数或时长，重量可留空。", color = Ember)
        if (!row.timed) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                listOf(-2.5, -1.0, 1.0, 2.5).forEach { step ->
                    LinkText((if (step > 0) "+" else "") + step.kilos() + " kg", color = Ink) {
                        weight = ((kg ?: 0.0) + step).coerceIn(0.0, 9999.99).kilos()
                    }
                }
            }
        }
        if (following) {
            Row(Modifier.fillMaxWidth().toggleable(value = reuse, role = Role.Checkbox) { reuse = it },
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Checkbox(checked = reuse, onCheckedChange = null)
                Text(if (row.timed) "时长用于后续未完成组" else "重量和次数用于后续未完成组",
                    fontSize = 14.sp, color = Ink, modifier = Modifier.padding(vertical = 8.dp))
            }
        }
        val types = listOf(STANDARD, WARMUP, DROP)
        if (move.target.kind == SUPER) TinyTag("超级组 · 配对模式由训练计划设定")
        else Choices(types, listOf(kind)) { kind = it }
        Caption("主观用力程度 RPE · 1 最轻松，10 最费力，可不填")
        Choices(listOf("不填") + (1..10).map(Int::toString), listOf(rpe?.toString() ?: "不填")) {
            rpe = it.toIntOrNull()
        }
        if (!row.done && !paused) CoachButton("保存并完成本组", enabled = valid) { apply(true) }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            if (row.done) LinkText("撤销完成", color = Muted) {
                // If the live exercise has changed, reopen this row under the chosen replacement.
                val reopened = if (row.exerciseId == move.exerciseId) row.copy(done = false)
                    else initialMove(move.target.copy(sets = 1), emptyList(), move.exerciseId).sets.first()
                save(reopened, false, false)
            } else if (move.sets.size > 1) LinkText("删除本组", color = Muted, onClick = delete)
            CoachButton("保存修改", Modifier.weight(1f), bg = Ink, enabled = valid) { apply(false) }
        }
    }
}

@Composable
internal fun RestPicker(original: Int, close: () -> Unit, save: (Int) -> Unit) {
    var rest by rememberSaveable { mutableIntStateOf(original) }
    WorkoutSheet("组间休息", close) {
        CounterRow("休息时长", rest, 0..900, step = 5, suffix = " 秒") { rest = it }
        Choices(listOf("0", "30", "60", "90", "120", "180"), listOf(rest.toString())) { rest = it.toInt() }
        Caption("设为 0 秒可关闭计时。修改从下次完成一组时生效，仅用于本次动作。")
        CoachButton("保存") { save(rest) }
    }
}

@Composable
internal fun TrainingNotes(original: String, close: () -> Unit, save: (String) -> Unit) {
    var notes by rememberSaveable { mutableStateOf(original) }
    WorkoutSheet("训练笔记", close) {
        OutlinedTextField(notes, { notes = it.take(2000) }, Modifier.fillMaxWidth(), minLines = 4, maxLines = 8,
            shape = Shape16, placeholder = { Text("记录今天的发力感受或下次想调整的地方") })
        CoachButton("保存笔记") { save(notes.trim()) }
    }
}

@Composable
internal fun FinishSession(
    record: WorkoutRecord, close: () -> Unit, pause: () -> Unit, discard: () -> Unit, finish: () -> Unit,
) {
    WorkoutSheet("结束训练", close) {
        Text("已完成 ${record.totalSets} / ${record.expectedSets} 组", fontWeight = FontWeight.Bold, color = Ink)
        if (record.totalSets > 0) {
            if (!record.completed) Caption("还有 ${record.expectedSets - record.totalSets} 组未完成，训练记录只统计已完成的组。")
            CoachButton("保存训练记录", onClick = finish)
        } else Caption("还没有完成的组。可以先暂停，也可以返回并完成第一组。")
        CoachButton("暂停并退出", bg = Soft, fg = Ink, onClick = pause)
        LinkText("舍弃本次训练", Modifier.align(Alignment.CenterHorizontally), color = Ember, onClick = discard)
    }
}

@Composable
internal fun WorkoutPicker(
    exercises: List<Exercise>, profile: Profile, model: BodyModel, replace: WorkoutMove?, close: () -> Unit,
    pick: (String) -> Unit,
) {
    var query by rememberSaveable { mutableStateOf("") }
    val original = exercises.find { it.id == replace?.exerciseId }
    val candidates = remember(query, exercises, profile, replace) {
        exercises.matching(query, null).filter { it.id != replace?.exerciseId && profile.permits(it) }
            .sortedBy { ex -> when {
                ex.id == replace?.target?.backup -> 0
                ex.id == replace?.target?.id -> 1
                original != null && ex.primaryIds.any(original.primaryIds::contains) -> 2
                ex.region == original?.region -> 3
                else -> 4
            } }
    }
    WorkoutSheet(if (replace == null) "添加动作" else "替换动作", close, scrolling = false) {
        if (replace != null) Caption("仅替换未完成的组，保留已完成的记录。")
        InputBox(query, "搜索动作、肌肉或器械") { query = it }
        if (profile.avoid.isNotEmpty() || profile.available.isNotEmpty()) {
            Caption("已按可用器械和避开清单筛选。可在「我的」中修改偏好。", color = Ember)
        }
        if (candidates.isEmpty()) Caption("没有匹配的动作，试试其他关键词或调整训练偏好。")
        LazyColumn(Modifier.fillMaxWidth().weight(1f, fill = false)) {
            items(candidates, key = { it.id }) { exercise ->
                Row(Modifier.fillMaxWidth().clip(Shape16).clickable(role = Role.Button) { pick(exercise.id) }
                    .padding(vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(12.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    ExercisePreview(exercise, model, 58.dp)
                    Column(Modifier.weight(1f)) {
                        Text(exercise.name, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Ink)
                        Caption(exercise.muscle + " · " + exercise.equipment)
                    }
                    when {
                        exercise.id == replace?.target?.backup -> TinyTag("备用", Mist, Leaf)
                        exercise.id == replace?.target?.id -> TinyTag("原动作")
                        else -> LineIcon(Symbol.Chevron, Muted)
                    }
                }
            }
        }
    }
}

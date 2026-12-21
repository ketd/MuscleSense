package com.musclesense.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import kotlinx.coroutines.delay

private enum class Sheet { Edit, Alternate, Add, Rest, Notes, Finish, Discard }

@Composable
internal fun SessionScreen(
    store: SessionStore,
    exercises: List<Exercise>,
    model: BodyModel,
    onMove: (String) -> Unit,
    onBack: () -> Unit,
) {
    var finishedId by rememberSaveable { mutableStateOf("") }
    val record = store.active
    val context = LocalContext.current
    LaunchedEffect(record?.restUntil, record?.paused) { context.syncRestNotice(record) }
    if (record == null) {
        val finished = store.history.find { it.id == finishedId }
        if (finished != null) RecordScreen(finished, exercises, model, onMove, onBack)
        else LaunchedEffect(Unit) { onBack() }
        return
    }

    val catalog = remember(exercises) { exercises.associateBy { it.id } }
    val index = record.current
    val move = record.moves[index]
    val exercise = catalog[move.exerciseId]
    val previous = remember(move.exerciseId, store.history) { store.history.previous(move.exerciseId) }
    var sheet by rememberSaveable(record.id) { mutableStateOf<Sheet?>(null) }
    var editRow by rememberSaveable(record.id, index) { mutableIntStateOf(0) }
    val haptic = LocalHapticFeedback.current
    fun change(block: (WorkoutRecord) -> WorkoutRecord) = store.change(record.id, block)
    fun changeMove(block: (WorkoutMove) -> WorkoutMove) = change { it.updateMove(index, block) }
    fun log(row: Int) {
        change { it.log(index, row, System.currentTimeMillis()) }
        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
    }
    fun leave() {
        change { it.pause(System.currentTimeMillis()) }
        context.syncRestNotice(null)
        onBack()
    }
    var checking by rememberSaveable(record.id, index) { mutableStateOf(false) }
    if (checking) {
        BackHandler { checking=false }
        PoseCoach(move.exerciseId,exercises,model) { checking=false }
        return
    }
    BackHandler(enabled = sheet == null) { leave() }
    val clock = sessionTime(record)
    Column(Modifier.fillMaxSize()) {
        PageHeader(record.title, ::leave) {
            LinkText("结束") { sheet = Sheet.Finish }
        }
        SessionClock(record, clock) { change { it.pause(System.currentTimeMillis()) } }
        val steps = rememberLazyListState()
        LaunchedEffect(index) { steps.animateScrollToItem(index) }
        LazyRow(
            state = steps, contentPadding = PaddingValues(horizontal = 20.dp, vertical = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically,
        ) {
            itemsIndexed(record.moves) { i, step ->
                val selected = i == index
                val bg = if (selected) Ink else if (step.finished) Mist else Soft
                val fg = if (selected) Color.White else if (step.finished) Leaf else Muted
                Text("${i + 1}  ${catalog[step.exerciseId]?.name ?: step.exerciseId}",
                    Modifier.clip(CircleShape).background(bg)
                        .selectable(selected, role = Role.Tab) { change { it.copy(current = i) } }
                        .padding(horizontal = 14.dp, vertical = 11.dp),
                    color = fg, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
            }
            item { LinkText("＋ 添加动作") { sheet = Sheet.Add } }
        }
        key(index) {
            Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal = 20.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    if (exercise != null) Box(Modifier.clip(Shape16).clickable { onMove(exercise.id) }) {
                        ExercisePreview(exercise, model, 86.dp)
                    }
                    Column(Modifier.weight(1f)) {
                        Text(exercise?.name ?: move.exerciseId, fontSize = 19.sp, fontWeight = FontWeight.Bold, color = Ink)
                        exercise?.let {
                            Caption(it.muscle, Modifier.padding(top = 3.dp))
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                LineIcon(Symbol.Cube, Ember, 17.dp)
                                LinkText("3D 演示") { onMove(it.id) }
                                if (!move.finished) LinkText("换动作", color = Ink) { sheet = Sheet.Alternate }
                            }
                        } ?: LinkText("换动作") { sheet = Sheet.Alternate }
                    }
                }
                if (exercise != null) Caption(exercise.cue)
                LinkText("录制与纠正") { checking=true }
                val pair = record.partner(index)
                if (pair != null) {
                    val other = record.moves[pair]
                    TinyTag("超级组 · 交替完成${catalog[other.exerciseId]?.name ?: other.exerciseId}")
                } else if (move.sets.any { it.kind == DROP }) {
                    TinyTag("递减组 · 点每组设置重量，连续完成")
                }
                if (previous.isNotEmpty()) {
                    Text("上次  ·  " + previous.joinToString("，") { it.resultText() },
                        color = Muted, fontSize = 13.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("第 ${index + 1} 项  ·  ${move.count} / ${move.sets.size} 组",
                        Modifier.weight(1f), color = Ink, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                    LinkText("组间 ${move.rest} 秒") { sheet = Sheet.Rest }
                }
                move.sets.forEachIndexed { row, set ->
                    SetLine(row, set, row == move.nextSet, catalog[set.exerciseId]?.name?.takeIf { set.exerciseId != move.exerciseId },
                        edit = { editRow = row; sheet = Sheet.Edit })
                }
                Caption("点任意一组修改重量、次数、组型或 RPE")
                Row(verticalAlignment = Alignment.CenterVertically) {
                    if (move.sets.size < 50) LinkText("＋ 添加一组") {
                        changeMove { it.addSet(store.history) }
                    }
                    Spacer(Modifier.weight(1f))
                    LinkText("添加动作") { sheet = Sheet.Add }
                }
                HorizontalDivider(color = DividerColor)
                ArrowRow("训练笔记", record.notes.take(80), if (record.notes.isBlank()) "添加" else "编辑") {
                    sheet = Sheet.Notes
                }
                LinkText("暂停并退出", color = Muted, onClick = ::leave)
                Spacer(Modifier.height(8.dp))
            }
        }
        SessionActions(record, clock,
            resume = { change { it.resume(System.currentTimeMillis()) } },
            rest = { seconds -> change { it.adjustRest(seconds, System.currentTimeMillis()) } },
            finish = { sheet = Sheet.Finish },
            next = { change { it.copy(current = it.moves.indexOfFirst { move -> !move.finished }.coerceAtLeast(0)) } },
            log = { log(move.nextSet) })
    }
    val dismiss = { sheet = null }
    when (sheet) {
        Sheet.Edit -> {
            val row = move.sets.getOrNull(editRow)
            if (row != null) SetEditor(editRow, move, row, record.paused, dismiss,
                save = { value, applyRest, done ->
                    change { session ->
                        val updated = session.updateMove(index) { it.editSet(editRow, value, applyRest) }
                        when {
                            done -> updated.log(index, editRow, System.currentTimeMillis())
                            row.done && !value.done -> updated.copy(restUntil = 0, restOnPause = 0)
                            else -> updated
                        }
                    }
                    dismiss()
                },
                delete = {
                    changeMove { old -> old.copy(sets = old.sets.filterIndexed { i, _ -> i != editRow }) }
                    dismiss()
                })
        }
        Sheet.Rest -> RestPicker(move.rest, dismiss) { seconds ->
            changeMove { it.copy(rest = seconds) }
            dismiss()
        }
        Sheet.Notes -> TrainingNotes(record.notes, dismiss) { notes ->
            change { it.copy(notes = notes) }
            dismiss()
        }
        Sheet.Alternate, Sheet.Add -> {
            val replace = sheet == Sheet.Alternate
            val profile = remember { Planner(context.getSharedPreferences("library", 0)).profile }
            WorkoutPicker(exercises, profile, model, if (replace) move else null, dismiss) { id ->
                if (replace) changeMove { it.alternate(id, store.history) }
                else change { it.copy(moves = it.moves + initialMove(profile.move(id), store.history), current = it.moves.size) }
                dismiss()
            }
        }
        Sheet.Finish -> FinishSession(record, dismiss, pause = ::leave, discard = { sheet = Sheet.Discard }) {
            store.finish(record.id)?.let { finishedId = it.id }
            context.syncRestNotice(null)
            dismiss()
        }
        Sheet.Discard -> ConfirmPrompt("舍弃本次训练？", "已记录的 ${record.totalSets} 组和训练笔记都将丢失。", "确认舍弃", dismiss) {
            context.syncRestNotice(null)
            store.discard(record.id)
        }
        null -> Unit
    }
}

@Composable
private fun SessionClock(record: WorkoutRecord, clock: State<Long>, pause: () -> Unit) {
    val now by clock
    Row(Modifier.padding(horizontal = 20.dp), verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(trainingTime(record.elapsed(now) / 1000), color = Ink, fontSize = 20.sp, fontWeight = FontWeight.Bold)
        LinearProgressIndicator(progress = { record.totalSets.toFloat() / record.expectedSets },
            modifier = Modifier.weight(1f).height(5.dp).clip(CircleShape), color = Accent, trackColor = DividerColor)
        Caption("${record.totalSets} / ${record.expectedSets} 组")
        if (!record.paused) LinkText("暂停", onClick = pause) else TinyTag("已暂停")
    }
}

@Composable
private fun sessionTime(record: WorkoutRecord): State<Long> {
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    return produceState(System.currentTimeMillis(), record.runningSince, record.restUntil, lifecycle) {
        value = System.currentTimeMillis()
        if (!record.paused) lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            while (true) {
                value = System.currentTimeMillis()
                delay(250)
            }
        }
    }
}

@Composable
private fun SetLine(row: Int, set: WorkoutSet, next: Boolean, alternate: String?, edit: () -> Unit) {
    val bg = if (set.done) Mist else if (next) Peach else Soft
    val fg = if (set.done) Leaf else if (next) Ember else Muted
    Row(Modifier.fillMaxWidth().clip(Shape16).background(bg).clickable(role = Role.Button, onClick = edit)
        .heightIn(min = 52.dp).padding(horizontal = 12.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("${row + 1}", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = fg)
        Column(Modifier.weight(1f)) {
            if (alternate != null) Caption(alternate)
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(set.kind, fontSize = 13.sp, color = fg)
                Spacer(Modifier.width(12.dp))
                val result = if (set.kg == 0.0 && !set.timed) "— kg × ${set.reps} 次" else set.resultText()
                Text(result, fontSize = 15.sp, color = Ink, fontWeight = FontWeight.SemiBold)
            }
        }
        set.rpe?.let { Caption("RPE $it", color = fg) }
        if (set.done) Text("已完成", color = Leaf, fontSize = 13.sp)
        else LineIcon(Symbol.Chevron, fg, 17.dp)
    }
}

@Composable
private fun SessionActions(
    record: WorkoutRecord, clock: State<Long>, resume: () -> Unit, rest: (Int) -> Unit, finish: () -> Unit,
    next: () -> Unit, log: () -> Unit,
) {
    val now by clock
    val move = record.moves[record.current]
    val remaining = record.remaining(now)
    val haptic = LocalHapticFeedback.current
    LaunchedEffect(record.restUntil) {
        val delayMs = record.remaining(System.currentTimeMillis())
        if (!record.paused && delayMs > 0) {
            delay(delayMs)
            haptic.performHapticFeedback(HapticFeedbackType.LongPress)
        }
    }
    HorizontalDivider(color = DividerColor)
    Column(Modifier.padding(horizontal = 20.dp, vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        when {
            record.paused -> CoachButton("继续训练", onClick = resume)
            remaining > 0 -> Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Column(Modifier.weight(1f)) {
                    Caption("组间休息")
                    Text(trainingTime((remaining + 999) / 1000), fontSize = 24.sp, fontWeight = FontWeight.Bold,
                        color = Ink, modifier = Modifier.semantics { contentDescription = "剩余 ${(remaining + 999) / 1000} 秒" })
                }
                LinkText("＋ 15 秒", color = Ink) { rest(15) }
                CoachButton("跳过休息", Modifier.widthIn(min = 108.dp), bg = Ink) { rest(0) }
            }
            record.completed -> CoachButton("完成并保存", onClick = finish)
            move.finished -> CoachButton("继续下一项", onClick = next)
            else -> CoachButton("完成第 ${move.nextSet + 1} 组  ·  ${move.sets[move.nextSet].resultText()}", onClick = log)
        }
    }
}

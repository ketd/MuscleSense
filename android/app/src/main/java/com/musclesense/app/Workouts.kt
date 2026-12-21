package com.musclesense.app

import android.content.SharedPreferences
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.util.UUID

internal const val SUPER = "超级组"
internal const val DROP = "递减组"
internal const val STANDARD = "正式组"
internal const val WARMUP = "热身组"

internal data class WorkoutSet(
    val exerciseId: String,
    val reps: Int,
    val kg: Double,
    val kind: String,
    val done: Boolean = false,
    val rpe: Int? = null,
) {
    val timed: Boolean get() = exerciseId == "plank"
    val volume: Double get() = if (!done || timed) 0.0 else reps * kg
}

internal data class WorkoutMove(
    // The original prescription stays intact even if an exercise is switched mid-session.
    val target: PlanMove,
    val exerciseId: String,
    val sets: List<WorkoutSet>,
    val rest: Int = target.rest,
) {
    val finished: Boolean get() = sets.all { it.done }
    val nextSet: Int get() = sets.indexOfFirst { !it.done }
    val count: Int get() = sets.count { it.done }
}

internal data class WorkoutRecord(
    val id: String,
    val planId: String,
    val date: LocalDate,
    val title: String,
    val moves: List<WorkoutMove>,
    val startedAt: Long,
    val runningSince: Long? = startedAt,
    val elapsedMs: Long = 0L,
    val restUntil: Long = 0L,
    val restOnPause: Long = 0L,
    val current: Int = 0,
    val notes: String = "",
    val finishedAt: Long? = null,
) {
    val paused: Boolean get() = runningSince == null
    val totalSets: Int get() = moves.sumOf { it.count }
    val expectedSets: Int get() = moves.sumOf { it.sets.size }
    val kg: Double get() = moves.sumOf { move -> move.sets.sumOf { it.volume } }
    val seconds: Long get() = elapsed(System.currentTimeMillis()) / 1000
    val completed: Boolean get() = moves.all { it.finished }
    fun elapsed(now: Long) = elapsedMs + (runningSince?.let { (now - it).coerceAtLeast(0) } ?: 0L)
    fun remaining(now: Long) = if (paused) restOnPause else (restUntil - now).coerceAtLeast(0)

    fun pause(now: Long): WorkoutRecord = if (paused) this else copy(
        runningSince = null, elapsedMs = elapsed(now), restOnPause = remaining(now), restUntil = 0,
    )
    fun resume(now: Long): WorkoutRecord = if (!paused || finishedAt != null) this else copy(
        runningSince = now, restUntil = if (restOnPause > 0) now + restOnPause else 0, restOnPause = 0,
    )
    fun adjustRest(seconds: Int, now: Long): WorkoutRecord {
        if (paused || finishedAt != null) return this
        return copy(restUntil = if (seconds <= 0) 0 else now + remaining(now) + seconds * 1000L)
    }
    fun close(now: Long) = pause(now).copy(finishedAt = now, restOnPause = 0)

    fun updateMove(index: Int, change: (WorkoutMove) -> WorkoutMove): WorkoutRecord {
        if (index !in moves.indices || finishedAt != null) return this
        return copy(moves = moves.toMutableList().apply { set(index, change(get(index))) })
    }

    // Read pairs from left to right so a chain of three Super entries never overlaps.
    fun partner(index: Int): Int? {
        var i = 0
        while (i < moves.lastIndex) {
            if (moves[i].target.kind == SUPER) {
                if (i == index) return i + 1
                if (i + 1 == index) return i
                i += 2
            } else i++
        }
        return null
    }

    fun log(index: Int, row: Int, now: Long): WorkoutRecord {
        val move = moves.getOrNull(index) ?: return this
        val set = move.sets.getOrNull(row) ?: return this
        if (paused || set.done || finishedAt != null) return this
        val updated = updateMove(index) { it.copy(sets = it.sets.toMutableList().apply {
            set(row, set.copy(done = true))
        }) }
        val next = updated.moves[index]
        val pair = partner(index)
        val paired = pair != null && !updated.moves[pair].finished
        val nextIndex = when {
            paired -> pair!!
            !next.finished -> index
            else -> (1..moves.size).asSequence().map { (index + it) % moves.size }
                .firstOrNull { !updated.moves[it].finished } ?: index
        }
        val runThrough = (paired && pair!! > index) ||
            (nextIndex == index && !next.finished && next.sets[next.nextSet].kind == DROP)
        val rest = if (updated.completed || runThrough) 0 else move.rest
        return updated.copy(current = nextIndex, restUntil = if (rest > 0) now + rest * 1000L else 0)
    }
}

internal fun List<WorkoutRecord>.previous(exerciseId: String): List<WorkoutSet> = asSequence()
    .map { r -> r.moves.flatMap { it.sets }.filter { it.done && it.exerciseId == exerciseId } }
    .firstOrNull { it.isNotEmpty() }.orEmpty()

internal fun initialMove(
    move: PlanMove,
    history: List<WorkoutRecord>,
    exercise: String = move.id,
): WorkoutMove {
    val last = history.previous(exercise)
    val timed = exercise == "plank"
    val replacing = exercise != move.id
    val rows = List(move.sets.coerceAtLeast(1)) { i ->
        val recent = last.getOrNull(i) ?: last.lastOrNull()
        val weight = when {
            timed -> 0.0
            !replacing && move.kg > 0 -> move.kg
            else -> recent?.kg ?: 0.0
        }
        val count = when {
            !replacing -> move.reps
            recent != null -> recent.reps
            timed -> 30
            move.id == "plank" -> 10
            else -> move.reps
        }
        WorkoutSet(exercise, count, weight, move.kind)
    }
    return WorkoutMove(move, exercise, rows)
}

internal fun WorkoutMove.alternate(id: String, history: List<WorkoutRecord>): WorkoutMove {
    val replacements = initialMove(target.copy(sets = sets.size), history, id)
    return copy(exerciseId = id, sets = sets.mapIndexed { i, set ->
        if (set.done) set else replacements.sets[i].copy(kind = set.kind)
    })
}

internal fun WorkoutMove.addSet(history: List<WorkoutRecord>): WorkoutMove {
    val last = sets.lastOrNull { it.exerciseId == exerciseId }
        ?: initialMove(target.copy(sets = 1), history, exerciseId).sets.first()
    return copy(sets = sets + last.copy(done = false, rpe = null))
}

internal fun WorkoutMove.editSet(row: Int, value: WorkoutSet, propagate: Boolean): WorkoutMove {
    val before = sets.getOrNull(row) ?: return this
    val undoReplacement = before.done && !value.done && value.exerciseId == exerciseId
    if (!undoReplacement && value.exerciseId != before.exerciseId) return this
    return copy(sets = sets.mapIndexed { index, old ->
        when {
            index == row -> value
            propagate && index > row && !old.done && old.exerciseId == value.exerciseId ->
                old.copy(kg = value.kg, reps = value.reps)
            else -> old
        }
    })
}

/**
 * One entry per finished record. Moving a session to history edits both preference
 * keys in one transaction and never serializes the entire training log per keystroke.
 */
internal class SessionStore(private val prefs: SharedPreferences) {
    private companion object {
        const val CURRENT = "workout.v1.active"
        const val FINISHED = "workout.v1.finished."
    }

    private val saved = prefs.getString(CURRENT, null)
    var active by mutableStateOf(saved?.let { runCatching { readWorkout(it) }.getOrNull() })
        private set
    val restoreFailed = saved != null && active == null
    var history by mutableStateOf(
        prefs.all.entries.asSequence().filter { it.key.startsWith(FINISHED) }
            .mapNotNull { runCatching { readWorkout(it.value as String) }.getOrNull() }
            .sortedByDescending { it.finishedAt }.toList()
    )
        private set

    fun start(date: LocalDate, planId: String, title: String, moves: List<PlanMove>) {
        if (active != null || restoreFailed || moves.isEmpty()) return
        save(WorkoutRecord(UUID.randomUUID().toString(), planId, date, title,
            moves.map { initialMove(it, history) }, System.currentTimeMillis()))
    }

    private fun save(record: WorkoutRecord) {
        prefs.edit().putString(CURRENT, record.json().toString()).apply()
        active = record
    }

    fun change(id: String, update: (WorkoutRecord) -> WorkoutRecord) {
        val before = active?.takeIf { it.id == id } ?: return
        val after = update(before)
        if (after != before && after.id == id && after.finishedAt == null) save(after)
    }

    fun discard(id: String) {
        if (active?.id != id) return
        prefs.edit().remove(CURRENT).apply()
        active = null
    }

    fun finish(id: String): WorkoutRecord? {
        val session = active?.takeIf { it.id == id && it.totalSets > 0 } ?: return null
        val record = session.close(System.currentTimeMillis())
        prefs.edit().remove(CURRENT).putString(FINISHED + id, record.json().toString()).apply()
        history = listOf(record) + history
        active = null
        return record
    }
}

private fun WorkoutRecord.json() = JSONObject().apply {
    put("id", id); put("plan", planId); put("date", date.toString()); put("title", title)
    put("start", startedAt); put("clock", runningSince); put("elapsed", elapsedMs)
    put("rest", restUntil); put("remaining", restOnPause); put("current", current)
    put("notes", notes); put("end", finishedAt)
    put("moves", JSONArray().apply {
        for (m in moves) put(JSONObject().apply {
            val p = m.target
            put("id", p.id); put("kind", p.kind); put("sets", p.sets); put("reps", p.reps)
            put("kg", p.kg); put("rest", p.rest); put("backup", p.backup)
            put("actual", m.exerciseId); put("seconds", m.rest)
            put("rows", JSONArray().apply {
                for (row in m.sets) put(JSONObject().apply {
                    put("id", row.exerciseId); put("kind", row.kind); put("done", row.done)
                    put("reps", row.reps); put("kg", row.kg); put("rpe", row.rpe)
                })
            })
        })
    })
}

private fun JSONArray.objects() = List(length()) { getJSONObject(it) }

internal fun readWorkout(json: String): WorkoutRecord {
    val data = JSONObject(json)
    val entries = data.getJSONArray("moves").objects().map { m ->
        val intended = PlanMove(
            id = m.getString("id"), sets = m.getInt("sets"), reps = m.getInt("reps"),
            kg = m.getDouble("kg"), rest = m.getInt("rest"), kind = m.getString("kind"),
            backup = m.optString("backup"),
        )
        val rows = m.getJSONArray("rows").objects().map { r ->
            WorkoutSet(
                r.getString("id"), r.getInt("reps"), r.getDouble("kg"), r.getString("kind"),
                r.getBoolean("done"), r.optInt("rpe").takeIf { it in 1..10 },
            )
        }
        require(rows.isNotEmpty())
        WorkoutMove(intended, m.getString("actual"), rows, m.getInt("seconds"))
    }
    require(entries.isNotEmpty())
    return WorkoutRecord(
        id = data.getString("id"), planId = data.getString("plan"), date = LocalDate.parse(data.getString("date")),
        title = data.getString("title"), moves = entries, startedAt = data.getLong("start"),
        runningSince = if (data.isNull("clock")) null else data.getLong("clock"),
        elapsedMs = data.getLong("elapsed"), restUntil = data.optLong("rest"),
        restOnPause = data.optLong("remaining"), current = data.getInt("current").coerceIn(entries.indices),
        notes = data.optString("notes"), finishedAt = if (data.isNull("end")) null else data.getLong("end")
    )
}

package com.musclesense.app

import java.io.Serializable
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.util.UUID

internal data class PlanMove(
    val id: String,
    val sets: Int = 3,
    val reps: Int = 10,
    val kg: Double = 0.0,
    val rest: Int = 90,
    val kind: String = "正式组",
    val backup: String = "",
) : Serializable

internal data class Routine(
    val name: String,
    val moves: List<PlanMove> = emptyList(),
    val rest: Boolean = false,
    val skipped: Boolean = false,
) : Serializable {
    val train get() = !rest && !skipped && moves.isNotEmpty()
    val totalSets get() = moves.sumOf { it.sets }
    companion object { val Rest = Routine("休息日", rest = true) }
}

internal data class Profile(
    val age: String = "", val gender: String = "未设置", val height: String = "", val weight: String = "",
    val goal: String = "增肌", val level: String = "入门", val minutes: Int = 60,
    val site: String = "健身房", val available: List<String> = emptyList(),
    val focus: List<String> = emptyList(), val avoid: List<String> = emptyList(),
    val weekdays: List<Int> = listOf(1,3,5),
    val birthDate: String = "", val goalWeight: String = "", val goalFat: String = "",
    val activity: String = "",
) : Serializable {
    fun permits(e: Exercise) = e.id !in avoid &&
        (available.isEmpty() || e.equipmentNames.all { it == "徒手" || it in available })
    fun pickerPool(catalog: List<Exercise>, excluding: String, avoiding: Boolean) =
        catalog.filter { it.id != excluding && (avoiding || permits(it)) }

    fun move(id: String) = PlanMove(id, if (level == "入门") 2 else 3, if (id == "plank") 30 else 10)
}

internal enum class Rhythm(val title: String) { Roll("滚动循环"), Week("每周固定"), Exact("按日序") }

internal data class SplitDay(val name: String, val regions: List<String>, val a: List<String>, val b: List<String>)
internal data class SplitTemplate(val id: String, val name: String, val summary: String, val days: List<SplitDay>) {
    fun prepare(profile: Profile, exercises: List<Exercise>, minutes: Int): List<PlanDay> {
        val count = when (minutes) { 30 -> 3; 45 -> 4; else -> 5 }
        val catalog = exercises.associateBy { it.id }
        val eligible = exercises.filter(profile::permits)
        fun fill(ids: List<String>): List<PlanMove> {
            val chosen = mutableListOf<String>()
            val ordered = ids.sortedByDescending { catalog[it]?.region in profile.focus }
            val reserved = ordered.take(count).filter { catalog[it]?.let(profile::permits) == true }
            // Never silently replace a missing lift with one targeting unrelated muscles.
            for (id in ordered.take(count)) {
                val original = catalog[id] ?: continue
                val match = original.takeIf { it.id !in chosen && profile.permits(it) }
                    ?: eligible.filter { it.id !in chosen && it.id !in reserved &&
                        it.primaryIds.any(original.primaryIds::contains) }
                        .maxByOrNull { it.primaryIds.count(original.primaryIds::contains) * 2 +
                            if (it.region == original.region) 1 else 0 }
                if (match != null) chosen += match.id
                if (chosen.size == count) break
            }
            return chosen.map { profile.move(it) }
        }
        return days.map { PlanDay(it.name, fill(it.a), fill(it.b)) }
    }
}

internal data class PlanDay(
    val name: String,
    val a: List<PlanMove> = emptyList(),
    val b: List<PlanMove> = emptyList(),
    val rest: Boolean = false,
) : Serializable

internal enum class Adjustment { Set, Swap, Delay }
internal data class Change(
    val operation: Adjustment, val from: LocalDate, val to: LocalDate = from,
    val value: Routine? = null, val protected: Set<LocalDate> = emptySet(),
) : Serializable

internal data class TrainingPlan(
    val id: String = UUID.randomUUID().toString(),
    val name: String,
    val split: String,
    val goal: String,
    val start: LocalDate,
    val days: List<PlanDay>,
    val rhythm: Rhythm = Rhythm.Roll,
    val trainDays: Int = 3,
    val restDays: Int = 1,
    val weekdays: List<Int> = listOf(1,3,5),
    val alternate: Boolean = false,
    val minutes: Int = 60,
    val weeks: Int = 8,
    val changes: List<Change> = emptyList(),
    // Pinned snapshots survive template edits, even if a different week pattern is selected.
    val pinned: Map<LocalDate, Routine> = emptyMap(),
) : Serializable {
    val end: LocalDate? get() {
        if (weeks == 0) return null
        var last = start.plusWeeks(weeks.toLong()).minusDays(1)
        for (change in changes) if (change.operation == Adjustment.Delay && change.from <= last) {
            last = last.plusDays(1)
            while (last in change.protected) last = last.plusDays(1)
        }
        return last
    }

    fun entry(day: LocalDate): Routine? {
        pinned[day]?.let { return it }
        var source = day
        for (change in changes.asReversed()) {
            if (source in change.protected) continue
            when (change.operation) {
                Adjustment.Set -> if (source == change.from) return change.value
                Adjustment.Swap -> source = when (source) {
                    change.from -> change.to
                    change.to -> change.from
                    else -> source
                }
                Adjustment.Delay -> if (source >= change.from) {
                    if (source == change.from) return Routine.Rest
                    do { source = source.minusDays(1) } while (source in change.protected && source >= change.from)
                    if (source < change.from) return Routine.Rest
                }
            }
        }
        val offset = ChronoUnit.DAYS.between(start, source)
        if (offset < 0 || weeks > 0 && offset >= weeks * 7L || days.isEmpty()) return null
        val lineup = if (rhythm == Rhythm.Exact) days else days.filterNot { it.rest }
        if (lineup.isEmpty()) return null
        val slot = when (rhythm) {
            Rhythm.Exact -> offset
            Rhythm.Roll -> {
                val period = trainDays + restDays
                if (period <= 0 || offset % period >= trainDays) return Routine.Rest
                offset / period * trainDays + offset % period
            }
            Rhythm.Week -> {
                if (source.dayOfWeek.value !in weekdays) return Routine.Rest
                offset / 7 * weekdays.size + (0 until offset % 7).count { start.plusDays(it).dayOfWeek.value in weekdays }
            }
        }
        val item = lineup[(slot % lineup.size).toInt()]
        if (item.rest) return Routine.Rest
        val variant = alternate && slot / lineup.size % 2 == 1L
        val suffix = if (!alternate) "" else if (variant) " B" else " A"
        return Routine(item.name + suffix, if (variant) item.b else item.a)
    }

    fun adjusted(change: Change, locks: Set<LocalDate>): TrainingPlan {
        if (change.from in locks || change.to in locks) return this
        if (entry(change.from) == null || entry(change.to) == null) return this
        if (change.operation == Adjustment.Swap && change.from == change.to) return this
        return copy(changes = changes + change.copy(protected = if (change.operation == Adjustment.Delay) locks else emptySet()))
    }

    fun changesSchedule(previous: TrainingPlan) = start != previous.start || weeks != previous.weeks ||
        rhythm != previous.rhythm || days != previous.days || weekdays != previous.weekdays ||
        trainDays != previous.trainDays || restDays != previous.restDays || alternate != previous.alternate

    fun preserve(previous: TrainingPlan, locks: Set<LocalDate>): TrainingPlan {
        if (!changesSchedule(previous)) return this
        return copy(pinned = locks.mapNotNull { date -> previous.entry(date)?.let { date to it } }.toMap())
    }

    fun undo(locks: Set<LocalDate>): TrainingPlan {
        if (changes.isEmpty()) return this
        val proposal = copy(changes = changes.dropLast(1))
        // Do not restore a moved workout twice after one end of a swap was completed.
        return if (locks.any { proposal.entry(it) != entry(it) }) this else proposal
    }

    fun duplicate() = copy(id = UUID.randomUUID().toString(), name = name.take(23) + " 副本",
        start = LocalDate.now(), changes = emptyList(), pinned = emptyMap())

    fun problem(): String? = when {
        name.isBlank() -> "写一个计划名称"
        rhythm == Rhythm.Week && weekdays.isEmpty() -> "请选择每周的训练日"
        days.none { !it.rest } -> "至少添加一个训练日"
        days.any { !it.rest && it.name.isBlank() } -> "请为每个训练日命名"
        days.any { !it.rest && (it.a.isEmpty() || alternate && it.b.isEmpty()) } ->
            "部分训练日缺少可用动作，请补充动作或检查器械及避开清单"
        else -> null
    }
}

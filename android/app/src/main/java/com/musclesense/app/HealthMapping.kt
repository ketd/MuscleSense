package com.musclesense.app

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import kotlin.math.round

/** Compare individual readings, including those already imported as part of a longer report. */
internal data class HealthPoint(
    val time: Instant, val zone: ZoneOffset?, val origin: String,
    val metric: String, val value: Double
)

private data class HealthKey(val date: LocalDate, val field: String, val rounded: Double)

private fun healthValue(n: Double): Double = round(n * 1_000_000) / 1_000_000

internal fun healthPreview(
    points: List<HealthPoint>, previous: List<BodyRecord>, metrics: List<BodyMetric>,
    today: LocalDate, zone: ZoneId = ZoneId.systemDefault()
): BodyPreview {
    val seen = hashSetOf<HealthKey>()
    for (row in previous) for ((k, v) in row.values) seen += HealthKey(row.date, k, healthValue(v))
    val rows = mutableListOf<BodyRecord>()
    val fields = metrics.associateBy { it.id }
    var invalid = 0
    var duplicates = 0
    for ((_, samples) in points.sortedByDescending { it.time }.groupBy { Triple(it.time,it.origin,it.zone) }) {
        val first = samples.first()
        val timestamp = first.time.atZone(first.zone ?: zone)
        val date = timestamp.toLocalDate()
        val source = ("Health Connect · " + first.origin).take(100)
        val note = timestamp.format(DateTimeFormatter.ofPattern("HH:mm:ss XXX"))
        val values = linkedMapOf<String,Double>()
        fun flush() {
            if (values.isNotEmpty()) {
                rows.add(BodyRecord(date=date,source=source,note=note,values=values.toMap()))
                values.clear()
            }
        }
        for (sample in samples) {
            val value = healthValue(sample.value)
            val metric = fields[sample.metric]
            if (date>today || !value.isFinite() || metric==null ||
                (metric.min!=null && value<metric.min) || (metric.max!=null && value>metric.max)) {
                invalid++
                continue
            }
            if (!seen.add(HealthKey(date,sample.metric,value))) { duplicates++; continue }
            if (sample.metric in values) flush()
            values[sample.metric]=value
        }
        flush()
    }
    val issues = buildList {
        if (duplicates>0) add("跳过 $duplicates 项同日相同读数")
        if (invalid>0) add("跳过 $invalid 项日期或数值异常的读数")
        if (rows.size>500) add("本次仅显示最近 500 条，导入后可再次读取")
    }
    return BodyPreview(rows.take(500),issues,duplicates+invalid)
}

internal data class HealthWorkout(
    val key: String, val start: Instant, val end: Instant, val activeSeconds: Long
)

internal fun WorkoutRecord.healthWorkout(now: Long): HealthWorkout? {
    val end = finishedAt ?: return null
    if (totalSets<=0 || runningSince!=null || startedAt>=end || end>now ||
        elapsedMs !in 1000..(end-startedAt)) return null
    return HealthWorkout("musclesense.workout.$id", Instant.ofEpochMilli(startedAt),
        Instant.ofEpochMilli(end), elapsedMs / 1_000)
}

internal fun healthDuration(seconds: Long) =
    "${seconds/60} 分 ${seconds%60} 秒"

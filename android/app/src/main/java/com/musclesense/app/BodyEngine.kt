package com.musclesense.app

import java.io.Serializable
import java.math.BigDecimal
import java.math.RoundingMode
import java.text.Normalizer
import java.time.LocalDate
import java.util.Locale
import java.util.UUID

/** Units and input limits, not clinical reference ranges. */
internal data class BodyMetric(
    val id: String, val name: String, val unit: String, val group: String,
    val aliases: List<String> = emptyList(), val min: Double? = null, val max: Double? = null,
) : Serializable

internal data class BodyExtra(val name: String, val value: Double, val unit: String) : Serializable

/** Reproduce estimates even when preferences change later. */
internal data class BodySnapshot(
    val height: Double?, val gender: String, val age: Int?, val activity: Double?,
) : Serializable

internal data class BodyRecord(
    val id: String = UUID.randomUUID().toString(),
    val date: LocalDate = LocalDate.now(),
    val source: String = "",
    val note: String = "",
    val values: Map<String, Double> = emptyMap(),
    val extras: List<BodyExtra> = emptyList(),
    val snapshot: BodySnapshot? = null,
) : Serializable

internal data class BodyPreview(
    val records: List<BodyRecord> = emptyList(),
    val issues: List<String> = emptyList(),
    val skipped: Int = 0,
) : Serializable

internal fun bodyNumber(value: Double): String {
    if (!value.isFinite()) return "—"
    val decimal = BigDecimal.valueOf(value)
    val rounded = decimal.setScale(3, RoundingMode.HALF_UP)
    return (if (rounded.signum() == 0) decimal else rounded).stripTrailingZeros().toPlainString()
}

/** Keep estimates separate from reported measurements. */
internal fun bodyDerived(
    record: BodyRecord,
    height: Double? = null, gender: String = "", age: Int? = null, activity: Double? = null,
): Map<String, Double> {
    val measured = record.values
    val inputs = record.snapshot ?: BodySnapshot(height, gender, age, activity)
    val derived = linkedMapOf<String, Double>()
    fun estimate(id: String, value: Double) {
        if (id !in measured && value.isFinite() && value >= 0) derived[id] = value
    }
    val cm = (measured["height"] ?: inputs.height)?.takeIf { it.isFinite() && it > 0.0 }
    val kg = measured["weight"]?.takeIf { it > 0.0 }
    measured["waist"]?.let { waist ->
        if (cm != null) estimate("whtr", waist / cm)
        measured["hip"]?.takeIf { it > 0 }?.let { estimate("whr", waist / it) }
    }
    if (kg != null) {
        val fat = measured["fatMass"] ?: measured["fatPct"]?.takeIf { it in 0.0..100.0 }?.let { kg * it / 100 }
        if (fat != null && fat in 0.0..kg) {
            estimate("fatMass", fat)
            estimate("ffm", kg - fat)
        }
        if (cm != null) {
            estimate("bmi", kg * 10_000 / (cm * cm))
            val years = inputs.age
            val offset = when (inputs.gender) { "男" -> 5; "女" -> -161; else -> null }
            if (offset != null && years != null && years in 19..78) {
                // Mifflin–St Jeor estimates resting, not basal, energy expenditure.
                val resting = 10 * kg + 6.25 * cm - 5 * years + offset
                if (resting > 0) estimate("rmr", resting)
            }
        }
    }
    val activityLevel = inputs.activity
    val resting = measured["rmr"] ?: derived["rmr"]
    if (resting != null && resting > 0 && activityLevel != null && activityLevel in 1.0..3.0) {
        estimate("tdee", resting * activityLevel)
    }
    return derived
}

internal const val MAX_BODY_REPORTS = 500
internal const val MAX_BODY_FILE = 5 * 1024 * 1024
internal val firstBodyDate: LocalDate = LocalDate.of(1900, 1, 1)

internal fun String.bodyKey(): String = Normalizer.normalize(trim(), Normalizer.Form.NFKC)
    .lowercase(Locale.ROOT).filterNot { it.isWhitespace() || it == '_' }

private fun String.invalidExtraLabel(limit: Int) =
    length > limit || any { it.isISOControl() || it in "[]［］," }

internal fun BodyRecord.problem(
    metrics: Map<String, BodyMetric>, today: LocalDate = LocalDate.now(),
): String? {
    if (runCatching { UUID.fromString(id).toString() }.getOrNull() != id) return "记录标识无效"
    if (date < firstBodyDate || date > today) return "测量日期应在 1900 年至今天之间"
    if (source.length > 100 || note.length > 500) return "来源最多 100 字，备注最多 500 字"
    if ((source + note).any { it.isISOControl() && it !in "\n\r\t" }) return "来源或备注含无效字符"
    if (values.isEmpty() && extras.isEmpty()) return "请至少填写一项测量值"
    for ((key, number) in values) {
        val m = metrics[key] ?: return "未识别的指标 $key"
        if (!number.isFinite() || m.min != null && number < m.min || m.max != null && number > m.max)
            return "请检查${m.name}的数值和单位（${m.unit}）"
    }
    if (extras.size > 60) return "单份报告最多可添加 60 个自定义指标"
    val seen = hashSetOf<String>()
    for (item in extras) {
        if (item.name.isBlank() || item.name.invalidExtraLabel(40) || item.unit.invalidExtraLabel(20))
            return "请填写指标名称，名称和单位最多 40 和 20 字，不能包含英文逗号或方括号"
        if (!item.value.isFinite() || item.value !in -1.0e12..1.0e12) return "请检查${item.name}的数值"
        if (!seen.add(item.name.bodyKey())) return "自定义指标「${item.name}」重复"
    }
    return null
}

/** Same date + identical measurements. Different tests on one day stay separate. */
internal data class BodyFingerprint(
    val date: LocalDate,
    val values: Map<String, Double>,
    val extras: Map<Pair<String, String>, Double>,
)

internal fun BodyRecord.fingerprint() = BodyFingerprint(
    date, values.mapValues { (_, v) -> if (v == 0.0) 0.0 else v },
    extras.associate { (it.name.bodyKey() to it.unit.trim()) to (if (it.value == 0.0) 0.0 else it.value) },
)

internal fun BodyRecord.cleaned() = copy(
    source = source.trim(), note = note.trim(), values = values.toMap(),
    extras = extras.map { it.copy(name = it.name.trim(), unit = it.unit.trim()) },
)


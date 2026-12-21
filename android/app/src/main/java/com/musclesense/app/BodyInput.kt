package com.musclesense.app

import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.math.BigDecimal
import java.math.MathContext
import java.nio.ByteBuffer
import java.nio.charset.CharacterCodingException
import java.nio.charset.Charset
import java.text.Normalizer
import java.time.LocalDate

internal class BodyFormat(message: String) : Exception(message)
internal fun badBody(message: String): Nothing = throw BodyFormat(message)
internal fun InputStream.bodyBytes(limit: Int = MAX_BODY_FILE): ByteArray {
    val result = ByteArrayOutputStream()
    val buffer = ByteArray(16 * 1024)
    while (true) {
        val n = read(buffer)
        if (n == -1) return result.toByteArray()
        if (n == 0 || n > limit - result.size()) badBody("文件超过 5 MiB，或解压后内容过大")
        result.write(buffer, 0, n)
    }
}

internal fun decodeBodyText(bytes: ByteArray): String {
    fun decode(cs: Charset) = try {
        cs.newDecoder().decode(ByteBuffer.wrap(bytes)).toString().removePrefix("\uFEFF")
    } catch (_: CharacterCodingException) { null }
    val signature = bytes.take(2).map { it.toInt() and 0xff }
    val value = when (signature) {
        listOf(0xff, 0xfe), listOf(0xfe, 0xff) -> decode(Charsets.UTF_16)
        listOf(0xd0, 0xcf) -> badBody("请将旧版或加密工作簿另存为无密码 XLSX 或 CSV")
        listOf(0x25, 0x50), listOf(0x89, 0x50), listOf(0xff, 0xd8) -> badBody("PDF 和图片请作为附件，数值需手动填写或导入表格")
        else -> decode(Charsets.UTF_8) ?: decode(Charset.forName("GB18030"))
    } ?: badBody("无法识别文本编码，请另存为 UTF-8 CSV")
    if (value.contains('\u0000')) badBody("请导入 CSV、TSV、纯文本或 XLSX")
    return value
}

internal const val MAX_BODY_COLS = 256
internal const val MAX_BODY_ROWS = MAX_BODY_REPORTS + 1
internal const val MAX_BODY_CELL = 4096

/** CSV quoted fields including escaped quotes and embedded line breaks. */
internal fun bodyTable(raw: String): List<List<String>> {
    val text = raw.removePrefix("\uFEFF").trimStart('\n', '\r')
    if (text.length > MAX_BODY_FILE || text.toByteArray().size > MAX_BODY_FILE) badBody("文件超过 5 MiB")
    val delimiter = text.lineSequence().take(25).firstNotNullOfOrNull { line ->
        listOf('\t', ',', ';', '，').firstOrNull { it in line }
    } ?: return bodyPairs(text)
    val rows = mutableListOf<List<String>>()
    val row = mutableListOf<String>()
    val field = StringBuilder()
    var quoted = false
    var afterQuote = false
    fun finishField() {
        if (row.size >= MAX_BODY_COLS) badBody("表格最多支持 $MAX_BODY_COLS 列")
        row += field.toString().trim()
        field.setLength(0)
        afterQuote = false
    }
    fun finishRow() {
        finishField()
        if (row.any { it.isNotEmpty() }) {
            if (rows.size >= MAX_BODY_ROWS) badBody("请分批导入，每批最多 500 条")
            rows += row.toList()
        }
        row.clear()
    }
    var i = 0
    while (i < text.length) {
        val c = text[i++]
        when {
            quoted -> if (c != '"') field.append(c)
            else if (text.getOrNull(i) == '"') { field.append('"'); i++ }
            else { quoted = false; afterQuote = true }
            c == delimiter -> finishField()
            c == '\n' || c == '\r' -> {
                if (c == '\r' && text.getOrNull(i) == '\n') i++
                finishRow()
            }
            afterQuote && c.isWhitespace() -> Unit
            afterQuote -> badBody("第 ${rows.size + 1} 行引号后有多余字符")
            c == '"' && field.isBlank() -> { quoted = true; field.setLength(0) }
            c == '"' -> badBody("第 ${rows.size + 1} 行引号未转义")
            else -> field.append(c)
        }
        if (field.length > MAX_BODY_CELL) badBody("单个单元格文字过长")
    }
    if (quoted) badBody("表格引号未闭合")
    if (row.isNotEmpty() || field.isNotEmpty() || afterQuote) finishRow()
    return rows
}

private fun bodyPairs(text: String): List<List<String>> {
    val rows = mutableListOf<List<String>>()
    val splitBeforeNumber = Regex("\\s+(?=[+−-]?[.0-9０-９])")
    val verticalHeader = Regex("(?i)^(项目|指标|名称|item|metric|name)\\s+(结果|数值|值|value|result)(?:\\s+(单位|unit))?$")
    for (raw in text.lineSequence()) {
        val line = raw.trim()
        if (line.isEmpty()) continue
        if (line.length > MAX_BODY_CELL) badBody("单行过长，请使用 CSV 或 TSV")
        if (rows.size >= MAX_BODY_ROWS) badBody("请分批导入，每批最多 500 条")
        val header = verticalHeader.matchEntire(line)
        val colon = line.indexOfAny(charArrayOf(':', '：'))
        val space = splitBeforeNumber.find(line)?.range?.first
        val index = if (colon > 0 && (space == null || colon < space)) colon else space ?: -1
        rows += when {
            header != null -> header.groupValues.drop(1)
            index > 0 -> listOf(line.take(index).trim(), line.drop(index + 1).trim())
            else -> listOf(line)
        }
    }
    return rows
}

private fun plain(text: String): String = Normalizer.normalize(text, Normalizer.Form.NFKC)
    .replace('−', '-').trim()

private val reportDate = Regex("""^([0-9]{4})[-/.年]([0-9]{1,2})[-/.月]([0-9]{1,2})日?(?:[ T][0-9]{1,2}:[0-9]{2}(?::[0-9]{2}(?:\.[0-9]+)?)?(?:Z|[-+]\d\d:?\d\d)?)?$""")
private val packedDate = Regex("""^([0-9]{4})([0-9]{2})([0-9]{2})$""")
internal fun parseBodyDate(raw: String): LocalDate {
    val value = plain(raw)
    val result = reportDate.matchEntire(value) ?: packedDate.matchEntire(value)
    val d = result?.groupValues
    if (d != null) {
        runCatching { LocalDate.of(d[1].toInt(), d[2].toInt(), d[3].toInt()) }.getOrNull()?.let { return it }
    }
    badBody("日期无效，请填写年-月-日")
}

private fun unitKey(raw: String): String {
    val key = raw.bodyKey().replace("^2", "2").replace('⁄','/').replace("µ","μ")
    return when (key) {
        "千克", "公斤" -> "kg"
        "克" -> "g"
        "磅", "lbs" -> "lb"
        "米" -> "m"
        "英寸", "inch", "inches" -> "in"
        "厘米", "公分" -> "cm"
        "毫米" -> "mm"
        "升" -> "l"
        "毫升" -> "ml"
        "平方厘米" -> "cm2"
        "平方毫米" -> "mm2"
        "deg", "度", "degrees" -> "°"
        "千卡", "大卡", "千卡/天", "千卡/日", "kcal", "kcal/d", "kcal/日", "kcal/day" -> "kcal/天"
        "千焦", "千焦/天", "kj", "kj/日", "kj/day", "kj/d" -> "kj/天"
        "次/分", "次/分钟", "beats/min" -> "bpm"
        "毫米汞柱" -> "mmhg"
        "umol/l" -> "μmol/l"
        "ratio", "1" -> "比值"
        "level" -> "级"
        else -> key
    }
}

internal data class BodyColumn(
    val id: String, val metric: BodyMetric? = null,
    val headerUnit: String = "", val custom: String? = null,
) {
    val isMeasure get() = metric != null || custom != null
}

private val numeric = Regex("""^([+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[Ee][+-]?[0-9]+)?)\s*(.*)$""")

internal fun BodyColumn.value(raw: String, separateUnit: String): Double {
    val label = metric?.name ?: custom ?: badBody("请检查指标名称")
    if (raw.length > 128) badBody("$label 结果过长")
    val match = numeric.matchEntire(plain(raw)) ?: badBody("$label 需要明确数值，暂不支持公式或范围")
    val number = match.groupValues[1].toBigDecimalOrNull() ?: badBody("$label 数值无效")
    if (number.scale() !in -320..320 || !number.toDouble().isFinite()) badBody("$label 数值无效")
    val supplied = listOf(headerUnit, separateUnit, match.groupValues[2]).filter { it.isNotBlank() }
    if (custom != null) {
        if (supplied.any { plain(it) != plain(headerUnit) }) badBody("$label 的自定义单位不一致")
        return number.toDouble()
    }
    val actualUnits = supplied.map(::unitKey).distinct()
    if (actualUnits.size > 1) badBody("$label 单位冲突")
    val expected = unitKey(metric!!.unit)
    val source = actualUnits.firstOrNull() ?: expected
    val converted = if (source == expected) number else when ("$source>$expected") {
        "g>kg", "ml>l" -> number.movePointLeft(3)
        "m>cm" -> number.movePointRight(2)
        "mm>cm" -> number.movePointLeft(1)
        "mm2>cm2" -> number.movePointLeft(2)
        "g/dl>g/l" -> number.movePointRight(1)
        "in>cm" -> number * BigDecimal("2.54")
        "lb>kg" -> number * BigDecimal("0.45359237")
        "斤>kg" -> number * BigDecimal("0.5")
        "kj/天>kcal/天" -> number.divide(BigDecimal("4.184"), MathContext.DECIMAL128)
        else -> badBody("$label 单位不匹配，请使用 ${metric.unit}")
    }
    val value = converted.toDouble()
    if (!value.isFinite() || value == 0.0 && converted.signum() != 0 ||
        metric.min?.let { value < it } == true || metric.max?.let { value > it } == true)
        badBody("$label 数值超出录入范围，请核对单位 ${metric.unit}")
    return value
}

private val formulaHeads = setOf('=', '+', '-', '@', '\'')
internal fun restoreBodyText(text: String): String =
    if (text.length > 1 && text.first() == '\'' && text[1] in formulaHeads) text.drop(1) else text

private fun protect(text: String) =
    if (text.firstOrNull() in formulaHeads) "'$text" else text

/** Portable, locale-independent, BOM-prefixed CSV. Never include personal preferences or attachments. */
internal fun exportBody(records: List<BodyRecord>, metrics: List<BodyMetric>): ByteArray {
    val selected = if (records.isEmpty()) metrics else metrics.filter { m -> records.any { m.id in it.values } }
    val extras = records.flatMap { it.extras }.map { it.name to it.unit }.distinct()
    val csv = StringBuilder("\uFEFF")
    fun row(fields: List<String>) {
        csv.append(fields.joinToString(",") { "\"" + it.replace("\"", "\"\"") + "\"" }).append("\r\n")
    }
    fun number(d: Double) = BigDecimal.valueOf(d).stripTrailingZeros().toPlainString()
    row(listOf("date", "source", "note") + selected.map { "${it.id}[${it.unit}]" } +
        extras.map { "自定义:${it.first}[${it.second}]" })
    for (record in records) {
        val custom = record.extras.associate { (it.name to it.unit) to it.value }
        row(listOf(record.date.toString(), protect(record.source.trim()), protect(record.note.trim())) +
            selected.map { record.values[it.id]?.let(::number).orEmpty() } +
            extras.map { custom[it]?.let(::number).orEmpty() })
    }
    return csv.toString().toByteArray()
}

package com.musclesense.app

import java.io.InputStream
import java.time.LocalDate

private val names = setOf("项目", "体测项目", "指标", "名称", "检测项目", "检验项目", "项目名称", "指标名称", "检验项目名称", "item", "test", "metric", "name")
private val results = setOf("结果", "实测值", "measurement", "数值", "检测结果", "检验结果", "测量值", "值", "value", "result")
private val units = setOf("单位", "unit", "units")
private val dateFields = listOf("date", "time", "datetime", "时间", "采样日期", "检测时间", "采集日期", "day", "测量日期", "日期", "测试日期", "报告日期", "体测日期", "检测日期", "检验日期", "测量时间", "测试时间", "testdate", "measurementdate")
private val sourceFields = listOf("source", "来源", "检测机构", "数据来源", "机构", "设备", "医院", "来源机构", "device", "institution")
private val noteFields = listOf("备注", "说明", "注释", "note", "notes", "comment")
private val fieldAndUnit = Regex("""^(.+?)(?:\[([^\[\]]*)]|\(([^()]*)\))$""")

/** One reader per preview. No mutations to the store until a separate, explicit addAll(). */
internal class BodyImportReader(
    metrics: List<BodyMetric>, history: List<BodyRecord>,
    private val defaultDate: LocalDate, private val defaultSource: String,
) {
    private val dictionary = metrics.associateBy { it.id }
    private val columns = buildMap<String, BodyColumn> {
        for (metric in metrics) {
            val field = BodyColumn(metric.id, metric)
            for (key in metric.aliases + metric.name + metric.id) put(key.bodyKey(), field)
        }
        for (key in dateFields) put(key, BodyColumn("date"))
        for (key in sourceFields) put(key, BodyColumn("source"))
        for (key in noteFields) put(key, BodyColumn("note"))
    }
    private val today = LocalDate.now()
    private val days = history.mapTo(hashSetOf()) { it.date }
    private val unique = history.mapTo(hashSetOf()) { it.fingerprint() }
    private val records = mutableListOf<BodyRecord>()
    private val issues = mutableListOf<String>()
    private var skipped = 0
    private var workbook = false

    fun read(input: InputStream) = preview {
        val bytes = input.bodyBytes()
        if (bytes.size > 3 && bytes[0] == 80.toByte() && bytes[1] == 75.toByte()) {
            workbook = true
            issues += "仅解析 XLSX 的第一张工作表。请核对单元格格式与单位。"
            bodyWorkbook(bytes)
        } else bodyTable(decodeBodyText(bytes))
    }

    fun read(text: String) = preview { bodyTable(text) }

    private fun preview(table: () -> List<List<String>>): BodyPreview {
        return try {
            val matrix = table()
            if (matrix.isEmpty()) badBody("请先填入数据")
            val possible = matrix.take(25)
            val vertical = possible.indexOfFirst { row ->
                val keys = row.map { it.bodyKey() }
                keys.any { it in names } && keys.any { it in results }
            }
            val wide = possible.indexOfFirst { row ->
                val fields = row.mapNotNull(::column)
                fields.any { it.isMeasure } && (fields.size >= 2 || row.size == 1 ||
                    row.getOrNull(1)?.firstOrNull()?.let { !it.isDigit() && it !in "-+−.<>＝=" } == true)
            }
            val start = if (vertical >= 0) vertical else wide
            if (start > 0) issues += "已忽略表头前 $start 行内容，请核对默认日期和来源。"
            when {
                vertical >= 0 -> verticalTable(matrix[vertical], matrix.drop(vertical + 1), vertical + 2)
                wide >= 0 -> rows(matrix[wide], matrix.drop(wide + 1), wide + 2)
                else -> pairs(matrix, 1, 2)
            }
            if (records.isEmpty() && skipped == 0)
                issues += "没有可导入的数据。可参考空白模板核对表头。"
            val visible = if (issues.size <= 64) issues else issues.take(64) +
                "另有 ${issues.size-64} 条提示，请检查原表或分批导入。"
            BodyPreview(records, visible, skipped)
        } catch (e: BodyFormat) {
            BodyPreview(issues = listOf(e.message ?: "请检查文件内容"))
        } catch (_: Exception) {
            BodyPreview(issues = listOf("无法解析文件，请检查编码、日期或表格格式"))
        }
    }

    private fun column(raw: String): BodyColumn? {
        val field = raw.trim().removePrefix("\uFEFF")
        columns[field.bodyKey()]?.let { return it }
        val label = field.replace('（', '(').replace('）', ')').replace('［', '[').replace('］', ']')
        val match = fieldAndUnit.matchEntire(label)
        if (match != null) {
            val prefix = match.groupValues[1].trim()
            val unit = match.groupValues[2].ifEmpty { match.groupValues[3] }.trim()
            if (prefix.startsWith("自定义:") || prefix.startsWith("自定义：")) {
                val name = prefix.drop(4).trim()
                return BodyColumn("custom:" + name.bodyKey() + unit, null, unit, name)
            }
            return columns[prefix.bodyKey()]?.takeIf { it.isMeasure }?.copy(headerUnit = unit)
        }
        val split = field.lastIndexOf(' ')
        if (split > 0) {
            val base = columns[field.take(split).bodyKey()]
            if (base?.isMeasure == true) return base.copy(headerUnit = field.drop(split + 1))
        }
        return null
    }

    private inner class Report {
        private var date = defaultDate
        private var source = defaultSource
        private var note = ""
        private val values = linkedMapOf<String, Double>()
        private val extras = mutableListOf<BodyExtra>()
        fun accept(column: BodyColumn, raw: String, unit: String = "") {
            val value = raw.trim()
            if (value.isEmpty()) return
            when (column.id) {
                "date" -> date = parseBodyDate(value)
                "source" -> source = restoreBodyText(value)
                "note" -> note = restoreBodyText(value)
                else -> {
                    val number = column.value(value, unit)
                    if (column.custom == null) values[column.id] = number
                    else extras += BodyExtra(column.custom, number, column.headerUnit)
                }
            }
        }
        fun commit() {
            val record = BodyRecord(date = date, source = source, note = note, values = values, extras = extras).cleaned()
            record.problem(dictionary, today)?.let { badBody(it) }
            if (!unique.add(record.fingerprint())) badBody("$date 已有相同读数，已跳过")
            if (!days.add(date)) issues += "$date 还有其他读数，两份记录会分别保留。"
            records.add(record)
        }
    }

    private fun rows(header: List<String>, data: List<List<String>>, offset: Int) {
        if (data.size > MAX_BODY_REPORTS) badBody("每次最多导入 500 条")
        val fields = header.map(::column)
        if (fields.none { it?.isMeasure == true }) badBody("没有匹配的测量指标，请核对表头")
        val ids = hashSetOf<String>()
        fields.forEachIndexed { i, field ->
            if (field == null) {
                if (header[i].isNotBlank() || data.any { !it.getOrNull(i).isNullOrBlank() })
                    issues += "未识别第 ${i + 1} 列「${header[i].take(40)}」，此列不导入。"
            } else if (!ids.add(field.id)) badBody("表头「${header[i].take(40)}」对应的指标重复")
        }
        data.forEachIndexed { index, cells ->
            try {
                if (cells.size != fields.size && !(workbook && cells.size < fields.size))
                    badBody("列数与表头不一致，请核对分隔符")
                val report = Report()
                fields.forEachIndexed { i, field ->
                    if (field != null) report.accept(field, cells.getOrNull(i).orEmpty())
                }
                report.commit()
            } catch (e: BodyFormat) {
                skipped++
                issues += "第 ${index + offset} 行未导入，${e.message}"
            }
        }
    }

    private data class Group(val date: LocalDate, val source: String, val note: String)

    /** Hospital exports may put several dated tests in a single tall table. */
    private fun verticalTable(header: List<String>, data: List<List<String>>, offset: Int) {
        val keys = header.map { it.bodyKey() }
        fun index(keysForColumn: Collection<String>): Int {
            val found = keys.indices.filter { keys[it] in keysForColumn }
            if (found.size > 1) badBody("项目表头存在重复列，请检查")
            return found.firstOrNull() ?: -1
        }
        val item = index(names)
        val result = index(results)
        val unit = index(units)
        val date = index(dateFields)
        val source = index(sourceFields)
        val note = index(noteFields)
        val known = listOf(item, result, unit, date, source, note)
        val ignored = keys.indices.filter { it !in known && keys[it].isNotBlank() }
        if (ignored.isNotEmpty()) issues += "项目表额外 ${ignored.size} 列不导入，如参考范围等。"
        if (date < 0 && source < 0 && note < 0) {
            val normalized = data.map { cells ->
                listOf(cells.getOrNull(item).orEmpty(), cells.getOrNull(result).orEmpty(), cells.getOrNull(unit).orEmpty())
            }
            pairs(normalized, offset, 2)
            return
        }
        val groups = linkedMapOf<Group, Report>()
        val seen = hashSetOf<Pair<Group, String>>()
        val rejected = hashSetOf<Group>()
        data.forEachIndexed { index, cells ->
            val line = index + offset
            fun cell(i: Int) = cells.getOrNull(i)?.trim().orEmpty()
            try {
                val field = column(cell(item))
                if (field?.isMeasure != true) badBody("未识别的项目「${cell(item).take(40)}」")
                if (cell(result).isBlank()) badBody("未填写结果")
                val day = cell(date).let { if (it.isEmpty()) defaultDate else parseBodyDate(it) }
                val group = Group(day, restoreBodyText(cell(source)).ifBlank { defaultSource }, restoreBodyText(cell(note)))
                if (!seen.add(group to field.id)) {
                    rejected.add(group)
                    badBody("${group.date} 的同份报告存在重复项目，已跳过该报告")
                }
                val report = groups.getOrPut(group) {
                    Report().apply {
                        accept(BodyColumn("date"), day.toString())
                        accept(BodyColumn("source"), cell(source))
                        accept(BodyColumn("note"), cell(note))
                    }
                }
                report.accept(field, cell(result), cell(unit))
            } catch (e: BodyFormat) {
                issues += "第 $line 行未导入，${e.message}"
            }
        }
        for ((group, report) in groups) {
            if (group in rejected) { skipped++; continue }
            try { report.commit() } catch (e: BodyFormat) {
                skipped++
                issues += "${group.date} 的报告未导入，${e.message}"
            }
        }
    }

    /** Pair lists describe one report. Never combine fields from ambiguous repeated tests. */
    private fun pairs(data: List<List<String>>, start: Int, unitColumn: Int) {
        if (data.size > MAX_BODY_REPORTS) badBody("单份报告最多 500 行")
        val report = Report()
        val ids = hashSetOf<String>()
        for ((index, cells) in data.withIndex()) {
            val name = cells.first().trim()
            val field = column(name)
            if (field == null) {
                issues += "未识别第 ${index + start} 行「${name.take(40)}」，该项不导入。"
                continue
            }
            if (!ids.add(field.id)) badBody("第 ${index + start} 行「${name.take(40)}」重复。多份报告请按模板每行填一份。")
            val raw = cells.getOrNull(1)?.trim().orEmpty()
            if (raw.isEmpty()) continue
            try {
                report.accept(field, raw, if (field.isMeasure) cells.getOrNull(unitColumn).orEmpty() else "")
            } catch (e: BodyFormat) {
                if (!field.isMeasure) badBody("第 ${index + start} 行${e.message}")
                issues += "第 ${index + start} 行未导入，${e.message}"
            }
        }
        try { report.commit() } catch (e: BodyFormat) {
            skipped++
            issues += e.message ?: "没有匹配的数据"
        }
    }
}

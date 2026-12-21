package com.musclesense.app

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import java.io.File
import java.io.InputStream
import java.time.LocalDate

internal class BodyStore(context: Context) {
    val metrics = context.assets.open("metrics.json").bufferedReader().use { loadBodyMetrics(it.readText()) }
    private val dictionary = metrics.associateBy { it.id }
    private val archive = BodyArchive(File(context.noBackupFilesDir, "measurements-v1.json"))
    private val restored = runCatching {
        val rows = archive.read()
        // A change of time zone can make yesterday's measurement appear to be tomorrow.
        require(rows.all { it.problem(dictionary, LocalDate.MAX) == null } && rows.distinctBy { it.id }.size == rows.size)
        rows.sortedByDescending { it.date }
    }
    val error: String? = if (restored.isFailure) "原始体测文件无法读取，已保留文件并暂停写入。" else null
    var records: List<BodyRecord> by mutableStateOf(restored.getOrDefault(emptyList()))
        private set

    fun propose(text: String, date: LocalDate, source: String): BodyPreview =
        BodyImportReader(metrics, records, date, source).read(text)
    fun propose(input: InputStream, date: LocalDate, source: String): BodyPreview =
        BodyImportReader(metrics, records, date, source).read(input)
    fun template() = exportBody(emptyList(), metrics)
    fun export(records: List<BodyRecord> = this.records) = exportBody(records, metrics)
    fun validate(record: BodyRecord): String? {
        error?.let { return it }
        record.problem(dictionary)?.let { return it }
        val key = record.fingerprint()
        return if (records.any { it.id != record.id && it.date == record.date && it.fingerprint() == key })
            "当天已有相同测量数据" else null
    }

    fun save(record: BodyRecord): String? {
        validate(record)?.let { return it }
        val updated = record.cleaned()
        return commit(listOf(updated) + records.filterNot { it.id == record.id })
    }

    fun addAll(list: List<BodyRecord>): String? {
        if (list.size !in 1..MAX_BODY_REPORTS) return "每次请选择 1 到 500 条记录"
        val ids = records.mapTo(hashSetOf()) { it.id }
        val values = records.mapTo(hashSetOf()) { it.fingerprint() }
        for (row in list) {
            row.problem(dictionary)?.let { return it }
            if (!ids.add(row.id) || !values.add(row.fingerprint())) return "已有相同记录，请重新预览"
        }
        return commit(list.map { it.cleaned() } + records)
    }

    fun remove(id: String): String? {
        if (records.none { it.id == id }) return "未找到体测记录"
        return commit(records.filterNot { it.id == id })
    }

    private fun commit(data: List<BodyRecord>): String? {
        error?.let { return it }
        val sorted = data.sortedByDescending { it.date }
        try { archive.write(sorted) }
        catch (_: Exception) { return "未能写入体测记录，请检查设备空间后重试" }
        records = sorted
        return null
    }
}

package com.musclesense.app

import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.time.LocalDate

private fun <T> JSONArray.mapObjects(transform: (JSONObject) -> T) = List(length()) { transform(getJSONObject(it)) }

internal fun loadBodyMetrics(text: String): List<BodyMetric> = JSONArray(text).mapObjects { field ->
    val aliases = field.getJSONArray("aliases")
    BodyMetric(field.getString("id"), field.getString("name"), field.getString("unit"), field.getString("group"),
        List(aliases.length()) { aliases.getString(it) }, field.getDouble("min"), field.getDouble("max"))
}

private fun BodyRecord.json(): JSONObject = JSONObject().apply {
    put("id", id)
    put("date", date.toString())
    put("source", source)
    put("note", note)
    put("values", JSONObject(values))
    put("extras", JSONArray(extras.map {
        JSONObject().put("name", it.name).put("value", it.value).put("unit", it.unit)
    }))
    snapshot?.let {
        put("snapshot", JSONObject().put("height", it.height).put("gender", it.gender)
            .put("age", it.age).put("activity", it.activity))
    }
}

private fun JSONObject.measurement(): BodyRecord {
    val values = getJSONObject("values")
    return BodyRecord(getString("id"), LocalDate.parse(getString("date")), getString("source"), getString("note"),
        values.keys().asSequence().associateWith { values.getDouble(it) },
        getJSONArray("extras").mapObjects { BodyExtra(it.getString("name"), it.getDouble("value"), it.getString("unit")) },
        optJSONObject("snapshot")?.let {
            BodySnapshot(
                if (it.isNull("height")) null else it.getDouble("height"),
                it.getString("gender"),
                if (it.isNull("age")) null else it.getInt("age"),
                if (it.isNull("activity")) null else it.getDouble("activity"),
            )
        },
    )
}

/** A private local snapshot, committed in a single filesystem replacement. */
internal class BodyArchive(private val file: File) {
    fun read(): List<BodyRecord> {
        if (Files.notExists(file.toPath())) return emptyList()
        val data = JSONObject(file.readText())
        require(data.getInt("version") == 1)
        return data.getJSONArray("reports").mapObjects { it.measurement() }
    }

    fun write(records: List<BodyRecord>) {
        val data = JSONObject().put("version", 1).put("reports", JSONArray(records.map { it.json() }))
        val tmp = File.createTempFile("body-", ".tmp", file.parentFile)
        try {
            tmp.outputStream().use {
                it.write(data.toString().toByteArray())
                it.fd.sync()
            }
            Files.move(tmp.toPath(), file.toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE)
        } finally {
            tmp.delete()
        }
    }
}

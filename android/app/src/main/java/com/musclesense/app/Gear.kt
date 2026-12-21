package com.musclesense.app

import org.json.JSONArray

internal data class Gear(
    val id: String,
    val name: String,
    val category: String,
    val muscles: String,
    val setup: String,
    val tip: String,
    val source: String,
    val aliases: List<String>,
    val exercises: List<String>,
    val dimensions: List<Int>,
) {
    private val searchable = (listOf(name, category, muscles, id) + aliases).map { it.asGearTerm() }
    fun includes(query: String): Boolean {
        val term = query.asGearTerm()
        return term.isBlank() || searchable.any { term in it }
    }
}

private fun String.asGearTerm() = lowercase().filterNot { it.isWhitespace() || it == '-' || it == '_' }
internal fun String.matchesGearTerm(query: String): Boolean {
    val term = query.asGearTerm()
    return term.isNotEmpty() && term in asGearTerm()
}

private fun JSONArray.strings() = List(length()) { getString(it) }

internal fun readGear(text: String, available: List<Exercise>): List<Gear> {
    val ids = available.map { it.id }.toSet()
    val rows = JSONArray(text)
    return List(rows.length()) { index ->
        val item = rows.getJSONObject(index)
        val size = item.getJSONArray("sizeMm")
        Gear(
            id = item.getString("id"),
            name = item.getString("name"),
            category = item.getString("category"),
            muscles = item.getString("muscles"),
            setup = item.getString("setup"),
            tip = item.getString("tip"),
            source = item.getString("source"),
            aliases = item.getJSONArray("aliases").strings(),
            exercises = item.getJSONArray("exercises").strings().distinct().filter { it in ids },
            dimensions = List(3) { size.getInt(it) },
        )
    }
}

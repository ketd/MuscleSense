package com.musclesense.app

import org.json.JSONArray

internal enum class BodyModel(val id: String, val label: String, val scale: Float) {
    Male("male", "男", 1f),
    Female("female", "女", 0.963f);

    val atlasFile: String get() = "atlas-$id.bin"

    companion object {
        fun fromId(id: String?) = entries.firstOrNull { it.id == id } ?: Male
    }
}

internal data class Muscle(val id: Int, val name: String, val key: String)

internal data class Exercise(
    val id: String,
    val name: String,
    val region: String,
    val muscle: String,
    val secondary: String,
    val primaryIds: List<Int>,
    val secondaryIds: List<Int>,
    val equipment: String,
    val cue: String,
    val steps: List<String>,
    val mistake: String,
    val source: String,
    val sourceName: String,
    val equipmentKeywords: List<String> = emptyList(),
) {
    val equipmentNames = equipment.split('、').map { it.trim() }.filter { it.isNotEmpty() }.distinct()
    fun previewFile(model: BodyModel) = "preview-$id-${model.id}.png"
    fun motionFile(model: BodyModel) = "$id-${model.id}.msa"
    fun involves(muscleId: Int) = muscleId in primaryIds || muscleId in secondaryIds
}

private fun JSONArray.ids() = List(length()) { getInt(it) }

internal fun readMuscles(json: String): List<Muscle> {
    val entries = JSONArray(json)
    return List(entries.length()) { index ->
        val item = entries.getJSONObject(index)
        Muscle(item.getInt("id"), item.getString("name"), item.getString("key"))
    }
}

internal fun readExercises(json: String): List<Exercise> {
    val entries = JSONArray(json)
    return List(entries.length()) { index ->
        val item = entries.getJSONObject(index)
        val steps = item.getJSONArray("steps")
        Exercise(
            id = item.getString("id"),
            name = item.getString("name"),
            region = item.getString("region"),
            muscle = item.getString("muscle"),
            secondary = item.getString("secondary"),
            primaryIds = item.getJSONArray("primaryIds").ids(),
            secondaryIds = item.getJSONArray("secondaryIds").ids(),
            equipment = item.getString("equipment"),
            cue = item.getString("cue"),
            steps = List(steps.length()) { steps.getString(it) },
            mistake = item.getString("mistake"),
            source = item.getString("source"),
            sourceName = item.getString("sourceName"),
        )
    }
}

internal fun List<Exercise>.equipmentCounts(): Map<String, Int> =
    flatMap { it.equipmentNames }.groupingBy { it }.eachCount()

internal fun List<Exercise>.matching(
    query: String,
    region: String?,
    muscles: List<Muscle> = emptyList(),
    equipment: String? = null,
): List<Exercise> {
    val keyword = query.trim()
    return filter { exercise ->
        (equipment == null || equipment in exercise.equipmentNames) &&
            (region == null || exercise.region == region) && (
            keyword.isEmpty() ||
                listOf(exercise.name, exercise.muscle, exercise.secondary, exercise.equipment, exercise.region)
                    .any { it.contains(keyword, ignoreCase = true) } ||
                exercise.equipmentKeywords.any { it.matchesGearTerm(keyword) } ||
                muscles.any { exercise.involves(it.id) && it.name.contains(keyword) }
            )
    }
}

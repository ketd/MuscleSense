package com.musclesense.app

import android.content.SharedPreferences
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate

private fun JSONArray.objects() = List(length()) { getJSONObject(it) }
private fun JSONObject.strings(key: String) = optJSONArray(key)?.let { a ->
    List(a.length()) { a.getString(it) }
}.orEmpty()
private fun JSONObject.dates(key: String) = strings(key).map { LocalDate.parse(it) }.toSet()
private fun JSONObject.days(key: String) = getJSONArray(key).let { a -> List(a.length()) { a.getInt(it) } }
private fun JSONObject.date(key: String) = LocalDate.parse(getString(key))

internal fun readSplits(text: String): List<SplitTemplate> = JSONArray(text).objects().map { s ->
    SplitTemplate(s.getString("id"), s.getString("name"), s.getString("summary"),
        s.getJSONArray("days").objects().map { SplitDay(it.getString("name"), it.strings("regions"), it.strings("a"), it.strings("b")) })
}

private fun Profile.json() = JSONObject().put("age", age).put("gender",gender).put("height",height)
    .put("weight",weight).put("goal",goal).put("level",level).put("minutes",minutes)
    .put("site",site).put("available",JSONArray(available)).put("focus",JSONArray(focus))
    .put("avoid",JSONArray(avoid)).put("weekdays",JSONArray(weekdays))
    .put("birthDate",birthDate).put("goalWeight",goalWeight).put("goalFat",goalFat).put("activity",activity)

private fun JSONObject.profile() = Profile(getString("age"),getString("gender"),getString("height"),
    getString("weight"),getString("goal"),getString("level"),getInt("minutes"),getString("site"),
    strings("available"),strings("focus"),strings("avoid"),days("weekdays"),
    optString("birthDate"),optString("goalWeight"),optString("goalFat"),optString("activity"))

private fun List<PlanMove>.jsonMoves() = JSONArray(map { m ->
    JSONObject().put("id",m.id).put("sets",m.sets).put("reps",m.reps).put("kg",m.kg)
        .put("rest",m.rest).put("kind",m.kind).put("backup",m.backup)
})
private fun JSONObject.moves(key: String) = getJSONArray(key).objects().map { m ->
    PlanMove(m.getString("id"),m.getInt("sets"),m.getInt("reps"),m.getDouble("kg"),
        m.getInt("rest"),m.getString("kind"),m.optString("backup"))
}
private fun Routine.json() = JSONObject().put("name",name).put("moves",moves.jsonMoves())
    .put("rest",rest).put("skip",skipped)
private fun JSONObject.routine() = Routine(getString("name"), moves("moves"),getBoolean("rest"),getBoolean("skip"))

internal fun TrainingPlan.toPlanJson() = JSONObject().put("id",id).put("name",name).put("split",split)
    .put("goal",goal).put("start",start.toString()).put("rhythm",rhythm.name)
    .put("train",trainDays).put("rest",restDays).put("weekdays",JSONArray(weekdays))
    .put("alternate",alternate).put("minutes",minutes).put("weeks",weeks)
    .put("days",JSONArray(days.map {
        JSONObject().put("name",it.name).put("a",it.a.jsonMoves()).put("b",it.b.jsonMoves()).put("rest",it.rest)
    }))
    .put("changes",JSONArray(changes.map {
        JSONObject().put("op",it.operation.name).put("from",it.from.toString()).put("to",it.to.toString())
            .put("value",it.value?.json()).put("locked",JSONArray(it.protected.map { d -> d.toString() }))
    }))
    .put("pinned",JSONArray(pinned.map { (date,routine) -> routine.json().put("date",date.toString()) }))

internal fun JSONObject.toTrainingPlan(): TrainingPlan = TrainingPlan(
    getString("id"),getString("name"),getString("split"),getString("goal"),date("start"),
    getJSONArray("days").objects().map { PlanDay(it.getString("name"),it.moves("a"),it.moves("b"),it.getBoolean("rest")) },
    Rhythm.valueOf(getString("rhythm")), getInt("train"), getInt("rest"), days("weekdays"),
    getBoolean("alternate"),getInt("minutes"),getInt("weeks"),
    getJSONArray("changes").objects().map { c -> Change(Adjustment.valueOf(c.getString("op")),
        c.date("from"),c.date("to"),c.optJSONObject("value")?.routine(),c.dates("locked")) },
    getJSONArray("pinned").objects().associate { it.date("date") to it.routine() },
)

internal class Planner(private val prefs: SharedPreferences) {
    var plans by mutableStateOf(emptyList<TrainingPlan>())
        private set
    var currentId by mutableStateOf("")
        private set
    val active get() = plans.find { it.id == currentId }
    var profile by mutableStateOf(Profile())
        private set
    var profileSaved by mutableStateOf(false)
        private set
    var restoreFailed by mutableStateOf(false)
        private set

    init {
        val saved = prefs.getString(KEY, null)
        if (saved != null) runCatching {
            val data = JSONObject(saved)
            val profiles = data.optJSONObject("profile")?.profile()
            val restored = data.getJSONArray("plans").objects().map { it.toTrainingPlan() }
            plans = restored
            currentId = data.optString("current")
            if (profiles != null) { profile = profiles; profileSaved = true }
        }.onFailure { restoreFailed = true }
    }

    private fun save() {
        if (restoreFailed) return
        val serialized = JSONObject().put("plans",JSONArray(plans.map { it.toPlanJson() }))
            .put("current",currentId).put("profile",if (profileSaved) profile.json() else null)
        prefs.edit().putString(KEY,serialized.toString()).apply()
    }
    fun update(person: Profile) { profile = person; profileSaved = true; save() }
    fun put(plan: TrainingPlan, activate: Boolean = false) {
        if (plan.problem()!=null || restoreFailed) return
        plans = if (plans.none { it.id == plan.id }) plans + plan else plans.map { if (it.id==plan.id) plan else it }
        if (activate) currentId = plan.id
        save()
    }
    fun activate(id: String) { if (plans.any { it.id==id }) { currentId = id; save() } }
    fun remove(id: String) {
        plans = plans.filterNot { it.id==id }
        if (currentId==id) currentId=""
        save()
    }
    private companion object { const val KEY="coaching:plans:1" }
}

internal fun SessionStore.locks(plan: TrainingPlan) =
    (history + listOfNotNull(active)).filter { it.planId==plan.id }.map { it.date }.toSet()

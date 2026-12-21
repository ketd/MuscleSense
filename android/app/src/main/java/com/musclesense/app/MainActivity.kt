package com.musclesense.app

import android.content.SharedPreferences
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

private const val FAVORITES = "favorite_ids"
private const val MODEL = "body_model"

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.light(0, 0),
            navigationBarStyle = SystemBarStyle.light(0, 0),
        )
        val preferences = getSharedPreferences("library", MODE_PRIVATE)
        refreshTrainingReminder(this, preferences)
        val splits = runCatching {
            assets.open("splits.json").bufferedReader().use { readSplits(it.readText()) }
        }.getOrDefault(emptyList())
        val exercises = runCatching {
            assets.open("exercises.json").bufferedReader().use { readExercises(it.readText()) }
        }.getOrDefault(emptyList())
        val muscles = runCatching {
            assets.open("muscles.json").bufferedReader().use { readMuscles(it.readText()) }
        }.getOrDefault(emptyList())

        val gear = runCatching {
            assets.open("equipment.json").bufferedReader().use { readGear(it.readText(), exercises) }
        }.getOrDefault(emptyList())
        val indexed = exercises.map { ex ->
            val names = gear.filter { ex.id in it.exercises }.flatMap { listOf(it.name) + it.aliases }
            ex.copy(equipmentKeywords = names)
        }

        setContent {
            val colors = lightColorScheme(primary = Accent, surface = Color.White, onSurface = Ink)
            MaterialTheme(colorScheme = colors) {
                Surface(modifier = Modifier.fillMaxSize()) {
                    Box(Modifier.safeDrawingPadding().fillMaxSize(), contentAlignment = Alignment.TopCenter) {
                        if (exercises.isEmpty() || muscles.isEmpty()) {
                            Text("暂时无法加载动作库", Modifier.align(Alignment.Center))
                        } else {
                            Box(Modifier.widthIn(max = 740.dp).fillMaxWidth()) {
                                Library(indexed, muscles, preferences, gear, splits)
                            }
                        }
                    }
                }
            }
        }
    }
}

private enum class Page { Home, Favorites, Atlas, Gear }

@Composable
private fun Library(exercises: List<Exercise>, muscles: List<Muscle>, preferences: SharedPreferences, gear: List<Gear>, splits: List<SplitTemplate>) {
    val planner = remember { Planner(preferences) }
    val sessions = remember { SessionStore(preferences) }
    var favorites by remember {
        mutableStateOf(preferences.getStringSet(FAVORITES, null).orEmpty())
    }
    var model by remember { mutableStateOf(BodyModel.fromId(preferences.getString(MODEL, null))) }
    var query by rememberSaveable { mutableStateOf("") }
    var region by rememberSaveable { mutableStateOf<String?>(null) }
    var equipment by rememberSaveable { mutableStateOf<String?>(null) }
    var page by rememberSaveable { mutableStateOf(Page.Home) }
    // Returning to a gear card must preserve the camera and the grid's scroll,
    // including when the same ID is shared by a machine and its exercise.
    var trail by rememberSaveable { mutableStateOf(arrayListOf<String>()) }
    val current = trail.lastOrNull()
    val machine = gear.find { "gear/" + it.id == current }
    val detail = exercises.find { "move/" + it.id == current }
    val homeScroll = rememberLazyListState()
    val favoritesScroll = rememberLazyListState()
    val pageState = rememberSaveableStateHolder()

    fun changeModel(next: BodyModel) {
        model = next
        preferences.edit().putString(MODEL, next.id).apply()
    }
    fun toggle(id: String) {
        favorites = if (id in favorites) favorites - id else favorites + id
        preferences.edit().putStringSet(FAVORITES, favorites).apply()
    }
    fun open(route: String) {
        val previous = trail.indexOf(route)
        if (previous < 0) {
            trail = ArrayList(trail + route)
        } else {
            trail.drop(previous + 1).forEach { pageState.removeState(it) }
            trail = ArrayList(trail.take(previous + 1))
        }
    }
    fun goBack() {
        if (current != null) {
            pageState.removeState(current)
            trail = ArrayList(trail.dropLast(1))
        } else {
            if (page == Page.Gear) pageState.removeState("gear")
            if (page == Page.Atlas) pageState.removeState("atlas")
            page = Page.Home
        }
    }
    BackHandler(enabled = current != null || page != Page.Home) { goBack() }

    when {
        detail != null -> pageState.SaveableStateProvider("move/" + detail.id) {
            ExerciseDetail(
                exercise = detail,
                catalog = exercises,
                saved = detail.id in favorites,
                model = model,
                onModelChange = ::changeModel,
                onBack = ::goBack,
                onToggle = { toggle(detail.id) },
                relatedGear = gear.filter { detail.id in it.exercises },
                onGear = { open("gear/" + it) },
            )
        }
        machine != null -> pageState.SaveableStateProvider("gear/" + machine.id) {
            GearDetail(machine, exercises.filter { it.id in machine.exercises }, model, ::goBack) {
                open("move/" + it)
            }
        }
        page == Page.Gear -> pageState.SaveableStateProvider("gear") {
            GearCatalog(gear, ::goBack) { open("gear/" + it) }
        }
        page == Page.Atlas -> pageState.SaveableStateProvider("atlas") {
            AtlasExplorer(muscles, exercises, model, ::changeModel, ::goBack) { open("move/" + it) }
        }
        else -> pageState.SaveableStateProvider("hub") {
            val showFavorites = page == Page.Favorites
            val visible = if (showFavorites) exercises.filter { it.id in favorites }
                else exercises.matching(query, region, muscles, equipment)
            TrainingHub(
                planner, sessions, preferences, exercises, muscles, model, splits, showFavorites,
                onMove = { open("move/" + it) },
                onAtlas = { page = Page.Atlas },
                onGear = { page = Page.Gear },
                onFavorites = { page = Page.Favorites }
            ) {
                ExerciseList(
                    exercises = visible,
                    favorites = favorites,
                    favoritesOnly = showFavorites,
                    model = model,
                    scrollState = if (showFavorites) favoritesScroll else homeScroll,
                    onAtlas = { page = Page.Atlas },
                    onGear = { page = Page.Gear },
                    onFavorites = { page = Page.Favorites },
                    onBack = ::goBack,
                    onSelect = { open("move/" + it) },
                    onToggle = ::toggle,
                ) {
                    SearchControls(
                        query = query,
                        equipment = equipment,
                        allExercises = exercises,
                        muscles = muscles,
                        onEquipment = { equipment = it; homeScroll.requestScrollToItem(0) },
                        onSearch = { query = it; homeScroll.requestScrollToItem(0) },
                        regions = exercises.map { it.region }.distinct(),
                        selection = region,
                        onSelect = { region = it; homeScroll.requestScrollToItem(0) },
                    )
                }
            }
        }
    }
}

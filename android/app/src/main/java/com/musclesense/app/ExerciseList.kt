package com.musclesense.app

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
internal fun ExerciseList(
    exercises: List<Exercise>,
    favorites: Set<String>,
    favoritesOnly: Boolean,
    model: BodyModel,
    onAtlas: () -> Unit,
    onGear: () -> Unit,
    scrollState: LazyListState,
    onFavorites: () -> Unit,
    onBack: () -> Unit,
    onSelect: (String) -> Unit,
    onToggle: (String) -> Unit,
    filters: @Composable () -> Unit,
) {
    Column {
        if (favoritesOnly) {
            PageHeader("我的收藏", onBack)
        } else {
            Row(
                Modifier.fillMaxWidth().padding(start = 20.dp, end = 8.dp).heightIn(min = 68.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                val settings = androidx.compose.ui.platform.LocalConfiguration.current
                val compact = settings.screenWidthDp / settings.fontScale < 360
                Image(painterResource(R.drawable.brand_mark), null, Modifier.size(30.dp))
                Text(
                    "肌感", Modifier.padding(start = 7.dp).weight(1f).semantics { heading() },
                    fontSize = if (compact) 20.sp else 24.sp,
                    fontWeight = FontWeight.Bold, maxLines = 1,
                )
                HeaderAction("器械库", Symbol.Dumbbell, compact, onGear)
                HeaderAction("肌肉图谱", Symbol.Cube, compact, onAtlas)
                IconButton(onClick = onFavorites, modifier = Modifier.semantics { contentDescription = "我的收藏" }) {
                    LineIcon(Symbol.Bookmark, Ink, 22.dp)
                }
            }
            filters()
        }
        HorizontalDivider(color = DividerColor)
        if (exercises.isEmpty()) {
            Column(
                Modifier.fillMaxSize().padding(20.dp),
                verticalArrangement = Arrangement.Center,
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                LineIcon(if (favoritesOnly) Symbol.Bookmark else Symbol.Search, Muted, 36.dp)
                Text(
                    if (favoritesOnly) "还没有收藏的动作" else "没有找到匹配的动作",
                    Modifier.padding(top = 14.dp, bottom = 4.dp),
                    fontWeight = FontWeight.Bold,
                )
                Text(
                    if (favoritesOnly) "点击动作右侧的书签即可收藏" else "换个关键词、部位或器械试试",
                    color = Muted, fontSize = 14.sp,
                )
            }
        } else {
            LazyColumn(state = scrollState) {
                items(exercises, key = { it.id }) { exercise ->
                    Row(
                        Modifier.fillMaxWidth().clickable(role = Role.Button) { onSelect(exercise.id) }
                            .padding(start = 20.dp, end = 8.dp, top = 14.dp, bottom = 14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        ExercisePreview(exercise, model, 88.dp)
                        Column(Modifier.weight(1f).padding(start = 16.dp)) {
                            Text(exercise.name, fontWeight = FontWeight.Bold, fontSize = 18.sp)
                            Text(
                                "${exercise.muscle} · ${exercise.equipment}",
                                Modifier.padding(vertical = 4.dp),
                                color = Muted, fontSize = 14.sp, lineHeight = 20.sp,
                            )
                            Text(exercise.cue, color = Color(0xFF434955), fontSize = 13.sp, lineHeight = 19.sp)
                        }
                        FavoriteButton(exercise.name, exercise.id in favorites) { onToggle(exercise.id) }
                    }
                    HorizontalDivider(Modifier.padding(horizontal = 20.dp), color = DividerColor)
                }
            }
        }
    }
}

@Composable
internal fun SearchControls(
    query: String,
    onSearch: (String) -> Unit,
    allExercises: List<Exercise>,
    muscles: List<Muscle>,
    equipment: String?,
    onEquipment: (String?) -> Unit,
    regions: List<String>,
    selection: String?,
    onSelect: (String?) -> Unit,
) {
    val focus = LocalFocusManager.current
    val placeholder = "搜索动作、肌肉或器械"
    var showEquipment by rememberSaveable { mutableStateOf(false) }
    if (showEquipment) {
        EquipmentSheet(
            options = allExercises.equipmentCounts().keys.toList(),
            matches = allExercises.matching(query, selection, muscles),
            selected = equipment,
            onPick = { onEquipment(it); showEquipment = false },
            dismiss = { showEquipment = false },
        )
    }
    Row(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        SearchInput(query, onSearch, placeholder, Modifier.weight(1f))
        EquipmentControl(equipment, onOpen = {
            focus.clearFocus()
            showEquipment = true
        }, onClear = { onEquipment(null) })
    }
    LazyRow(
        Modifier.fillMaxWidth().selectableGroup(),
        horizontalArrangement = Arrangement.SpaceBetween,
        contentPadding = PaddingValues(horizontal = 12.dp),
    ) {
        items(listOf<String?>(null) + regions) { region ->
            val selected = selection == region
            Box(
                Modifier.selectable(selected, role = Role.Tab) { focus.clearFocus(); onSelect(region) }
                    .sizeIn(minWidth = 48.dp, minHeight = 50.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    region ?: "全部",
                    Modifier.padding(horizontal = 6.dp, vertical = 10.dp),
                    fontSize = 15.sp,
                    fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal,
                    color = if (selected) Ink else Muted,
                )
                if (selected) {
                    Box(Modifier.align(Alignment.BottomCenter).size(24.dp, 3.dp)
                        .background(Accent, RoundedCornerShape(2.dp)))
                }
            }
        }
    }
}

@Composable
internal fun SearchInput(query: String, onSearch: (String) -> Unit, placeholder: String, modifier: Modifier) {
    val focus = LocalFocusManager.current
    BasicTextField(
        value = query,
        onValueChange = onSearch,
        modifier = modifier.background(Soft, RoundedCornerShape(14.dp))
            .semantics { contentDescription = placeholder },
        textStyle = TextStyle(color = Ink, fontSize = 15.sp),
        cursorBrush = SolidColor(Accent),
        singleLine = true,
        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
        keyboardActions = KeyboardActions(onSearch = { focus.clearFocus() }),
        decorationBox = { editor ->
            Row(
                Modifier.heightIn(min = 48.dp).padding(start = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                LineIcon(Symbol.Search, Muted)
                Box(Modifier.weight(1f).padding(horizontal = 8.dp), contentAlignment = Alignment.CenterStart) {
                    if (query.isEmpty()) Text(placeholder, color = Muted, fontSize = 15.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    editor()
                }
                if (query.isNotEmpty()) {
                    IconButton(
                        onClick = { onSearch("") },
                        modifier = Modifier.semantics { contentDescription = "清空搜索" },
                    ) { LineIcon(Symbol.Close, Muted) }
                }
            }
        },
    )
}

@Composable
private fun HeaderAction(label: String, symbol: Symbol, compact: Boolean, onClick: () -> Unit) {
    Row(
        Modifier.clickable(role = Role.Button, onClick = onClick)
            .heightIn(min = 48.dp).padding(horizontal = if (compact) 5.dp else 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (!compact) LineIcon(symbol, Ink, 19.dp)
        Text(label, Modifier.padding(start = if (compact) 0.dp else 5.dp), fontSize = 14.sp, maxLines = 1)
    }
}

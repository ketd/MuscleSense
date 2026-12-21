package com.musclesense.app

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
internal fun AtlasExplorer(
    muscles: List<Muscle>,
    exercises: List<Exercise>,
    model: BodyModel,
    onModelChange: (BodyModel) -> Unit,
    onBack: () -> Unit,
    pickerSelection: Set<String>? = null,
    onSelect: (String) -> Unit,
) {
    var selectedId by rememberSaveable { mutableStateOf<Int?>(null) }
    var xray by rememberSaveable { mutableStateOf(false) }
    var openList by rememberSaveable { mutableStateOf(false) }
    var credits by rememberSaveable { mutableStateOf(false) }
    val selected = muscles.find { it.id == selectedId }
    val related = exercises.filter { selected != null && it.involves(selected.id) }

    Column {
        PageHeader(if (pickerSelection == null) "肌肉图谱" else "3D 选肌肉", onBack)
        Column(Modifier.padding(horizontal = 16.dp)) {
            Row(
                Modifier.fillMaxWidth().padding(bottom = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                ModelPicker(model, onModelChange)
                TextButton(onClick = { openList = true }) {
                    LineIcon(Symbol.Search, Ink, 18.dp)
                    Text("肌肉列表", color = Ink, modifier = Modifier.padding(start = 6.dp))
                }
            }
            BoxWithConstraints(Modifier.fillMaxSize()) {
                val scene = @Composable { modifier: Modifier ->
                    AtlasSurface(
                        model = model, modifier = modifier, selected = selectedId, xray = xray,
                        onPick = { id ->
                            selectedId = muscles.find { it.id == id }?.id
                            xray = false
                        },
                    )
                }
                val info = @Composable { modifier: Modifier ->
                    LazyColumn(modifier) {
                        item {
                            Row(
                                Modifier.fillMaxWidth().padding(top = 10.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                if (selected != null) {
                                    Box(Modifier.size(10.dp).background(Accent, CircleShape))
                                    Spacer(Modifier.width(8.dp))
                                }
                                Text(
                                    selected?.let { if (xray) it.name + " · 透视" else it.name } ?: "点选肌肉查看相关动作",
                                    Modifier.weight(1f).semantics { heading() },
                                    fontSize = 18.sp, fontWeight = FontWeight.Bold,
                                )
                                TextButton(onClick = { credits = true }) { Text("素材说明", color = Muted) }
                            }
                            if (selected == null) {
                                Text("左右拖动旋转，双指缩放，放大后可上下移动。", color = Muted, fontSize = 14.sp)
                            } else if (related.isEmpty()) {
                                Text(if (pickerSelection == null) "动作库暂未收录该肌肉的训练动作"
                                    else "当前可选动作中没有匹配的训练，请试试其他肌肉。", color = Muted, fontSize = 14.sp)
                            }
                        }
                        items(related, key = { it.id }) { exercise ->
                            HorizontalDivider(color = DividerColor)
                            Row(
                                Modifier.fillMaxWidth().clickable(role = Role.Button) { onSelect(exercise.id) }
                                    .padding(vertical = 12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                MuscleImage(exercise, model, 48.dp)
                                Text(exercise.name, Modifier.weight(1f).padding(horizontal = 10.dp), fontWeight = FontWeight.SemiBold)
                                Text(
                                    if (selectedId in exercise.primaryIds) "主要发力" else "辅助发力",
                                    color = Muted, fontSize = 13.sp,
                                )
                                when {
                                    pickerSelection == null -> LineIcon(Symbol.Chevron, Muted, 16.dp)
                                    exercise.id in pickerSelection -> Text("  已选", color = Leaf, fontSize = 13.sp)
                                    else -> LineIcon(Symbol.Plus, Ember, 20.dp)
                                }
                            }
                        }
                    }
                }
                if (maxWidth > maxHeight && maxWidth >= 480.dp) {
                    Row(Modifier.fillMaxSize().padding(bottom = 10.dp)) {
                        scene(Modifier.fillMaxHeight().weight(1f))
                        info(Modifier.fillMaxHeight().weight(1f).padding(start = 16.dp))
                    }
                } else {
                    Column(Modifier.fillMaxSize()) {
                        scene(Modifier.fillMaxWidth().weight(1f))
                        info(Modifier.fillMaxWidth().height((this@BoxWithConstraints.maxHeight * .32f).coerceIn(110.dp, 204.dp)))
                    }
                }
            }
        }
    }
    if (openList) MuscleListDialog(
        muscles, exercises,
        onSelect = { selectedId = it; xray = true; openList = false },
        onClose = { openList = false },
    )
    if (credits) CreditsDialog { credits = false }
}

@Composable
private fun MuscleListDialog(
    muscles: List<Muscle>,
    exercises: List<Exercise>,
    onSelect: (Int) -> Unit,
    onClose: () -> Unit,
) {
    var search by rememberSaveable { mutableStateOf("") }
    val results = muscles.filter { it.name.contains(search.trim()) }
    AlertDialog(
        onDismissRequest = onClose,
        containerColor = Color.White,
        title = { Text("肌肉列表") },
        text = {
            Column {
                OutlinedTextField(
                    value = search, onValueChange = { search = it }, singleLine = true,
                    label = { Text("搜索肌肉") }, modifier = Modifier.fillMaxWidth(),
                )
                LazyColumn(Modifier.heightIn(max = 390.dp).padding(top = 8.dp)) {
                    if (results.isEmpty()) item { Text("没有找到匹配的肌肉", Modifier.padding(vertical = 12.dp)) }
                    items(results, key = { it.id }) { muscle ->
                        val count = exercises.count { it.involves(muscle.id) }
                        Row(
                            Modifier.fillMaxWidth().heightIn(min = 48.dp)
                                .clickable(role = Role.Button) { onSelect(muscle.id) },
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(muscle.name, Modifier.weight(1f), color = Ink)
                            if (count > 0) Text("$count 个动作", color = Muted)
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onClose) { Text("关闭", color = Ink) } },
    )
}

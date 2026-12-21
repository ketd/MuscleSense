package com.musclesense.app

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.*
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.*
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val OrangeText = Color(0xFFAC390D)
private val Cream = Color(0xFFFFF0E8)
private val CardRadius = RoundedCornerShape(16.dp)

@Composable
internal fun GearCatalog(gear: List<Gear>, onBack: () -> Unit, onSelect: (String) -> Unit) {
    var query by rememberSaveable { mutableStateOf("") }
    var category by rememberSaveable { mutableStateOf("全部") }
    var withLessons by rememberSaveable { mutableStateOf(false) }
    val grid = rememberLazyGridState()
    val focus = LocalFocusManager.current
    val tabs = androidx.compose.foundation.lazy.rememberLazyListState()
    val categories = remember(gear) { listOf("全部") + gear.map { it.category }.distinct() }
    val matches = remember(query, category, withLessons, gear) {
        gear.filter { g ->
            (category == "全部" || g.category == category) && (!withLessons || g.exercises.isNotEmpty()) &&
                g.includes(query)
        }
    }
    Column {
        PageHeader("器械库", onBack)
        SearchInput(query, { query = it; grid.requestScrollToItem(0) }, "搜索器械、别名或肌肉",
            Modifier.fillMaxWidth().padding(horizontal = 18.dp, vertical = 4.dp))
        LazyRow(
            Modifier.selectableGroup().fillMaxWidth(),
            state = tabs, contentPadding = PaddingValues(horizontal = 12.dp),
        ) {
            items(categories) { title ->
                val selected = title == category
                Column(
                    Modifier.selectable(selected, role = Role.Tab) {
                        focus.clearFocus()
                        category = title
                        grid.requestScrollToItem(0)
                    }.padding(horizontal = 9.dp).heightIn(min = 50.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                ) {
                    Text(title, Modifier.padding(top = 8.dp, bottom = 7.dp),
                        fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                        fontSize = 15.sp, color = if (selected) Ink else Muted)
                    Box(Modifier.width(22.dp).height(3.dp)
                        .background(if (selected) Accent else Color.Transparent, CardRadius))
                }
            }
        }
        HorizontalDivider(color = DividerColor)
        Row(
            Modifier.fillMaxWidth().padding(horizontal = 18.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text("共 ${matches.size} 件器械", color = Muted, fontSize = 13.sp, modifier = Modifier.weight(1f))
            Row(
                Modifier.selectable(withLessons, role = Role.Checkbox) {
                    focus.clearFocus()
                    withLessons = !withLessons
                    grid.requestScrollToItem(0)
                }.heightIn(min = 48.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                val paint = if (withLessons) OrangeText else Muted
                LineIcon(Symbol.Play, paint, 14.dp)
                Text("只看有教程", Modifier.padding(start = 4.dp), color = paint, fontSize = 13.sp,
                    fontWeight = if (withLessons) FontWeight.Bold else FontWeight.Normal)
            }
        }
        if (matches.isEmpty()) {
            Column(Modifier.weight(1f).fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center) {
                LineIcon(Symbol.Search, Muted, 35.dp)
                Text("没有匹配的器械", Modifier.padding(top = 12.dp), fontWeight = FontWeight.Bold)
                TextButton(onClick = {
                    query = ""; category = "全部"; withLessons = false
                    focus.clearFocus()
                    grid.requestScrollToItem(0)
                    tabs.requestScrollToItem(0)
                }) { Text("清除全部筛选") }
            }
        } else {
            LazyVerticalGrid(
                columns = GridCells.Adaptive(142.dp), state = grid,
                contentPadding = PaddingValues(start = 18.dp, end = 18.dp, bottom = 22.dp),
                verticalArrangement = Arrangement.spacedBy(18.dp),
                horizontalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                items(matches, key = { it.id }) { g ->
                    Column(
                        Modifier.clip(CardRadius).clickable(role = Role.Button) {
                            focus.clearFocus()
                            onSelect(g.id)
                        },
                    ) {
                        AssetPreview("gear-${g.id}.png", Modifier.fillMaxWidth().aspectRatio(1f))
                        Text(g.name, fontWeight = FontWeight.Bold, fontSize = 16.sp, lineHeight = 22.sp,
                            modifier = Modifier.padding(top = 9.dp))
                        Text(g.muscles, fontSize = 13.sp, lineHeight = 19.sp, maxLines = 1,
                            overflow = TextOverflow.Ellipsis, color = Muted)
                        val linked = g.exercises.isNotEmpty()
                        Row(
                            Modifier.padding(top = 6.dp).background(if (linked) Cream else Soft, RoundedCornerShape(8.dp))
                                .padding(horizontal = 7.dp, vertical = 3.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            LineIcon(if (linked) Symbol.Play else Symbol.Cube, if (linked) OrangeText else Muted, 13.dp)
                            Text(if (linked) "${g.exercises.size} 个教程" else "仅 3D 模型",
                                Modifier.padding(start = 4.dp), fontSize = 12.sp, lineHeight = 18.sp,
                                color = if (linked) OrangeText else Muted, fontWeight = FontWeight.Medium)
                        }
                    }
                }
            }
        }
    }
}

@Composable
internal fun GearDetail(
    item: Gear, lessons: List<Exercise>, model: BodyModel,
    onBack: () -> Unit, onSelect: (String) -> Unit,
) {
    val links = LocalUriHandler.current
    val context = LocalContext.current
    val camera = rememberSaveable(item.id) { mutableStateOf(MotionCamera()) }
    Column {
        PageHeader(item.name, onBack)
        Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp)) {
            val maxSize = (LocalConfiguration.current.screenHeightDp.dp * .43f).coerceIn(182.dp, 392.dp)
            val frame = Modifier.align(Alignment.CenterHorizontally).sizeIn(maxWidth = maxSize).fillMaxWidth().aspectRatio(1f)
            MotionPlayer("gear-${item.id}.msa", item.name, frame, camera,
                remember { mutableStateOf(Playback(paused = true)) }, remember { mutableFloatStateOf(0f) },
                staticScene = true)
            Text("宽 × 深 × 高   ${item.dimensions.joinToString(" × ")} mm",
                Modifier.align(Alignment.CenterHorizontally).padding(top = 9.dp, bottom = 16.dp),
                color = Muted, fontSize = 12.sp)
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("训练肌群", color = Muted, fontSize = 13.sp, modifier = Modifier.width(72.dp))
                Text(item.muscles, fontSize = 16.sp, lineHeight = 24.sp, fontWeight = FontWeight.SemiBold)
            }
            val aliases = item.aliases.filterNot { it == item.name }.take(3)
            if (aliases.isNotEmpty()) {
                Row(Modifier.padding(top = 5.dp), verticalAlignment = Alignment.Top) {
                    Text("常用别名", color = Muted, fontSize = 13.sp, lineHeight = 20.sp,
                        modifier = Modifier.width(72.dp))
                    Text(aliases.joinToString(" · "), fontSize = 13.sp, lineHeight = 20.sp, color = Muted)
                }
            }
            Column(Modifier.padding(top = 15.dp).fillMaxWidth().background(Cream, CardRadius).padding(15.dp)) {
                Text("器械设置", color = OrangeText, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                Text(item.setup, Modifier.padding(top = 6.dp), fontSize = 16.sp, lineHeight = 24.sp, fontWeight = FontWeight.Medium)
            }
            Text("使用要点", Modifier.padding(top = 18.dp, bottom = 6.dp).semantics { heading() },
                fontSize = 17.sp, fontWeight = FontWeight.Bold)
            Text(item.tip, fontSize = 15.sp, lineHeight = 23.sp)
            if (lessons.isNotEmpty()) {
                Text("相关动作  ·  ${lessons.size}", Modifier.padding(top = 22.dp).semantics { heading() },
                    fontSize = 18.sp, fontWeight = FontWeight.Bold)
                lessons.forEach { ex ->
                    Row(Modifier.fillMaxWidth().clickable(role = Role.Button) { onSelect(ex.id) }.padding(vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        ExercisePreview(ex, model, 70.dp)
                        Column(Modifier.weight(1f)) {
                            Text(ex.name, fontWeight = FontWeight.SemiBold)
                            Text(ex.muscle, color = Muted, fontSize = 14.sp)
                        }
                        LineIcon(Symbol.Chevron, Muted, 18.dp)
                    }
                    HorizontalDivider(color = DividerColor)
                }
            }
            TextButton(onClick = {
                try { links.openUri(item.source) }
                catch (_: IllegalArgumentException) {
                    Toast.makeText(context, "未找到可打开链接的应用", Toast.LENGTH_SHORT).show()
                }
            }, modifier = Modifier.padding(top = 10.dp, bottom = 18.dp)) {
                Text("器械参考资料", color = Muted, fontSize = 14.sp)
                Spacer(Modifier.width(5.dp))
                LineIcon(Symbol.External, Muted, 16.dp)
            }
        }
    }
}

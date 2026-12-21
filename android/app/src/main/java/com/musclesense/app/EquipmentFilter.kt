package com.musclesense.app

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val ActiveText = Color(0xFFAB3710)
private val ActiveBackground = Color(0xFFFFEFE8)

@Composable
internal fun EquipmentControl(selected: String?, onOpen: () -> Unit, onClear: () -> Unit) {
    val tint = if (selected == null) Ink else ActiveText
    Row(
        Modifier.widthIn(max = 174.dp).clip(RoundedCornerShape(14.dp))
            .background(if (selected == null) Soft else ActiveBackground),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            Modifier.weight(1f, fill = false)
                .clickable(role = Role.Button, onClick = onOpen)
                .heightIn(min = 48.dp)
                .padding(start = 12.dp, end = if (selected == null) 12.dp else 0.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            LineIcon(Symbol.Sliders, tint, 19.dp)
            Text(
                selected ?: "筛选",
                color = tint,
                fontWeight = FontWeight.Medium,
                fontSize = 14.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
        if (selected != null) {
            IconButton(onClick = onClear, modifier = Modifier.semantics { contentDescription = "清除器械筛选" }) {
                LineIcon(Symbol.Close, ActiveText, 17.dp)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun EquipmentSheet(
    options: List<String>,
    matches: List<Exercise>,
    selected: String?,
    onPick: (String?) -> Unit,
    dismiss: () -> Unit,
) {
    val counts = matches.equipmentCounts()
    ModalBottomSheet(
        onDismissRequest = dismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Color.White,
    ) {
        Row(
            Modifier.fillMaxWidth().padding(start = 20.dp, end = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                "选择器械", Modifier.weight(1f).semantics { heading() },
                fontSize = 21.sp, fontWeight = FontWeight.Bold,
            )
            IconButton(onClick = dismiss, modifier = Modifier.semantics { contentDescription = "关闭器械筛选" }) {
                LineIcon(Symbol.Close, Ink)
            }
        }
        LazyVerticalGrid(
            columns = GridCells.Adaptive(minSize = 146.dp),
            modifier = Modifier.fillMaxWidth().selectableGroup(),
            contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 12.dp, bottom = 28.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            items(listOf<String?>(null) + options) { equipment ->
                val count = if (equipment == null) matches.size else counts[equipment] ?: 0
                val active = selected == equipment
                val enabled = count > 0 || active || equipment == null
                val shape = RoundedCornerShape(14.dp)
                val outline = if (active) Modifier.border(1.dp, Accent, shape) else Modifier
                Row(
                    Modifier.clip(shape).background(if (active) ActiveBackground else Soft).then(outline)
                        .selectable(active, enabled = enabled, role = Role.RadioButton) {
                            onPick(if (active) null else equipment)
                        }
                        .heightIn(min = 53.dp).padding(horizontal = 14.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Text(
                        equipment ?: "全部器械", Modifier.weight(1f),
                        fontSize = 15.sp, lineHeight = 20.sp,
                        color = when {
                            active -> ActiveText
                            !enabled -> Muted
                            else -> Ink
                        },
                        fontWeight = if (active) FontWeight.Bold else FontWeight.Normal,
                    )
                    Text("$count", fontSize = 14.sp, color = if (active) ActiveText else Muted)
                }
            }
        }
    }
}

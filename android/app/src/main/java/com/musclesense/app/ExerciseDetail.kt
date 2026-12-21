package com.musclesense.app

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
internal fun ExerciseDetail(
    exercise: Exercise,
    catalog: List<Exercise>,
    saved: Boolean,
    model: BodyModel,
    onModelChange: (BodyModel) -> Unit,
    onBack: () -> Unit,
    onToggle: () -> Unit,
    relatedGear: List<Gear>,
    onGear: (String) -> Unit,
) {
    val context = LocalContext.current
    var tool by androidx.compose.runtime.saveable.rememberSaveable(exercise.id) { mutableStateOf("") }
    if (tool.isNotEmpty()) {
        val close = { tool = "" }
        androidx.activity.compose.BackHandler(onBack=close)
        if (tool=="pose") PoseCoach(exercise.id,catalog,model,close)
        else AskCoach(catalog=catalog,plan=emptyList(),initial=exercise.id,back=close,bodyModel=model)
        return
    }
    val links = LocalUriHandler.current
    var showCredits by androidx.compose.runtime.saveable.rememberSaveable { mutableStateOf(false) }
    fun openSource(url: String) {
        try {
            links.openUri(url)
        } catch (_: IllegalArgumentException) {
            Toast.makeText(context, "未找到可打开链接的应用", Toast.LENGTH_SHORT).show()
        }
    }
    Column {
        PageHeader(exercise.name, onBack) {
            FavoriteButton(exercise.name, saved, onToggle)
        }
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 20.dp),
        ) {
            ExerciseMedia(exercise, model, onModelChange)
            Row(
                Modifier.fillMaxWidth().padding(top = 10.dp, bottom = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Legend("主要发力", exercise.muscle, Accent, Modifier.weight(1f))
                if (exercise.secondaryIds.isNotEmpty()) {
                    Legend("辅助发力", exercise.secondary, Auxiliary, Modifier.weight(1f))
                }
            }
            Column(
                Modifier.fillMaxWidth().background(Color(0xFFFFF1EA), RoundedCornerShape(16.dp))
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text("发力提示", color = Color(0xFFAE360E), fontSize = 14.sp, fontWeight = FontWeight.Bold)
                Text(exercise.cue, fontSize = 18.sp, lineHeight = 26.sp, fontWeight = FontWeight.Bold)
            }
            Row(Modifier.fillMaxWidth().padding(top=10.dp),horizontalArrangement=Arrangement.spacedBy(16.dp)){
                LinkText("问私教"){tool="chat"}
                LinkText("录制与纠正"){tool="pose"}
            }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                SectionTitle("动作步骤")
                Text(exercise.equipment, Modifier.padding(top = 20.dp), color = Muted, fontSize = 14.sp)
            }
            exercise.steps.forEachIndexed { index, step ->
                Row(Modifier.padding(bottom = 8.dp)) {
                    Box(Modifier.size(24.dp).background(Soft, CircleShape), contentAlignment = Alignment.Center) {
                        Text((index + 1).toString(), fontSize = 14.sp, lineHeight = 18.sp, fontWeight = FontWeight.Bold)
                    }
                    Text(step, Modifier.padding(start = 12.dp))
                }
            }
            SectionTitle("常见错误")
            Text(exercise.mistake)
            if (relatedGear.isNotEmpty()) {
                SectionTitle("相关器械")
                relatedGear.forEach { g ->
                    Row(
                        Modifier.fillMaxWidth().clickable(role = Role.Button) { onGear(g.id) }
                            .padding(vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        AssetPreview("gear-${g.id}.png", Modifier.size(58.dp))
                        Column(Modifier.weight(1f)) {
                            Text(g.name, fontWeight = FontWeight.SemiBold)
                            Text("查看 3D 模型与设置", fontSize = 13.sp, color = Muted)
                        }
                        LineIcon(Symbol.Chevron, Muted, 18.dp)
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            SourceLink("参考来源  ${exercise.sourceName}") { openSource(exercise.source) }
            SourceLink("模型与授权  Fit Mit With") { showCredits = true }
            Spacer(Modifier.height(12.dp))
        }
    }
    if (showCredits) CreditsDialog { showCredits = false }
}

@Composable
private fun Legend(label: String, name: String, color: Color, modifier: Modifier) {
    Row(modifier, verticalAlignment = Alignment.Top) {
        Box(Modifier.padding(top = 6.dp).size(10.dp).background(color, CircleShape))
        Column(Modifier.padding(start = 6.dp)) {
            Text(name, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            Text(label, color = Muted, fontSize = 12.sp, lineHeight = 18.sp)
        }
    }
}

@Composable
internal fun CreditsDialog(onClose: () -> Unit) {
    val links = LocalUriHandler.current
    val context = LocalContext.current
    fun open(url: String) {
        try {
            links.openUri(url)
        } catch (_: IllegalArgumentException) {
            Toast.makeText(context, "未找到可打开链接的应用", Toast.LENGTH_SHORT).show()
        }
    }
    AlertDialog(
        onDismissRequest = onClose,
        containerColor = Color.White,
        title = { Text("模型与授权") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Text("颜色标示动作涉及的肌群，不代表实测激活量。女性体型由原作者按男性网格调整。两种模型和动作均未经专业审校。")
                SourceLink("Fit Mit With · slfresh") {
                    open("https://github.com/slfresh/fitmitwith-anatomy-atlas")
                }
                Text(
                    "基于 Z-Anatomy（Gauthier Kervyn、Marcin Zielinski，CC BY-SA 4.0）和 " +
                        "BodyParts3D © The Database Center for Life Science（CC BY 4.0）。" +
                        "肌感重新分组、着色、调整外形并绑定动作。图谱、缩略图及演示按 CC BY-SA 4.0 共享。",
                )
                SourceLink("CC BY-SA 4.0 许可条款") {
                    open("https://creativecommons.org/licenses/by-sa/4.0/")
                }
                val rigNotice = remember(context) {
                    context.assets.open("CREDITS.txt").bufferedReader().useLines { lines ->
                        lines.first { it.startsWith("human-muscle-rig ©") }
                    }
                }
                Text(rigNotice)
                SourceLink("human-muscle-rig") {
                    open("https://github.com/robin38n/human-muscle-rig")
                }
                SourceLink("CC BY 4.0 许可条款") {
                    open("https://creativecommons.org/licenses/by/4.0/")
                }
            }
        },
        confirmButton = { TextButton(onClick = onClose) { Text("关闭", color = Ink) } },
    )
}

@Composable
private fun SourceLink(label: String, onClick: () -> Unit) {
    Row(
        Modifier.clickable(role = Role.Button, onClick = onClick).heightIn(min = 48.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, color = Muted, fontSize = 14.sp)
        Spacer(Modifier.width(4.dp))
        LineIcon(Symbol.External, Muted, 16.dp)
    }
}

@Composable
private fun SectionTitle(label: String) {
    Text(
        label, Modifier.padding(top = 20.dp, bottom = 12.dp).semantics { heading() },
        fontSize = 18.sp, fontWeight = FontWeight.Bold,
    )
}

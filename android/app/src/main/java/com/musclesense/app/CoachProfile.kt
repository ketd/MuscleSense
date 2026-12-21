package com.musclesense.app

import android.content.SharedPreferences
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import android.app.DatePickerDialog
import androidx.compose.ui.platform.LocalContext
import java.time.LocalDate
import java.time.Period


@Composable
internal fun ProfilePage(c: CoachContext, preferences: SharedPreferences, onFavorites: () -> Unit) {
    val profile = c.planner.profile
    val history = c.log.history
    LazyColumn(
        Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 20.dp, end = 20.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item { HabitHeader("我的", "收藏动作", onFavorites) }
        item {
            CoachCard(color = Night) {
                val saved = c.planner.profileSaved
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("训练档案", Modifier.weight(1f), fontSize = 19.sp,
                        color = Color.White, fontWeight = FontWeight.Bold)
                    LinkText(if (saved) "编辑资料" else "填写资料", color = Color(0xFFFFB092), onClick = c.person)
                }
                val muted = Color(0xFFDADEE4)
                if (saved) {
                    Text("${profile.goal}  ·  ${profile.level}  ·  ${profile.site}  ·  ${profile.minutes} 分钟",
                        color = Color.White, fontWeight = FontWeight.SemiBold)
                    val basics = listOfNotNull(
                        profile.gender.takeUnless { it == "未设置" },
                        profile.effectiveAge(c.today)?.let { "$it 岁" },
                        profile.height.takeIf { it.isNotBlank() }?.plus(" cm"),
                        profile.weight.takeIf { it.isNotBlank() }?.plus(" kg"),
                    )
                    if (basics.isNotEmpty()) Caption(basics.joinToString("  ·  "), color = muted)
                    Caption("每周" + profile.weekdays.sorted().joinToString("、") { DaysCn[it - 1] } +
                        "   ·   " + profile.focus.joinToString("、").ifBlank { "部位不限" }, color = muted)
                    val equipment = when (profile.available) {
                        emptyList<String>() -> "器械不限"
                        listOf("徒手") -> "仅徒手"
                        else -> "${profile.available.size} 种器械"
                    }
                    Caption("$equipment  ·  避开 ${profile.avoid.size} 个动作", color = muted)
                } else {
                    Caption("设置每周训练日、可用器械和偏好部位，让新计划更贴合你的安排。", color = muted)
                }
            }
        }
        item { ArrowRow("训练录像","按动作和日期回看 · 定位组标记与纠正提示","本机"){ c.tool("films") } }
        item { BodyEntry(c) }
        item { ArrowRow("健康同步","体测读入与力量训练写入","Health Connect") { c.tool("health") } }
        item { ArrowRow("训练进步","本周与本月 · 主练肌群 · 个人纪录") { c.body("progress") } }
        item { CoachCard { ReminderSettings(preferences) } }
        item { SectionTitle("训练历史  ·  ${history.size} 次") }
        if (history.isEmpty()) item {
            Caption("完成训练并保存后，就能在这里查看每组的重量、次数和训练笔记。")
        }
        items(history, key = { it.id }) { record ->
            RecordLink(c, record)
            HorizontalDivider(color = DividerColor)
        }
    }
}

@Composable
internal fun ProfileEditor(c: CoachContext, close: () -> Unit) {
    var profile by rememberSaveable { mutableStateOf(c.planner.profile) }
    var picking by rememberSaveable { mutableStateOf(false) }
    var expanded by rememberSaveable { mutableStateOf(profile.available.size > 1) }
    val scroll = rememberScrollState()
    val back = discardEdits(profile != c.planner.profile, close)
    if (picking) {
        MovePicker(c, "避开动作", { picking = false }, avoiding = true, wholeList = true, initial = profile.avoid) {
            profile = profile.copy(avoid = it)
            picking = false
        }
        return
    }
    val equipment = remember(c.catalog) { c.catalog.equipmentCounts().entries
        .sortedByDescending { it.value }.map { it.key }.filter { it != "徒手" } }
    val eligible = c.catalog.count(profile::permits)
    val error = when {
        profile.birthDate.isNotBlank() && profile.effectiveAge(c.today) == null -> "请检查出生日期。"
        profile.goalFat.isNotEmpty() && (profile.goalFat.toDoubleOrNull() ?: -1.0) !in 0.01..100.0 -> "请检查目标体脂率。"
        profile.goalWeight.isNotEmpty() && (profile.goalWeight.toDoubleOrNull() ?: -1.0) !in 0.01..1500.0 -> "请检查目标体重。"
        profile.activity.isNotEmpty() && (profile.activity.toDoubleOrNull() ?: -1.0) !in 1.0..3.0 -> "活动系数应在 1 至 3 之间，或留空。"
        profile.weekdays.isEmpty() -> "请至少选择一个训练日。"
        profile.age.isNotEmpty() && (profile.age.toIntOrNull() ?: 0) !in 1..120 -> "请检查年龄。"
        listOf(profile.height, profile.weight).any { it.isNotEmpty() && (it.toDoubleOrNull() ?: 0.0) <= 0 } ->
            "身高和体重请填写正数或留空。"
        else -> null
    }
    EditFrame("训练档案", back, "保存资料", allowed = error == null, hint = error, scroll = scroll,
        save = { c.planner.update(profile); close() }) {
        Caption("仅保存在这台设备上。保存后会用于生成新计划，不会改动已有计划。")
        SectionTitle("个人信息 · 可选")
        Choices(listOf("未设置", "男", "女"), listOf(profile.gender)) { profile = profile.copy(gender = it) }
        BirthDateRow(profile,c.today){ profile=profile.copy(birthDate=it,age="") }
        if (profile.birthDate.isEmpty()) InputBox(profile.age, "年龄（岁）", keyboard = KeyboardType.Number) {
            profile = profile.copy(age = it.filter(Char::isDigit).take(3))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            InputBox(profile.height, "身高（cm）", Modifier.weight(1f), KeyboardType.Decimal) {
                if (it.decimalField(3)) profile = profile.copy(height = it.replace(',', '.'))
            }
            InputBox(profile.weight, "体重（kg）", Modifier.weight(1f), KeyboardType.Decimal) {
                if (it.decimalField(3)) profile = profile.copy(weight = it.replace(',', '.'))
            }
        }

        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            InputBox(profile.goalWeight,"目标体重（kg）",Modifier.weight(1f),KeyboardType.Decimal) {
                if(it.decimalField(4)) profile=profile.copy(goalWeight=it.replace(',', '.'))
            }
            InputBox(profile.goalFat,"目标体脂率（%）",Modifier.weight(1f),KeyboardType.Decimal) {
                if(it.decimalField(3)) profile=profile.copy(goalFat=it.replace(',', '.'))
            }
        }
        InputBox(profile.activity,"日常活动系数 PAL（选填）",keyboard=KeyboardType.Decimal) {
            if(it.decimalField(1)) profile=profile.copy(activity=it.replace(',', '.'))
        }
        Caption("档案与体测记录分别保存。可在「身体数据」按日期记录体重、围度等。")
        HorizontalDivider(color=DividerColor)
        SectionTitle("训练目标")
        Choices(Goals, listOf(profile.goal)) { profile = profile.copy(goal = it) }
        SectionTitle("训练经验")
        Choices(listOf("入门", "进阶", "熟练"), listOf(profile.level)) { profile = profile.copy(level = it) }
        SectionTitle("单次时长")
        Choices(TrainingTimes.map { "$it 分钟" }, listOf("${profile.minutes} 分钟")) {
            profile = profile.copy(minutes = it.substringBefore(" ").toInt())
        }
        SectionTitle("每周训练日")
        Weekdays(profile.weekdays) { profile = profile.copy(weekdays = it.sorted()) }
        Caption("新计划默认按勾选的星期排期，也可以在计划里改用滚动循环。")
        SectionTitle("训练场地")
        Choices(listOf("健身房", "居家", "户外", "其他"), listOf(profile.site)) { profile = profile.copy(site = it) }
        SectionTitle("可用器械", if (expanded) "收起" else "选择器械") { expanded = !expanded }
        val selected = profile.available
        Choices(listOf("不限", "仅徒手"), when (selected) {
            emptyList<String>() -> listOf("不限")
            listOf("徒手") -> listOf("仅徒手")
            else -> emptyList()
        }) { which -> profile = profile.copy(available = if (which == "不限") emptyList() else listOf("徒手")) }
        if (expanded) {
            Choices(equipment, selected) { name ->
                profile = profile.copy(available = selected.filterNot { it == "徒手" }.toggle(name))
            }
        } else if (selected.isNotEmpty() && selected != listOf("徒手")) Caption(selected.joinToString("、"))
        Caption("徒手动作始终可用。需要多件器械的动作，需同时选齐对应器械。")
        SectionTitle("偏好部位")
        Choices(c.catalog.map { it.region }.distinct(), profile.focus) { profile = profile.copy(focus = profile.focus.toggle(it)) }
        ArrowRow("避开动作", profile.avoid.mapNotNull { c.index[it]?.name }.joinToString("、"),
            "${profile.avoid.size} 项") { picking = true }
        Caption("按当前偏好可用 $eligible 个动作。生成模板时会排除避开清单中的动作。", color = if (eligible == 0) Ember else Muted)
        HorizontalDivider(color = DividerColor)
        Spacer(Modifier.height(12.dp))
    }
}


internal fun Profile.effectiveAge(day:LocalDate):Int? {
    if (birthDate.isBlank()) return age.toIntOrNull()?.takeIf { it in 1..120 }
    val birth=runCatching { LocalDate.parse(birthDate) }.getOrNull() ?: return null
    if (birth>day) return null
    return Period.between(birth,day).years.takeIf { it in 0..120 }
}

@Composable
private fun BirthDateRow(profile:Profile,today:LocalDate,update:(String)->Unit) {
    val ctx=LocalContext.current
    val selected=runCatching { LocalDate.parse(profile.birthDate) }.getOrNull()
    Row(verticalAlignment=Alignment.CenterVertically) {
        Box(Modifier.weight(1f)) {
            ArrowRow("出生日期",value=selected?.let { "$it  ·  ${profile.effectiveAge(today)} 岁" } ?: "可只填年龄") {
                val date=selected ?: today.minusYears(profile.age.toLongOrNull()?.coerceAtMost(120) ?: 25)
                DatePickerDialog(ctx,{_,y,m,d -> update(LocalDate.of(y,m+1,d).toString()) },
                    date.year,date.monthValue-1,date.dayOfMonth).apply {
                    datePicker.maxDate=System.currentTimeMillis()
                }.show()
            }
        }
        if (selected!=null) LinkText("清除") { update("") }
    }
}

package com.musclesense.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

internal fun newPlan(template: SplitTemplate, c: CoachContext): TrainingPlan {
    val p = c.planner.profile
    val count = template.days.size
    return TrainingPlan(name=template.name, split=template.id, goal=p.goal, start=c.today,
        days=template.prepare(p,c.catalog,p.minutes), weekdays=p.weekdays, minutes=p.minutes,
        rhythm=when {
            count==0 -> Rhythm.Exact
            c.planner.profileSaved -> Rhythm.Week
            else -> Rhythm.Roll
        },
        trainDays=when(count) { 1,2,3,5 -> count; else -> 3 },
        restDays=if(count==5) 2 else 1)
}

@Composable
internal fun CoachPlans(c: CoachContext) {
    var deletion by rememberSaveable { mutableStateOf<TrainingPlan?>(null) }
    deletion?.let { p ->
        ConfirmPrompt("删除计划？","将删除「${p.name}」和对应排期，训练记录会保留。","删除",
            {deletion=null}) { c.planner.remove(p.id) }
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal=20.dp).padding(bottom=24.dp),
        verticalArrangement=Arrangement.spacedBy(12.dp)) {
        HabitHeader("私教","新建计划"){c.edit(null)}
        CoachTools(c)
        val p=c.planner.profile
        CoachCard(color=Night) {
            Row(verticalAlignment=Alignment.CenterVertically) {
                Text(if(c.planner.profileSaved) "我的训练偏好" else "制定适合你的计划",
                    Modifier.weight(1f),color=Color.White,fontSize=18.sp,fontWeight=FontWeight.Bold)
                LinkText(if(c.planner.profileSaved)"修改" else "填写资料",color=Color(0xffffb092),onClick=c.person)
            }
            Caption(if(c.planner.profileSaved) "${p.goal}  ·  ${p.level}  ·  ${p.site}  ·  ${p.minutes} 分钟"
                else "可用器械、时长、偏好部位与避开的动作都会影响模板选项。",color=Color(0xffdadee4))
        }
        BodyCoachSummary(c)
        if(c.planner.plans.isNotEmpty()) SectionTitle("我的计划")
        for(plan in c.planner.plans.sortedByDescending { it.id==c.active?.id }) {
            val active=plan.id==c.active?.id
            CoachCard(color=if(active) Peach else Soft) {
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Text(plan.name,Modifier.weight(1f),fontSize=18.sp,fontWeight=FontWeight.Bold,color=Ink)
                    if(active) TinyTag("使用中",Color.White,Ember)
                }
                Caption("${plan.frequency()}   ·   ${plan.goal}   ·   ${plan.minutes} 分钟")
                Caption("${plan.start} 至 ${plan.end?.toString() ?: "长期"}")
                Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
                    if(active) LinkText("查看日历") { c.showDate(maxOf(c.today,plan.start)) }
                    else LinkText("启用计划"){c.planner.activate(plan.id)}
                    LinkText("编辑",color=Ink){c.edit(plan)}
                    LinkText("复制",color=Ink){c.edit(plan.duplicate())}
                    if(c.current?.planId!=plan.id) LinkText("删除",color=Muted){deletion=plan}
                }
            }
        }
        SectionTitle("选择分化")
        Caption("分化决定每天练什么，训练频率单独设置。可按整轮切换 A、B 两套动作。")
        c.templates.forEach { t ->
            ArrowRow(t.name,t.summary,if(t.days.isEmpty())"" else "${t.days.size} 日") { c.edit(newPlan(t,c)) }
            HorizontalDivider(color=DividerColor)
        }
    }
}

@Composable
internal fun EditFrame(title:String,back:()->Unit,saveText:String,allowed:Boolean=true,hint:String?=null,
                       scroll:ScrollState=rememberScrollState(),save:()->Unit,content:@Composable ColumnScope.()->Unit) {
    Column(Modifier.fillMaxSize().imePadding()) {
        PageHeader(title,back)
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(scroll)
            .padding(horizontal=20.dp,vertical=10.dp),verticalArrangement=Arrangement.spacedBy(12.dp),content=content)
        HorizontalDivider(color=DividerColor)
        if(hint!=null) Caption(hint,Modifier.padding(horizontal=20.dp).padding(top=8.dp),Ember)
        CoachButton(saveText,Modifier.fillMaxWidth().padding(horizontal=20.dp,vertical=10.dp),enabled=allowed,onClick=save)
    }
}

@Composable
internal fun discardEdits(dirty:Boolean,close:()->Unit):()->Unit {
    var ask by rememberSaveable { mutableStateOf(false) }
    val back = { if(dirty) ask=true else close() }
    BackHandler(onBack=back)
    if(ask) ConfirmPrompt("放弃修改？","本次尚未保存的编辑将丢失。","放弃",{ask=false},close)
    return back
}

@Composable
private fun Schedule(plan:TrainingPlan, update:(TrainingPlan)->Unit) {
    SectionTitle("训练节奏")
    Choices(Rhythm.entries.map { it.title },listOf(plan.rhythm.title)){ label ->
        update(plan.copy(rhythm=Rhythm.entries.first { it.title==label }))
    }
    when(plan.rhythm) {
        Rhythm.Week -> {
            Weekdays(plan.weekdays){update(plan.copy(weekdays=it))}
            Caption("在选中的日期依次训练。周一不重置顺序，休息日不占训练名额。")
        }
        Rhythm.Roll -> {
            val presets=mapOf("练一休一" to (1 to 1),"练二休一" to (2 to 1),
                "练三休一" to (3 to 1),"练五休二" to (5 to 2))
            Choices(presets.keys.toList(),presets.filterValues {it==(plan.trainDays to plan.restDays)}.keys) {
                val (train,rest)=presets.getValue(it)
                update(plan.copy(trainDays=train,restDays=rest))
            }
            CoachCard {
                CounterRow("连续训练",plan.trainDays,1..14,suffix="天"){ update(plan.copy(trainDays=it)) }
                CounterRow("连续休息",plan.restDays,0..14,suffix="天"){ update(plan.copy(restDays=it)) }
            }
        }
        Rhythm.Exact -> Caption("每天执行一个条目，按下方顺序循环。可以在训练日之间插入休息日。")
    }
    if(plan.rhythm!=Rhythm.Exact && plan.days.any { it.rest })
        Caption("已忽略日序中的休息条目，当前按训练节奏安排休息。",color=Ember)
    Row(verticalAlignment=Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text("A / B 轮换",fontWeight=FontWeight.Bold,color=Ink)
            Caption("完成一整轮 A 后，下一轮使用 B。")
        }
        Switch(plan.alternate,{ enabled -> update(plan.copy(alternate=enabled)) },
            colors=SwitchDefaults.colors(checkedTrackColor=Accent))
    }
}

@Composable
private fun PlanPreview(c:CoachContext,plan:TrainingPlan) {
    val sample=(0L..6L).map { plan.entry(plan.start.plusDays(it)) }
    SectionTitle("前 7 天预览")
    CoachCard {
        for((i,entry) in sample.withIndex()) if(entry!=null) {
            Row(verticalAlignment=Alignment.CenterVertically) {
                Caption(plan.start.plusDays(i.toLong()).label(),Modifier.weight(1.1f))
                Text(entry.name,Modifier.weight(1f),fontSize=14.sp,color=if(entry.train)Ink else Muted,
                    fontWeight=FontWeight.Medium)
                if(entry.train) Caption("${entry.totalSets} 组")
            }
        }
    }
    val planned=plan.days.filterNot { it.rest }.flatMap { if(plan.alternate) listOf(it.a,it.b) else listOf(it.a) }
    val conflicts=planned.flatten().mapNotNull { c.index[it.id] }.distinctBy { it.id }.filterNot(c.planner.profile::permits)
    val count=when(plan.minutes){30->3;45->4;else->5}
    if(conflicts.isNotEmpty()) Caption("与当前器械或避开清单有冲突，请检查 "+conflicts.joinToString("、"){it.name},color=Ember)
    if(plan.split!="custom" && planned.any {it.size<count})
        Caption("部分训练日少于 $count 个动作。器械或避开清单可能限制了选择，可手动补充。",color=Ember)
    if(sample.all{it?.train==true}) Caption("首周每天都有训练，可以调整节奏或插入休息日。",color=Ember)
    if(planned.any { it.sumOf { m -> m.sets*m.rest } > plan.minutes*60 })
        Caption("部分训练日的组间休息时间合计已超过目标时长，请检查组数。",color=Ember)
}

@Composable
internal fun PlanEditor(c: CoachContext, seed: TrainingPlan?, close:()->Unit) {
    val initial=rememberSaveable { seed ?: newPlan(c.templates.first { it.id=="ppl" },c) }
    val previous=c.planner.plans.find { it.id==initial.id }
    var plan by rememberSaveable { mutableStateOf(initial) }
    var editIndex by rememberSaveable { mutableIntStateOf(-1) }
    var variantB by rememberSaveable { mutableStateOf(false) }
    var enable by rememberSaveable { mutableStateOf(previous==null||previous==c.active) }
    var replacement by rememberSaveable { mutableStateOf<TrainingPlan?>(null) }
    var replaceSchedule by rememberSaveable { mutableStateOf(false) }
    val back=discardEdits(plan!=initial,close)
    val scroll=rememberScrollState()
    val template=c.templates.first { it.id==plan.split }
    if(editIndex>=0) {
        val item=plan.days.getOrNull(editIndex)
        val editing=Routine(item?.name ?: "训练日 ${plan.days.size+1}",if(variantB)item?.b.orEmpty() else item?.a.orEmpty())
        RoutineEditor(c,editing,if(variantB)"编辑训练日 B" else "编辑训练日","保存训练日",{editIndex=-1}){ routine->
            val updated=if(item==null) PlanDay(routine.name,routine.moves,routine.moves)
                else if(variantB)item.copy(name=routine.name,b=routine.moves)
                else item.copy(name=routine.name,a=routine.moves)
            plan=plan.copy(days=plan.days.toMutableList().apply {
                if(item==null) add(updated) else set(editIndex,updated)
            })
            editIndex=-1
        }
        return
    }
    fun save(value:TrainingPlan){
        val result=if(previous==null)value else value.preserve(previous,c.log.locks(previous))
        c.planner.put(result,enable)
        if(enable && previous==null) c.selectTab(Tab.Today) else close()
    }
    replacement?.let { next ->
        ConfirmPrompt("重新生成动作？","将用「${next.name}」模板和当前训练偏好替换已编辑的训练日与动作。","重新生成",
            {replacement=null}){plan=next}
    }
    if(replaceSchedule) ConfirmPrompt("更新原排期？","原计划中的临时调整将重置。已记录、进行中的训练和对应日期将保留。",
        "更新",{replaceSchedule=false}){save(plan.copy(changes=emptyList()))}
    val problem=plan.problem()
    val restricted=template.days.flatMap { if(plan.alternate) it.a+it.b else it.a }
        .mapNotNull(c.index::get).distinctBy {it.id}.filterNot(c.planner.profile::permits)
    val generatedDays=remember(template,c.planner.profile,plan.minutes) {
        template.prepare(c.planner.profile,c.catalog,plan.minutes)
    }
    EditFrame(if(previous==null)"创建训练计划" else "编辑训练计划",back,
        if(previous==c.active&&previous!=null)"保存修改" else if(enable)"保存并启用" else "保存计划",
        problem==null,problem,scroll=scroll,save={
            if(plan.changes.isNotEmpty() && previous!=null && plan.changesSchedule(previous)) replaceSchedule=true
            else save(plan)
        }) {
        SectionTitle("选择分化")
        Choices(c.templates.map {it.name},listOf(template.name)) { name ->
            val t=c.templates.first{it.name==name}
            if(t!=template) {
                val next=newPlan(t,c).copy(id=plan.id,start=plan.start,goal=plan.goal,minutes=plan.minutes,
                    weeks=plan.weeks,days=t.prepare(c.planner.profile,c.catalog,plan.minutes),
                    changes=plan.changes,pinned=plan.pinned)
                if(plan.days.isEmpty() || previous==null&&plan==initial) plan=next else replacement=next
            }
        }
        Caption(template.summary)
        if(restricted.isNotEmpty() && generatedDays==plan.days) {
            Caption("模板中有 ${restricted.size} 个动作受器械或避开清单限制。已优先替换为主练肌肉重合的动作，无法替换时会减少动作。请检查下方训练日。",color=Ember)
        }
        InputBox(plan.name,"计划名称"){ plan=plan.copy(name=it.take(30)) }
        DateRow("开始日期",plan.start){plan=plan.copy(start=it)}
        val length=listOf(4,8,12,0).associateBy {if(it==0)"长期" else "$it 周"}
        Choices(length.keys.toList(),length.filterValues {it==plan.weeks}.keys) {plan=plan.copy(weeks=length.getValue(it))}
        Schedule(plan){plan=it}
        SectionTitle("训练目标")
        Choices(Goals,listOf(plan.goal)){plan=plan.copy(goal=it)}
        SectionTitle("单次时长",if(template.days.isEmpty())"" else "重新生成动作"){
            replacement=plan.copy(days=generatedDays)
        }
        Choices(TrainingTimes.map{"$it 分钟"},listOf("${plan.minutes} 分钟")){
            val minutes=it.substringBefore(" ").toInt()
            plan=plan.copy(minutes=minutes,days=if(plan.days==generatedDays)template.prepare(c.planner.profile,c.catalog,minutes) else plan.days)
        }
        Caption("时长用于估算动作数量，手动编辑的内容会保留。模板只会用主练肌肉重合的动作替换受限动作。")
        SectionTitle("训练日","添加训练日"){variantB=false;editIndex=plan.days.size}
        plan.days.forEachIndexed { i,item ->
            CoachCard {
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Text("${i+1}   ${item.name}",Modifier.weight(1f),fontWeight=FontWeight.Bold,color=Ink)
                    if(i>0) LinkText("上移",color=Ink){plan=plan.copy(days=plan.days.reorder(i,i-1))}
                    if(i<plan.days.lastIndex) LinkText("下移",color=Ink){plan=plan.copy(days=plan.days.reorder(i,i+1))}
                    LinkText("删除",color=Muted){plan=plan.copy(days=plan.days.filterIndexed{idx,_->idx!=i})}
                }
                if(!item.rest) for (b in if(plan.alternate) listOf(false,true) else listOf(false)) {
                    val moves=if(b)item.b else item.a
                    val prefix=when { !plan.alternate->"";b->"B   ";else->"A   " }
                    ArrowRow(prefix+if(moves.isEmpty()) "缺少可用动作，请补充" else "${moves.size} 个动作   ·   ${moves.sumOf{it.sets}} 组",
                        moves.joinToString("、"){ c.index[it.id]?.name.orEmpty() },"编辑") { variantB=b;editIndex=i }
                }
            }
        }
        Row(horizontalArrangement=Arrangement.spacedBy(10.dp)){
            CoachButton("添加训练日",Modifier.weight(1f),Soft,Ink) { variantB=false;editIndex=plan.days.size }
            if(plan.rhythm==Rhythm.Exact) CoachButton("添加休息日",Modifier.weight(1f),Soft,Ink) {
                plan=plan.copy(days=plan.days+PlanDay("休息日",rest=true))
            }
        }
        if(problem==null) PlanPreview(c,plan)
        if(previous==null || previous!=c.active) {
            Row(verticalAlignment=Alignment.CenterVertically) {
                Text("保存后启用",Modifier.weight(1f),fontWeight=FontWeight.SemiBold,color=Ink)
                Switch(enable,{enable=it},colors=SwitchDefaults.colors(checkedTrackColor=Accent))
            }
        }
    }
}

internal fun <T> List<T>.reorder(from:Int,to:Int) = toMutableList().apply { add(to,removeAt(from)) }

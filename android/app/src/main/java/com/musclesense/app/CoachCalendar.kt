package com.musclesense.app

import android.app.DatePickerDialog
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate
import java.time.YearMonth

@Composable
private fun MonthGrid(c:CoachContext,selected:LocalDate,onSelect:(LocalDate)->Unit) {
    val month=YearMonth.from(selected)
    val pad=month.atDay(1).dayOfWeek.value-1
    val dates=(1..month.lengthOfMonth()).map(month::atDay)
    val history=c.log.history.map { it.date }.toSet()
    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically){
        LinkText("上月",color=Muted){onSelect(selected.minusMonths(1))}
        Text("${month.year} 年  ${month.monthValue} 月",Modifier.weight(1f),textAlign=TextAlign.Center,
            color=Ink,fontWeight=FontWeight.Bold,fontSize=19.sp)
        LinkText("下月",color=Muted){onSelect(selected.plusMonths(1))}
    }
    Row(Modifier.fillMaxWidth()) {
        DaysCn.forEach { day->Text(day,Modifier.weight(1f),color=Muted,fontSize=13.sp,textAlign=TextAlign.Center) }
    }
    Column(verticalArrangement=Arrangement.spacedBy(3.dp)) {
        repeat((dates.size+pad+6)/7) { row ->
            Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(3.dp)){
                repeat(7) { col ->
                    val date=dates.getOrNull(row*7+col-pad)
                    if(date==null) Spacer(Modifier.weight(1f))
                    else {
                        val entry=c.active?.entry(date)
                        val live=c.current?.date==date
                        val done=date in history
                        val missed=entry?.train==true && date<c.today
                        val label=when {
                            live->"进行中"
                            done->"已练"
                            entry==null -> ""
                            entry.skipped->"跳过"
                            entry.rest->"休息"
                            missed->"未练"
                            else ->entry.name.take(3)
                        }
                        val picked=date==selected
                        val fill=when {
                            picked->Night
                            live||done->Mist
                            entry?.train==true&&!missed->Peach
                            else->Color.White
                        }
                        val color=when{
                            picked->Color.White
                            live||done->Leaf
                            entry?.train==true&&!missed->Ember
                            else->Muted
                        }
                        val shape=RoundedCornerShape(12.dp)
                        Column(Modifier.weight(1f).clip(shape).background(fill)
                            .then(if(date==c.today) Modifier.border(1.5.dp,Accent,shape) else Modifier)
                            .selectable(picked){onSelect(date)}.semantics{contentDescription=date.label()+" "+label}
                            .heightIn(min=46.dp).padding(vertical=3.dp),
                            horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.Center) {
                            Text(date.dayOfMonth.toString(),fontSize=15.sp,lineHeight=19.sp,
                                color=if(picked)Color.White else Ink,fontWeight=FontWeight.SemiBold)
                            Text(label,fontSize=10.sp,lineHeight=14.sp,color=color,maxLines=1)
                        }
                    }
                }
            }
        }
    }
    val count=dates.count{it in history}
    Caption("本月已练 $count 天  ·  橙框为今天  ·  绿色为已练或进行中")
}

@Composable
internal fun CalendarPage(c:CoachContext,selected:LocalDate,onSelect:(LocalDate)->Unit) {
    val context=LocalContext.current
    val plan=c.active
    val entry=plan?.entry(selected)
    val locks=plan?.let(c.log::locks).orEmpty()
    val protected=selected in locks
    val records=c.recorded(selected)
    val running=c.current?.date==selected
    var pending by rememberSaveable(plan?.id,selected) { mutableStateOf<Change?>(null) }
    var note by rememberSaveable(plan?.id,selected) { mutableStateOf("") }
    fun change(action:Change){
        if(plan==null)return
        val result=plan.adjusted(action,locks)
        if(result==plan) note="不能调整此日期，请确认日期位于计划内且尚未开始。"
        else {
            c.planner.put(result)
            note="日历已更新"
        }
    }
    pending?.let { action->
        val hint=when(action.operation){
            Adjustment.Swap -> "交换 ${action.from} 与 ${action.to} 的安排，其他日期保持不变。"
            Adjustment.Delay -> "从 ${action.from} 开始的安排依次后移一天，已记录、进行中的训练日期保持不变。"
            Adjustment.Set -> "只更改 ${action.from} 的安排，后续排期保持不变。"
        }
        ConfirmPrompt("调整日历？",hint,"确认调整",{pending=null}){change(action)}
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal=20.dp).padding(bottom=24.dp),
        verticalArrangement=Arrangement.spacedBy(10.dp)){
        HabitHeader("训练日历","回到今天"){onSelect(c.today)}
        MonthGrid(c,selected,onSelect)
        HorizontalDivider(color=DividerColor)
        val undo=plan?.takeIf { it.changes.isNotEmpty() }?.let{it.undo(locks)}
        SectionTitle(selected.label(),if(undo!=null && undo!=plan)"撤销上次调整" else ""){
            undo?.let { c.planner.put(it);note="已撤销上次调整" }
        }
        if(note.isNotEmpty()) Caption(note,color=Ember)
        if(running) ActiveSessionCard(c)
        records.forEach { RecordLink(c,it) }
        if(plan==null) {
            CoachCard{
                Text("还没有启用计划",fontSize=17.sp,fontWeight=FontWeight.SemiBold,color=Ink)
                Caption("启用计划后可查看每天的训练项目和休息安排。")
                CoachButton("前往私教"){c.selectTab(Tab.Coach)}
            }
        } else if(entry==null) {
            ArrowRow(plan.name,"所选日期不在计划范围内，开始日为 ${plan.start}","查看"){onSelect(plan.start)}
        } else {
            val status=when {
                protected && running->"进行中"
                protected->"已记录"
                entry.skipped->"已跳过"
                entry.rest->"休息"
                selected<c.today->"未完成"
                selected==c.today->"今日"
                else->"待训练"
            }
            CoachCard {
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(5.dp)){
                        Caption(plan.name+"  ·  "+plan.frequency())
                        Text(entry.name,color=Ink,fontSize=19.sp,fontWeight=FontWeight.Bold)
                    }
                    if(protected) TinyTag(status,Mist,Leaf) else TinyTag(status)
                }
                if(entry.train) Caption("${entry.moves.size} 个动作   ·   ${entry.totalSets} 组")
                if(protected) Caption("这个日期已有训练，计划调整不会改变本次记录。")
                else if(selected==c.today && entry.train && c.current==null)
                    CoachButton("开始训练"){c.begin(entry.name,entry.moves,true)}
            }
            if(!protected){
                Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween){
                    LinkText("调整当天",onClick=c.adjust)
                    LinkText("交换日期",color=Ink){
                        DatePickerDialog(context,{_,y,m,d->
                            val dest=LocalDate.of(y,m+1,d)
                            when {
                                dest==selected->note="请选择另一天"
                                dest in locks->note="这天已有训练，请选择其他日期。"
                                plan.entry(dest)==null->note="日期超出当前计划范围。"
                                else->pending=Change(Adjustment.Swap,selected,dest)
                            }
                        },selected.year,selected.monthValue-1,selected.dayOfMonth).show()
                    }
                    if(entry.train) {
                        LinkText("顺延",color=Ink){pending=Change(Adjustment.Delay,selected)}
                        LinkText("跳过",color=Ink){pending=Change(Adjustment.Set,selected,
                            value=entry.copy(skipped=true))}
                        LinkText("休息",color=Ink){pending=Change(Adjustment.Set,selected,value=Routine.Rest)}
                    }
                }
            }
            if(entry.train) MovementList(c,entry.moves)
        }
    }
}

@Composable
internal fun DateEditor(c:CoachContext,selected:LocalDate,close:()->Unit) {
    val plan=c.active ?: return
    val entry=plan.entry(selected) ?: return
    val initial=if(entry.rest) Routine("临时训练") else entry.copy(skipped=false)
    RoutineEditor(c,initial,"调整当天","仅保存到 ${selected.monthValue} 月 ${selected.dayOfMonth} 日",close) {
        c.planner.put(plan.adjusted(Change(Adjustment.Set,selected,value=it),c.log.locks(plan)))
        close()
    }
}

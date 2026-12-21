package com.musclesense.app

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate

internal data class StrengthMark(val date:LocalDate,val set:WorkoutSet) {
    private val loaded get()=set.kg>0 && !set.timed && !set.exerciseId.contains("assisted")
    fun relative(weight:Double?):Double? =
        if(loaded && weight!=null && weight>0) set.kg/weight else null
    val estimatedMax:Double? get()=if(loaded && set.rpe==10 && set.reps in 2..10)
        set.kg*(1+set.reps/30.0) else null
}

internal fun TrainingPlan.completion(start:LocalDate,end:LocalDate,rows:List<WorkoutRecord>):Pair<Int,Int> {
    // Called with closed, non-future weekly or monthly windows.
    val days=rows.filter { it.planId==id && it.totalSets>0 && it.completed && it.finishedAt!=null }
        .mapTo(hashSetOf()){it.date}
    var date=start
    var count=0
    var finished=0
    while(date<=end) {
        if(entry(date)?.train==true) {
            count++
            if (date in days) finished++
        }
        date=date.plusDays(1)
    }
    return finished to count
}


internal fun List<WorkoutRecord>.strengthMarks():Map<String,StrengthMark> {
    val marks=linkedMapOf<String,StrengthMark>()
    for (r in this) for (m in r.moves) for (s in m.sets) {
        if(!s.done || s.kind==WARMUP) continue
        val best=marks[s.exerciseId]?.set
        if(best==null || s.kg>best.kg || s.kg==best.kg && s.reps>best.reps)
            marks[s.exerciseId]=StrengthMark(r.date,s)
    }
    return marks
}

internal fun List<WorkoutRecord>.primaryCounts(catalog:Map<String,Exercise>):Map<Int,Int> {
    val counts=mutableMapOf<Int,Int>()
    for (r in this) for(m in r.moves) for(s in m.sets) {
        if(!s.done || s.kind==WARMUP)continue
        for (id in catalog[s.exerciseId]?.primaryIds.orEmpty().distinct())
            counts[id]=(counts[id] ?: 0)+1
    }
    return counts
}

@Composable
internal fun TrainingProgress(c:CoachContext,back:()->Unit) {
    var period by rememberSaveable { mutableStateOf("按周") }
    var offset by rememberSaveable { mutableIntStateOf(0) }
    val week=period=="按周"
    val start=if(week)c.today.minusDays(c.today.dayOfWeek.value-1L).plusWeeks(offset.toLong())
        else c.today.withDayOfMonth(1).plusMonths(offset.toLong())
    val end=if(week)start.plusDays(6) else start.plusMonths(1).minusDays(1)
    val until=minOf(end,c.today)
    val rows=remember(c.log.history,start,until){ c.log.history.filter { it.date in start..until } }
    val progress=remember(c.active,start,until,rows) { c.active?.completion(start,until,rows) }
    val weights=remember(c.bodyStore.records) {
        c.bodyStore.records.asReversed().mapNotNull { r -> r.values["weight"]?.let{ r.date to it } }.toMap()
    }
    val counts=remember(rows){ rows.primaryCounts(c.index) }
    val best=remember(c.log.history){ c.log.history.strengthMarks() }
    var selected by rememberSaveable { mutableIntStateOf(0) }
    var model by rememberSaveable {mutableStateOf(c.model)}
    val highest=counts.values.maxOrNull() ?: 1
    val highlighted=counts.filterValues{ it*2>=highest }.keys
    val other=counts.keys-highlighted
    val sessions=rows.filter { it.totalSets>0 }
    Column(Modifier.fillMaxSize()) {
        PageHeader("训练进步",back)
        LazyColumn(Modifier.fillMaxSize(),verticalArrangement=Arrangement.spacedBy(12.dp),
            contentPadding=PaddingValues(start=20.dp,end=20.dp,top=6.dp,bottom=30.dp)) {
            item {
                Choices(listOf("按周","按月"),listOf(period)) {period=it;selected=0;offset=0}
                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically,
                    horizontalArrangement=Arrangement.SpaceBetween) {
                    LinkText(if(week)"上周" else "上月"){offset--;selected=0}
                    Text("$start – $end",fontSize=14.sp,color=Ink,fontWeight=FontWeight.Medium)
                    if(offset<0) LinkText(if(week)"下周" else "下月"){offset++;selected=0}
                    else Caption(if(week)"本周" else "本月")
                }
            }
            item {
                CoachCard {
                    Row(Modifier.fillMaxWidth()) {
                        CoachMetric("训练天数",sessions.map {it.date}.distinct().size.toString(),"天",Modifier.weight(1f))
                        CoachMetric("完成组数",sessions.sumOf{it.totalSets}.toString(),"组",Modifier.weight(1f))
                        CoachMetric("累计时长",(sessions.sumOf { it.seconds }/60).toString(),"分钟",Modifier.weight(1f))
                    }
                    HorizontalDivider(color=DividerColor)
                    if(progress!=null && progress.second>0) {
                        val (done,count)=progress
                        Text("到期课程完成率  ${done*100/count}%   ·   $done/$count 次",color=Ink,fontWeight=FontWeight.SemiBold)
                        Caption("仅统计当前计划中已到期且全部完成的训练日。")
                    }
                    Caption("负重容量   ${bodyNumber(sessions.sumOf{it.kg})} kg·次   ·   共 ${sessions.size} 次训练")
                }
            }
            if(sessions.isEmpty()) item { Caption("这个时间段暂无记录。保存训练后可查看主练肌群。") }
            else if (counts.isNotEmpty()) item {
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Text("主练肌群分布",Modifier.weight(1f),color=Ink,fontSize=18.sp,fontWeight=FontWeight.Bold)
                    ModelPicker(model){model=it}
                }
                Spacer(Modifier.height(8.dp))
                AtlasSurface(model,Modifier.fillMaxWidth().height(310.dp),primaryOverride=highlighted.toList(),
                    secondaryOverride=other.toList(),onPick={selected=it})
                if(selected!=0) Text("${c.muscles.find{it.id==selected}?.name.orEmpty()}   ·   ${counts[selected]?:0} 组",
                    Modifier.padding(top=8.dp),color=Ink,fontWeight=FontWeight.Bold)
                Caption("橙红为组数达到最高项一半及以上的肌群，金色为其他已训练肌群。按每组涉及的主练肌肉分别计数，排除热身组。")
            }
            items(counts.entries.sortedByDescending { it.value }.take(8)) { (id,n)->
                Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                    Text(c.muscles.find { it.id==id }?.name.orEmpty(),Modifier.weight(1f),fontSize=14.sp,color=Ink)
                    LinearProgressIndicator(progress={n.toFloat()/highest},modifier=Modifier.weight(1.25f))
                    Caption("$n 组")
                }
            }
            if(best.isNotEmpty()) item {
                SectionTitle("个人纪录  ·  全部时间")
                Caption("同动作优先比较重量，再比较次数或秒数。排除热身和未完成组。")
                Caption("相对负重按同日体重计算。仅对标记 RPE 10 的 2 至 10 次负重组使用 Epley 公式估算 1RM，排除助力和计时动作。")
            }
            items(best.toList(),key={it.first}) { (id,mark)->
                val s=mark.set
                val kg=if(s.kg>0) bodyNumber(s.kg)+" kg × " else ""
                val dose=kg+s.reps+if(s.timed)" 秒" else " 次"
                val e=c.index[id]
                if(e!=null) {
                    Row(Modifier.fillMaxWidth().clickable {c.showMove(e.id)},verticalAlignment=Alignment.CenterVertically,
                        horizontalArrangement=Arrangement.spacedBy(10.dp)) {
                        ExercisePreview(e,c.model,52.dp)
                        Column(Modifier.weight(1f)) {
                            Text(e.name,color=Ink,fontWeight=FontWeight.Medium)
                            Caption(mark.date.toString())
                            mark.relative(weights[mark.date])?.let { ratio ->
                                Caption("相对负重 ${bodyNumber(ratio)} 倍",color=Leaf)
                            }
                            mark.estimatedMax?.let { estimated ->
                                Caption("估算 1RM  ${bodyNumber(kotlin.math.round(estimated*10)/10)} kg",color=Leaf)
                            }
                        }
                        TinyTag(dose)
                    }
                }
            }
        }
    }
}

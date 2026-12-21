package com.musclesense.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.*
import java.io.Serializable

internal fun BodyRecord.snap(profile:Profile, today:LocalDate): BodyRecord {
    // Without a birth date, a current age is only reliable for a measurement taken today.
    val age=if(profile.birthDate.isNotBlank() || date==today) profile.effectiveAge(date) else null
    return if(snapshot!=null) this else copy(snapshot=BodySnapshot(
        profile.height.toDoubleOrNull(),profile.gender,age,profile.activity.toDoubleOrNull()))
}

internal fun BodyRecord.shortText(metrics:List<BodyMetric>): String {
    val common=listOf("weight","fatPct","muscle","waist")
    val valuesText=metrics.filter{it.id in values}.sortedBy{common.indexOf(it.id).let{n->if(n<0)100 else n}}
        .take(3).map { it.name+" "+bodyNumber(values.getValue(it.id))+" "+it.unit }
    return (valuesText + extras.take(3).map { it.name+" "+bodyNumber(it.value)+" "+it.unit })
        .take(2).joinToString("   ·   ")
}

private fun BodyStore.latest(id: String) = records.firstOrNull { it.values[id]!=null }

@Composable
internal fun BodyEntry(c:CoachContext) {
    val records=c.bodyStore.records
    Column(verticalArrangement=Arrangement.spacedBy(8.dp)) {
        SectionTitle("身体数据","查看全部") { c.body("home") }
        CoachCard(Modifier.clickable { c.body("home") }) {
            if(records.isEmpty()) {
                Text("开始记录身体变化",color=Ink,fontSize=17.sp,fontWeight=FontWeight.Bold)
                Caption("支持体成分、围度、骨密度、心肺和化验数据，可导入健身房或医院的报告。")
            } else {
                Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                    for(id in listOf("weight","fatPct","muscle")) {
                        val metric=c.bodyStore.metrics.find{it.id==id} ?: continue
                        val rec=c.bodyStore.latest(id)
                        Column(Modifier.weight(1f)) {
                            Caption(metric.name+" / "+metric.unit)
                            Text(rec?.values?.get(id)?.let(::bodyNumber) ?: "—",color=Ink,fontSize=23.sp,fontWeight=FontWeight.Bold)
                            Caption(rec?.date?.toString() ?: "暂无记录")
                        }
                    }
                }
                HorizontalDivider(color=DividerColor)
                Caption("共 ${records.size} 条体测记录，查看详情和趋势")
            }
        }
        Row(horizontalArrangement=Arrangement.spacedBy(10.dp)) {
            CoachButton("记录体测",Modifier.weight(1f)) { c.body("new") }
            CoachButton("导入报告",Modifier.weight(1f),bg=Peach,fg=Ember){ c.body("import") }
        }
    }
}

@Composable
internal fun BodyCoachSummary(c: CoachContext) {
    val p=c.planner.profile
    val store=c.bodyStore
    val w=store.latest("weight")
    val fat=store.latest("fatPct")
    if (w==null && fat==null && p.goalWeight.isBlank() && p.goalFat.isBlank()) return
    CoachCard(color=Mist) {
        Row(verticalAlignment=Alignment.CenterVertically) {
            Text("目标跟踪",Modifier.weight(1f),fontSize=17.sp,fontWeight=FontWeight.Bold,color=Ink)
            LinkText("查看体测",color=Leaf) { c.body("home") }
        }
        for ((id,name,target) in listOf(Triple("weight","体重",p.goalWeight),Triple("fatPct","体脂率",p.goalFat))) {
            val row=if(id=="weight") w else fat
            val unit=if(id=="weight") " kg" else "%"
            if(row==null && target.isBlank()) continue
            val value=row?.values?.get(id)
            val actual=if(value==null) "未测量" else bodyNumber(value)+unit
            Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                Text("$name   $actual",Modifier.weight(1f),color=Ink,fontWeight=FontWeight.SemiBold)
                Text(if(target.isNotBlank()) "目标  $target$unit" else row?.date?.toString().orEmpty(),color=Leaf)
            }
            if (value!=null && target.isNotBlank()) {
                val diff=value-(target.toDoubleOrNull()?:value)
                val gap=if(diff==0.0) "与目标相同" else (if(diff>0)"高于" else "低于")+"目标 "+bodyNumber(kotlin.math.abs(diff))+(if(id=="weight")" kg" else " 个百分点")
                Caption("${row.date}   ·   $gap")
            }
        }
        Caption("按各项最近一次记录显示，训练负重由你设置。")
    }
}

@Composable
internal fun BodyHub(c:CoachContext,start:String,close:()->Unit) {
    var page by rememberSaveable { mutableStateOf(start) }
    var selected by rememberSaveable { mutableStateOf("") }
    var message by rememberSaveable { mutableStateOf("") }
    val holder=rememberSaveableStateHolder()
    val store=c.bodyStore
    val record=store.records.find { it.id==selected }
    val home={ page="home" }
    val back:()->Unit={
        when(page) {
            "home","progress" -> close()
            "edit" -> page="detail"
            else -> home()
        }
    }
    BackHandler(onBack=back)
    val showRecord:(String)->Unit={ selected=it; page="detail" }
    when {
        page=="progress" -> TrainingProgress(c,close)
        store.error!=null -> Column {
            PageHeader("身体数据",close)
            Caption(store.error.orEmpty(),Modifier.padding(20.dp),Ember)
        }
        page=="new" || page=="tape" || page=="edit" && record!=null -> {
            BodyEditor(c,record.takeIf { page=="edit" },page=="tape",back) { saved ->
                showRecord(saved.id)
            }
        }
        page=="detail" && record!=null -> BodyDetail(c,record,back,edit={ page="edit" }) {
            message="已删除体测记录"
            home()
        }
        page=="import" || page=="export" -> BodyImport(c,back,manual={ page="new" },exportFirst=page=="export") { count ->
            message="已导入 $count 条体测记录"
            home()
        }
        else -> holder.SaveableStateProvider("home") {
            Column(Modifier.fillMaxSize()) {
                PageHeader("身体数据",close) { if(store.records.isNotEmpty()) LinkText("导出") { page="export" } }
                LazyColumn(Modifier.fillMaxWidth(),verticalArrangement=Arrangement.spacedBy(13.dp),
                    contentPadding=PaddingValues(start=20.dp,end=20.dp,bottom=24.dp,top=6.dp)) {
                    if(message.isNotEmpty()) item {
                        Row(Modifier.fillMaxWidth().clip(Shape16).background(Mist).padding(horizontal=12.dp),
                            verticalAlignment=Alignment.CenterVertically) {
                            Caption(message,Modifier.weight(1f),Leaf)
                            LinkText("知道了",color=Leaf){message=""}
                        }
                    }
                    item {
                        Row(horizontalArrangement=Arrangement.spacedBy(10.dp)) {
                            CoachButton("记录体测",Modifier.weight(1f)){page="new"}
                            CoachButton("导入报告",Modifier.weight(1f),bg=Peach,fg=Ember){page="import"}
                        }
                    }
                    if(store.records.isNotEmpty()) item { BodyTrends(store) }
                    else item { ProfileEstimates(c) }
                    item {
                        CoachCard(Modifier.clickable{page="tape"}) {
                            Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                                LineIcon(Symbol.Cube,Ember,26.dp)
                                Column(Modifier.weight(1f)) {
                                    Text("3D 围度记录",fontWeight=FontWeight.SemiBold,color=Ink)
                                    Caption("点选部位，分别记录左右围度")
                                }
                                LineIcon(Symbol.Chevron,Muted,18.dp)
                            }
                        }
                    }
                    item { SectionTitle("体测历史  ·  ${store.records.size} 条") }
                    if(store.records.isEmpty()) item {
                        Caption("还没有测量记录。同一指标至少记录两次，就能看到变化趋势。体测保存在本机，建议定期导出备份。")
                    }
                    items(store.records,key={it.id}) { item ->
                        ArrowRow(item.date.toString()+"   ·   "+item.source.ifBlank { "手动记录" },
                            item.shortText(store.metrics),"${item.values.size+item.extras.size} 项"){showRecord(item.id)}
                        HorizontalDivider(color=DividerColor)
                    }
                }
            }
        }
    }
}

@Composable
private fun ProfileEstimates(c:CoachContext) {
    val p=c.planner.profile
    val weight=p.weight.toDoubleOrNull()?.takeIf { it>0 }
    val row=BodyRecord(date=c.today,values=weight?.let { mapOf("weight" to it) }.orEmpty()).snap(p,c.today)
    val derived=bodyDerived(row)
    CoachCard(color=Night) {
        TinyTag("当前档案",Color(0xff40332d),Color(0xffffb092))
        if(weight!=null) {
            Text(bodyNumber(weight)+" kg",color=Color.White,fontSize=28.sp,fontWeight=FontWeight.Bold)
            if(derived.isNotEmpty()) {
                for(m in c.bodyStore.metrics.filter { it.id in derived }) {
                    Text("${m.name}   ${bodyNumber(derived.getValue(m.id))} ${m.unit}",color=Color.White)
                }
                Caption("基于档案估算，未写入体测历史。",color=Color.LightGray)
            }
        } else {
            Text("把报告变成可追踪的数据",color=Color.White,fontSize=20.sp,fontWeight=FontWeight.Bold)
            Caption("记录体重、体脂、肌肉、围度、心肺和化验指标，按项目回看变化。",color=Color.LightGray)
        }
    }
}

private data class TrendKey(val name:String,val unit:String,val id:String?,val estimated:Boolean=false):Serializable {
    val title get()=name + (if(estimated)" · 估算" else "") + (if(unit.isBlank() || unit=="比值") "" else "  ($unit)")
}
private data class TrendDot(val date:LocalDate,val value:Double,val source:String)

@Composable
private fun BodyTrends(store:BodyStore) {
    val data=remember(store.records) {
        val index=store.metrics.associateBy { it.id }
        val output=linkedMapOf<TrendKey,MutableList<TrendDot>>()
        fun add(key:TrendKey,r:BodyRecord,value:Double) {
            output.getOrPut(key){mutableListOf()}.add(TrendDot(r.date,value,r.source.ifBlank { "手动记录" }))
        }
        for(r in store.records.asReversed()) {
            for((id,v) in r.values) index[id]?.let { m ->add(TrendKey(m.name,m.unit,id),r,v) }
            for((id,v) in bodyDerived(r)) index[id]?.let { m->add(TrendKey(m.name,m.unit,id,true),r,v) }
            for(x in r.extras) add(TrendKey(x.name,x.unit,null),r,x.value)
        }
        output
    }
    val keys=remember(data) {
        data.keys.sortedWith(compareBy<TrendKey> { it.estimated }.thenBy { k ->
            store.metrics.indexOfFirst { it.id==k.id }.let{ if(it<0) Int.MAX_VALUE else it }
        })
    }
    if(keys.isEmpty()) return
    var selection by rememberSaveable { mutableStateOf<TrendKey?>(null) }
    val key=selection?.takeIf { it in keys } ?: keys.firstOrNull{it.id=="weight"} ?: keys.first()
    var open by remember { mutableStateOf(false) }
    var source by rememberSaveable { mutableStateOf("") }
    val all=data.getValue(key)
    val sources=all.map { it.source }.distinct()
    val rows=all.filter { source.isBlank() || source !in sources || it.source==source }
    val first=rows.first()
    val last=rows.last()
    val diff=last.value-first.value
    CoachCard(color=Night) {
        Row(verticalAlignment=Alignment.CenterVertically) {
            Text(key.title,Modifier.weight(1f),fontWeight=FontWeight.SemiBold,color=Color.White)
            LinkText("切换指标",color=Color(0xffffb092)) { open=true }
        }
        Row(verticalAlignment=Alignment.CenterVertically) {
            Text(bodyNumber(last.value),Modifier.weight(1f),fontSize=31.sp,fontWeight=FontWeight.Bold,color=Color.White)
            if(rows.size>1) TinyTag("较首次  "+(if(diff>0)"+" else "")+bodyNumber(diff)+" "+(if(key.unit=="%") "百分点" else key.unit))
        }
        if(rows.size>1) {
            val low=rows.minOf{it.value}
            val span=(rows.maxOf{it.value}-low).takeIf{it>0}
            Canvas(Modifier.fillMaxWidth().height(106.dp).semantics {
                contentDescription="${rows.size} 条记录，从 ${first.value} 到 ${last.value} ${key.unit}"
            }) {
                val inset=6.dp.toPx()
                val points=rows.mapIndexed { i,p ->
                    val t=if(first.date==last.date) i.toDouble()/rows.lastIndex else
                        (p.date.toEpochDay()-first.date.toEpochDay()).toDouble()/(last.date.toEpochDay()-first.date.toEpochDay())
                    val frac=span?.let{(p.value-low)/it} ?: .5
                    Offset(inset+(size.width-2*inset)*t.toFloat(),size.height-inset-(size.height-2*inset)*frac.toFloat())
                }
                repeat(3) {
                    val y=inset+(size.height-2*inset)*it/2
                    drawLine(Color.White.copy(alpha=.12f),Offset(0f,y),Offset(size.width,y))
                }
                val line=Path().apply { moveTo(points.first().x,points.first().y); points.drop(1).forEach{lineTo(it.x,it.y)} }
                drawPath(line,Accent,style=Stroke(2.5.dp.toPx()))
                line.lineTo(points.last().x,size.height);line.lineTo(points.first().x,size.height);line.close()
                drawPath(line,Brush.verticalGradient(listOf(Accent.copy(alpha=.27f),Color.Transparent)))
                if(points.size<35) points.forEach{drawCircle(Accent,3.dp.toPx(),it)}
                drawCircle(Color.White,4.dp.toPx(),points.last())
            }
            Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
                Caption(first.date.toString(),color=Color.LightGray)
                Caption(last.date.toString(),color=Color.LightGray)
            }
        } else Caption("${last.date}   再记录一次即可显示趋势",color=Color.LightGray)
        if(sources.size>1) {
            Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                for(s in listOf("")+sources) {
                    LinkText(s.ifEmpty{"全部来源"},color=if(s==source || source !in sources && s=="")Color(0xffffb092) else Color.LightGray) {source=s}
                }
            }
        } else Caption("${last.source}   ·   ${rows.size} 次记录",color=Color.LightGray)
    }
    if(open) AlertDialog(onDismissRequest={open=false},containerColor=Color.White,
        title={Text("选择趋势指标")},text={
            LazyColumn(Modifier.heightIn(max=400.dp)) {
                items(keys) { k->
                    ArrowRow(k.title,value="${data.getValue(k).size} 次"){selection=k;source="";open=false}
                }
            }
        },confirmButton={LinkText("关闭"){open=false}})
}

@Composable
internal fun BodyValues(record:BodyRecord,metrics:List<BodyMetric>,showEstimates:Boolean) {
    val groups=metrics.filter{it.id in record.values}.groupBy{it.group}
    for((group,items) in groups) {
        Text(group,color=Muted,fontSize=13.sp,fontWeight=FontWeight.Medium)
        for(m in items) BodyValueRow(m.name,record.values.getValue(m.id),m.unit)
    }
    if(record.extras.isNotEmpty()) {
        Caption("自定义")
        for(e in record.extras) BodyValueRow(e.name,e.value,e.unit)
    }
    if(showEstimates) {
        val estimates=bodyDerived(record)
        if(estimates.isNotEmpty()) {
            HorizontalDivider(color=DividerColor)
            TinyTag("计算与估算")
            for(m in metrics.filter{it.id in estimates}) BodyValueRow(m.name,estimates.getValue(m.id),m.unit)
            Caption("以本次数据和保存时的档案为准。估算值不用于诊断，也不覆盖报告原值。")
        }
    }
}

@Composable
private fun BodyValueRow(name:String,value:Double,unit:String) {
    Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(10.dp)) {
        Text(name,Modifier.weight(1f),color=Ink,fontSize=15.sp)
        Text(bodyNumber(value)+(if(unit=="比值") "" else " "+unit),color=Ink,fontSize=16.sp,fontWeight=FontWeight.SemiBold)
    }
}

@Composable
private fun BodyDetail(c:CoachContext,record:BodyRecord,back:()->Unit,edit:()->Unit,deleted:()->Unit) {
    var confirm by rememberSaveable { mutableStateOf(false) }
    var error by rememberSaveable { mutableStateOf("") }
    val context=LocalContext.current
    if(confirm) ConfirmPrompt("删除体测记录？","本次读数和对应报告原件将从本机删除，无法恢复。","删除",{confirm=false}) {
        val failure=c.bodyStore.remove(record.id)
        if(failure==null) { removeAttachment(context,record.id); deleted() } else error=failure
    }
    Column {
        PageHeader("体测详情",back) { LinkText("编辑",onClick=edit) }
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal=20.dp,vertical=12.dp),
            verticalArrangement=Arrangement.spacedBy(14.dp)) {
            Text(record.date.toString(),color=Ink,fontSize=24.sp,fontWeight=FontWeight.Bold)
            Caption(record.source.ifBlank{"手动记录"})
            if(record.note.isNotBlank()) Text(record.note,color=Ink)
            AttachmentView(record.id)
            CoachCard { BodyValues(record,c.bodyStore.metrics,true) }
            if(error.isNotEmpty()) Caption(error,color=Ember)
            CoachButton("删除记录",bg=Peach,fg=Ember){confirm=true}
        }
    }
}

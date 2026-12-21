package com.musclesense.app

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.io.Serializable

private data class CustomReading(val name:String="",val value:String="",val unit:String=""):Serializable
private fun Double.precise() = java.math.BigDecimal.valueOf(this).stripTrailingZeros().toPlainString()
private fun String.reading() = replace(',','.').toDoubleOrNull()?.takeIf { it.isFinite() }

@Composable
internal fun BodyEditor(c:CoachContext,original:BodyRecord?,tape:Boolean,back:()->Unit,saved:(BodyRecord)->Unit) {
    val ctx=LocalContext.current
    val store=c.bodyStore
    val metrics=store.metrics
    val p=c.planner.profile
    val row=rememberSaveable { original ?: BodyRecord(date=c.today,source="手动记录") }
    var date by rememberSaveable { mutableStateOf(row.date) }
    var source by rememberSaveable { mutableStateOf(row.source) }
    var note by rememberSaveable { mutableStateOf(row.note) }
    val initial=remember(row) {row.values.mapValues { it.value.precise() }}
    var fields by rememberSaveable { mutableStateOf(initial) }
    val custom=remember(row) {row.extras.map { CustomReading(it.name,it.value.precise(),it.unit) }}
    var additional by rememberSaveable { mutableStateOf(custom) }
    var error by rememberSaveable { mutableStateOf("") }
    var token by rememberSaveable { mutableStateOf<String?>(null) }
    var section by rememberSaveable { mutableStateOf(if(tape)"围度" else "基础") }
    var search by rememberSaveable {mutableStateOf("")}
    var savingReport by remember {mutableStateOf(false)}
    val changed=date!=row.date || source!=row.source || note!=row.note || fields!=initial || additional!=custom || token!=null
    val exit=discardEdits(changed){clearStage(ctx,token);back()}
    val metricGroups=metrics.groupBy { it.group }
    val category=metricGroups.keys+"自定义"
    val inputCount=fields.size+additional.count{it.value.isNotBlank()}
    val entries=fields.mapNotNull{(k,v)->v.reading()?.let{k to it}}.toMap()
    val extras=additional.mapNotNull{ x->
        x.value.reading()?.let { BodyExtra(x.name.trim(),it,x.unit.trim()) }
    }
    val reading=row.copy(date=date,source=source.trim(),note=note.trim(),values=entries,extras=extras,
        snapshot=row.snapshot?.takeIf {date==row.date}).snap(p,c.today)
    val problem=when{
        fields.size!=entries.size -> {
            val id=fields.keys.first{it !in entries}
            (metrics.firstOrNull{it.id==id}?.name.orEmpty())+"请填写有效数值。"
        }
        additional.size!=extras.size ->"请填写自定义指标的数值，或移除空白项目。"
        else ->store.validate(reading)
    }
    val update:(BodyMetric,String)->Unit={metric,value->
        if(value.length<=20) fields=if(value.isBlank()) fields-metric.id else fields+(metric.id to value)
        error=""
    }
    val scroll=rememberScrollState()
    EditFrame(if(original==null)"记录体测" else "编辑体测",exit,
        if(inputCount>0)"保存 $inputCount 项数据" else "保存体测",
        allowed=problem==null && !savingReport,
        hint=if(error.isNotEmpty()) error else problem?.takeIf{inputCount>0 || additional.isNotEmpty()},scroll=scroll,
        save={
            val issue=commitWithAttachment(ctx,row.id,token){store.save(reading)}
            if(issue==null) saved(reading) else error=issue
        }) {
        DateRow("测量日期",date){date=it;error=""}
        if(!tape) {
            InputBox(source,"记录来源，如医院或健身房"){source=it.take(100)}
            AttachmentView(row.id,token,{token=it},{savingReport=it})
            HorizontalDivider(color=DividerColor)
        }
        SectionTitle("测量项目",if(tape)"" else if(section=="围度")"返回基础" else "3D 记录围度") {
            search="";section=if(section=="围度") "基础" else "围度"
        }
        if(!tape) {
            InputBox(search,"搜索项目，如体脂率、LDL、T 值") { search=it }
            if(search.isBlank()) {
                Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(7.dp)) {
                    for(name in category) {
                        val count=if(name=="自定义") extras.size else metricGroups[name].orEmpty().count{it.id in fields}
                        val selected=section==name
                        Text(name+(if(count>0)" $count" else ""),
                            Modifier.clip(Shape16).background(if(selected) Night else Soft).clickable{section=name}
                                .padding(horizontal=14.dp,vertical=12.dp),
                            color=if(selected) Color.White else Ink,fontWeight=FontWeight.SemiBold,fontSize=14.sp)
                    }
                }
                if(section=="基础") Caption("可横滑查看体成分、化验、骨密度等分类。只填写测得的项目即可。")
            }
        }
        if(search.isNotBlank()) {
            val matching=metrics.filter{m ->
                (listOf(m.id,m.name,m.group)+m.aliases).any {it.contains(search.trim(),ignoreCase=true)}
            }
            if (matching.isEmpty()) {
                Caption("没有精确匹配的项目，请核对名称或手动添加。")
                LinkText("添加自定义指标") {
                    section="自定义";additional=additional+CustomReading(name=search.take(40));search=""
                }
            } else EntryFields(matching,fields,update)
        } else if(section=="围度") {
            TapePicker(c,metrics,fields,update)
        } else if(section=="自定义") {
            Caption("仅保存数值，自定义指标请按报告原单位填写。")
            additional.forEachIndexed { index,item->
                fun amend(updated:CustomReading){additional=additional.toMutableList().apply{set(index,updated)};error=""}
                CoachCard {
                    Row(verticalAlignment=Alignment.CenterVertically) {
                        Text("项目 ${index+1}",Modifier.weight(1f),color=Ink,fontWeight=FontWeight.SemiBold)
                        LinkText("移除"){additional=additional.filterIndexed{i,_->i!=index};error=""}
                    }
                    InputBox(item.name,"指标名称"){amend(item.copy(name=it.take(40)))}
                    Row(horizontalArrangement=Arrangement.spacedBy(8.dp)) {
                        InputBox(item.value,"数值",Modifier.weight(1f),KeyboardType.Decimal){amend(item.copy(value=it.take(20)))}
                        InputBox(item.unit,"单位",Modifier.weight(1f)){amend(item.copy(unit=it.take(20)))}
                    }
                }
            }
            LinkText("添加自定义指标"){ additional=additional+CustomReading() }
        } else EntryFields(metricGroups[section].orEmpty(),fields,update)
        if(tape) InputBox(source,"记录来源"){source=it.take(100)}
        if(problem==null) {
            val estimates=bodyDerived(reading)
            if(estimates.isNotEmpty()) {
                CoachCard(color=Mist) {
                    Text("计算与估算",color=Leaf,fontWeight=FontWeight.SemiBold)
                    for(m in metrics.filter { it.id in estimates }) Caption(m.name+"   "+bodyNumber(estimates.getValue(m.id))+" "+m.unit,color=Ink)
                    Caption("优先保留输入值，不会以估算覆盖原指标。")
                }
            }
        }
        InputBox(note,"备注，如检测设备或采样时间"){note=it.take(500)}
        if(store.records.any { it.date==date && it.id!=row.id }) Caption("该日期已有其他测量，本次将独立保留。")
        Caption("按报告所列单位填写。记录仅供回顾，不用于诊断。")
    }
}

@Composable
private fun EntryFields(items:List<BodyMetric>,fields:Map<String,String>,set:(BodyMetric,String)->Unit) {
    for(m in items) {
        Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(10.dp)) {
            Text(m.name,Modifier.weight(1f),fontSize=15.sp,color=Ink)
            OutlinedTextField(value=fields[m.id].orEmpty(),onValueChange={set(m,it)},
                modifier=Modifier.weight(1.2f),label={Text(m.unit,fontSize=13.sp)},singleLine=true,
                shape=RoundedCornerShape(13.dp),
                keyboardOptions=androidx.compose.foundation.text.KeyboardOptions(keyboardType=KeyboardType.Decimal),
                colors=OutlinedTextFieldDefaults.colors(unfocusedBorderColor=Color(0xffd7dbe0),focusedBorderColor=Ember,focusedLabelColor=Ember))
        }
    }
}

private val tapeSites=listOf(
    Triple("腰部",42,listOf("waist")),Triple("臀部",84,listOf("hip")),
    Triple("胸部",24,listOf("chest")),Triple("肩部",2,listOf("shoulder")),Triple("颈部",47,listOf("neck")),
    Triple("上臂",53,listOf("armL","armR")),Triple("前臂",60,listOf("forearmL","forearmR")),
    Triple("大腿",9,listOf("thighL","thighR")),Triple("小腿",96,listOf("calfL","calfR"))
)

internal fun siteIndex(id:Int):Int = when(id) {
    in 1..8, in 28..34 ->3
    in 9..22,89,109 ->7
    in 23..27 ->2
    in 35..46,87,88 ->0
    in 47..52 ->4
    in 53..59,78 ->5
    in 60..83 ->6
    in 84..86,in 90..95 ->1
    else ->8
}

@Composable
private fun TapePicker(c:CoachContext,metrics:List<BodyMetric>,fields:Map<String,String>,set:(BodyMetric,String)->Unit) {
    var selected by rememberSaveable { mutableIntStateOf(42) }
    var model by rememberSaveable { mutableStateOf(c.model) }
    val site=tapeSites[siteIndex(selected)]
    Row(verticalAlignment=Alignment.CenterVertically) {
        Caption("点选部位后输入围度",Modifier.weight(1f))
        ModelPicker(model){model=it}
    }
    AtlasSurface(model,Modifier.fillMaxWidth().height(284.dp),selected=selected,
        onPick={if(it in 1..109)selected=it})
    val section=tapeSites.indexOf(site)
    var expanded by rememberSaveable {mutableStateOf(false)}
    Row(verticalAlignment=Alignment.CenterVertically) {
        Text(site.first,Modifier.weight(1f),fontWeight=FontWeight.Bold,fontSize=18.sp,color=Ink)
        LinkText(if(expanded)"收起部位" else "选择部位"){expanded=!expanded}
    }
    if(expanded) Choices(tapeSites.map {it.first},listOf(tapeSites[section].first)){name->
        selected=tapeSites.first { it.first==name }.second;expanded=false
    }
    EntryFields(site.third.mapNotNull{id->metrics.find{it.id==id}},fields,set)
    Caption("橙色区域用于选择部位。使用软尺实测，保持每次测量位置和姿势一致。")
    val recorded=metrics.filter{m->m.id in fields && tapeSites.any{m.id in it.third}}
    if(recorded.isNotEmpty()) Caption(recorded.joinToString("   ·   "){it.name+" "+fields[it.id]+" cm"})
}

package com.musclesense.app

import android.app.DatePickerDialog
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate

internal val Peach = Color(0xFFFFF1EA)
internal val Ember = Color(0xFFAB390E)
internal val Leaf = Color(0xFF127562)
internal val Mist = Color(0xFFEAF6F2)
internal val Night = Color(0xFF20242B)
internal val Shape16 = RoundedCornerShape(16.dp)
internal val DaysCn = listOf("一","二","三","四","五","六","日")
internal val Goals = listOf("增肌","减脂","力量","塑形","体能","自定义")
internal val TrainingTimes = listOf(30,45,60,90)
internal fun LocalDate.label() = "${monthValue}月${dayOfMonth}日 · 周${DaysCn[dayOfWeek.value - 1]}"
internal fun TrainingPlan.frequency(): String = when (rhythm) {
    Rhythm.Week -> "每周" + weekdays.sorted().joinToString("、") { DaysCn[it - 1] }
    Rhythm.Roll -> if (restDays==0) "每日轮转" else "练${trainDays}休${restDays}"
    Rhythm.Exact -> "${days.size} 天一轮"
}
internal fun PlanMove.description(): String {
    val load = if (kg>0) "  ·  ${kg.toString().removeSuffix(".0")} kg" else ""
    return "$sets 组 × $reps ${if (id=="plank") "秒" else "次"}$load"
}

@Composable
internal fun Head(text: String, modifier: Modifier=Modifier) {
    Text(text, modifier.semantics { heading() }, color=Ink, fontSize=25.sp, fontWeight=FontWeight.Bold)
}
@Composable
internal fun Caption(text: String, modifier: Modifier=Modifier, color: Color=Muted) {
    Text(text,modifier,color=color,fontSize=13.sp,lineHeight=20.sp)
}
@Composable
internal fun TinyTag(text: String, fill: Color=Peach, color: Color=Ember) {
    Text(text,Modifier.clip(CircleShape).background(fill).padding(horizontal=10.dp,vertical=5.dp),
        fontSize=12.sp,fontWeight=FontWeight.SemiBold,color=color,maxLines=1)
}
@Composable
internal fun LinkText(text: String, modifier: Modifier=Modifier, color: Color=Ember, onClick: () -> Unit) {
    Box(modifier.clip(RoundedCornerShape(10.dp)).clickable(role=Role.Button,onClick=onClick)
        .heightIn(min=40.dp).padding(horizontal=5.dp),contentAlignment=Alignment.Center) {
        Text(text,color=color,fontWeight=FontWeight.Medium,fontSize=14.sp)
    }
}

@Composable
internal fun SectionTitle(title: String, action: String="", onClick: () -> Unit={}) {
    Row(Modifier.fillMaxWidth().heightIn(min=42.dp),verticalAlignment=Alignment.CenterVertically) {
        Text(title,Modifier.weight(1f).semantics { heading() },fontSize=18.sp,fontWeight=FontWeight.Bold,color=Ink)
        if (action.isNotEmpty()) LinkText(action,onClick=onClick)
    }
}

@Composable
internal fun CoachButton(text: String, modifier: Modifier=Modifier.fillMaxWidth(),
                         bg:Color=Accent, fg:Color=Color.White, enabled:Boolean=true, onClick:()->Unit) {
    Row(modifier.clip(RoundedCornerShape(14.dp)).background(if(enabled)bg else DividerColor)
        .clickable(enabled=enabled,role=Role.Button,onClick=onClick).heightIn(min=50.dp)
        .padding(horizontal=12.dp,vertical=9.dp),horizontalArrangement=Arrangement.Center,verticalAlignment=Alignment.CenterVertically) {
        Text(text,color=if(enabled)fg else Muted,fontSize=16.sp,fontWeight=FontWeight.SemiBold,textAlign=TextAlign.Center)
    }
}

@Composable
internal fun CoachCard(modifier: Modifier=Modifier, color: Color=Soft, content: @Composable ColumnScope.()->Unit) {
    Column(modifier.fillMaxWidth().clip(Shape16).background(color).padding(16.dp),
        verticalArrangement=Arrangement.spacedBy(9.dp),content=content)
}

@Composable
internal fun ArrowRow(title:String, subtitle:String="", value:String="", onClick:()->Unit) {
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).clickable(role=Role.Button,onClick=onClick)
        .heightIn(min=52.dp).padding(vertical=8.dp),verticalAlignment=Alignment.CenterVertically) {
        Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(3.dp)) {
            Text(title,fontSize=16.sp,fontWeight=FontWeight.Medium,color=Ink)
            if(subtitle.isNotEmpty()) Caption(subtitle)
        }
        if(value.isNotBlank()) Text(value,Modifier.padding(horizontal=8.dp),color=Muted,fontSize=14.sp)
        LineIcon(Symbol.Chevron,Muted,18.dp)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun Choices(items: List<String>, selected: Collection<String>, onSelect:(String)->Unit) {
    FlowRow(horizontalArrangement=Arrangement.spacedBy(8.dp),verticalArrangement=Arrangement.spacedBy(8.dp)) {
        items.forEach { name ->
            val checked=name in selected
            Box(Modifier.clip(RoundedCornerShape(12.dp)).background(if(checked) Ink else Soft)
                .selectable(checked,role=Role.Button) { onSelect(name) }
                .heightIn(min=42.dp).padding(horizontal=14.dp,vertical=9.dp),contentAlignment=Alignment.Center) {
                Text(name,color=if(checked)Color.White else Ink,fontSize=14.sp,
                    fontWeight=if(checked)FontWeight.Bold else FontWeight.Normal)
            }
        }
    }
}
internal fun <T> List<T>.toggle(item:T) = if(item in this) this-item else this+item

@Composable
internal fun Weekdays(selected:List<Int>,changed:(List<Int>)->Unit) {
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(5.dp)) {
        DaysCn.forEachIndexed { index, s ->
            val n=index+1
            Box(Modifier.weight(1f).clip(RoundedCornerShape(12.dp))
                .background(if(n in selected)Ink else Soft)
                .selectable(n in selected,role=Role.Checkbox) { changed(selected.toggle(n)) }
                .height(43.dp).semantics { contentDescription="周$s" },contentAlignment=Alignment.Center) {
                Text(s,fontSize=15.sp,color=if(n in selected) Color.White else Ink)
            }
        }
    }
}

@Composable
internal fun InputBox(text:String,label:String,modifier:Modifier=Modifier.fillMaxWidth(),
                      keyboard:KeyboardType=KeyboardType.Text,onChange:(String)->Unit) {
    OutlinedTextField(value=text,onValueChange=onChange,modifier=modifier,label={Text(label,fontSize=13.sp)},
        keyboardOptions=KeyboardOptions(keyboardType=keyboard),singleLine=true,shape=RoundedCornerShape(13.dp),
        colors=OutlinedTextFieldDefaults.colors(unfocusedBorderColor=Color(0xffd7dbe0),focusedBorderColor=Accent,
            focusedLabelColor=Ember))
}
@Composable
internal fun CounterRow(label:String, value:Int, bounds:IntRange, step:Int=1, suffix:String="",changed:(Int)->Unit) {
    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
        Text(label,Modifier.weight(1f),fontSize=15.sp,color=Ink)
        @Composable fun trigger(up:Boolean) {
            val enabled=if (up)value<bounds.last else value>bounds.first
            IconButton(onClick={ changed((value+if(up)step else -step).coerceIn(bounds)) },enabled=enabled,
                modifier=Modifier.semantics { contentDescription=(if(up)"增加" else "减少")+label }) {
                LineIcon(if(up)Symbol.Plus else Symbol.Minus,if(enabled) Ink else Muted.copy(alpha=.24f))
            }
        }
        trigger(false)
        Text("$value$suffix",Modifier.widthIn(min=61.dp),fontWeight=FontWeight.SemiBold,textAlign=TextAlign.Center,color=Ink)
        trigger(true)
    }
}
@Composable
internal fun DateRow(label:String,date:LocalDate,onChange:(LocalDate)->Unit) {
    val ctx=LocalContext.current
    ArrowRow(label,value=date.toString()) {
        DatePickerDialog(ctx,{_,y,m,d->onChange(LocalDate.of(y,m+1,d))},
            date.year,date.monthValue-1,date.dayOfMonth).show()
    }
}

@Composable
internal fun ConfirmPrompt(title:String,message:String,confirm:String="确认",close:()->Unit,action:()->Unit) {
    AlertDialog(onDismissRequest=close,title={Text(title)},text={Text(message)},confirmButton={
        LinkText(confirm) { close(); action() }
    },dismissButton={LinkText("取消",color=Muted,onClick=close)},containerColor=Color.White)
}

internal enum class Tab(val title:String) { Today("今日"), Library("训练"), Coach("私教"), Calendar("日历"), Profile("我的") }

@Composable
internal fun BottomTabs(tab: Tab, choose:(Tab)->Unit) {
    HorizontalDivider(color=DividerColor)
    Row(Modifier.fillMaxWidth().background(Color.White).padding(vertical=5.dp)) {
        Tab.entries.forEach { dest ->
            val selected=dest==tab
            val color=if(selected) Accent else Muted
            Column(
                Modifier.weight(1f).clip(Shape16).selectable(selected,role=Role.Tab){choose(dest)}
                    .heightIn(min=52.dp).padding(vertical=4.dp),
                horizontalAlignment=Alignment.CenterHorizontally,verticalArrangement=Arrangement.Center,
            ) {
                if(dest==Tab.Library) LineIcon(Symbol.Dumbbell,color,24.dp)
                else Canvas(Modifier.size(24.dp)) {
                    val k=size.width/24f
                    val style=Stroke(1.8f*k,cap=StrokeCap.Round,join=StrokeJoin.Round)
                    fun point(x:Int,y:Int)=Offset(x*k,y*k)
                    fun line(x:Int,y:Int,endX:Int,endY:Int)=drawLine(color,point(x,y),point(endX,endY),style.width,StrokeCap.Round)
                    when(dest) {
                        Tab.Today -> {
                            drawCircle(color,8.5f*k,point(12,12),style=style)
                            val check=Path().apply {moveTo(8*k,12*k);lineTo(11*k,15*k);lineTo(16.5f*k,9*k)}
                            drawPath(check,color,style=style)
                        }
                        Tab.Coach -> {
                            val diamond=Path().apply {
                                moveTo(10*k,2*k);lineTo(13*k,9*k);lineTo(20*k,12*k)
                                lineTo(13*k,15*k);lineTo(10*k,22*k);lineTo(7*k,15*k)
                                lineTo(1*k,12*k);lineTo(7*k,9*k);close()
                            }
                            drawPath(diamond,color,style=style)
                            line(19,2,19,7);line(17,4,21,4)
                        }
                        Tab.Calendar -> {
                            drawRoundRect(color,point(3,5),Size(18*k,16*k),androidx.compose.ui.geometry.CornerRadius(3*k),style=style)
                            line(7,3,7,7);line(17,3,17,7);line(3,10,21,10)
                            for(x in listOf(8,12,16)) drawCircle(color,1.1f*k,point(x,15))
                        }
                        Tab.Profile -> {
                            drawCircle(color,4*k,point(12,7),style=style)
                            drawArc(color,180f,180f,false,point(4,14),Size(16*k,14*k),style=style)
                        }
                        else -> Unit
                    }
                }
                Spacer(Modifier.height(3.dp))
                Text(dest.title,fontSize=12.sp,color=if(selected) Ember else Muted,
                    fontWeight=if(selected)FontWeight.Bold else FontWeight.Normal)
            }
        }
    }
}

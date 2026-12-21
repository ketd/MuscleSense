package com.musclesense.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

@Composable
internal fun ManualWorkout(c:CoachContext,close:()->Unit) {
    if(c.current!=null) {
        Column(Modifier.fillMaxSize().padding(horizontal=20.dp)){
            PageHeader("自由训练",close)
            ActiveSessionCard(c)
            Caption("请先继续或结束上一次训练。")
        }
        return
    }
    RoutineEditor(c,Routine("自由训练"),"自由训练","开始训练",close) {
        c.begin(it.name,it.moves,false)
    }
}

@Composable
internal fun MovePicker(c:CoachContext,title:String,close:()->Unit,
                        excluding:String="",avoiding:Boolean=false,wholeList:Boolean=false,
                        initial:List<String> = emptyList(),pick:(List<String>)->Unit) {
    BackHandler(onBack=close)
    var query by rememberSaveable { mutableStateOf("") }
    var region by rememberSaveable { mutableStateOf<String?>(null) }
    var equipment by rememberSaveable { mutableStateOf<String?>(null) }
    var selection by rememberSaveable { mutableStateOf(initial) }
    var useAtlas by rememberSaveable { mutableStateOf(false) }
    var atlasModel by rememberSaveable { mutableStateOf(c.model) }
    var selectedFromAtlas by rememberSaveable { mutableStateOf("") }
    val focus = LocalFocusManager.current
    val state=rememberLazyListState()
    val profile=c.planner.profile
    val pool=remember(c.catalog,profile,excluding,avoiding) {
        profile.pickerPool(c.catalog,excluding,avoiding)
    }
    if (useAtlas) {
        BackHandler { useAtlas=false }
        AtlasExplorer(c.muscles,pool,atlasModel,{ atlasModel=it },{ useAtlas=false },selection.toSet()) { id ->
            useAtlas=false
            if (wholeList) {
                if (id !in selection) selection=selection+id
                selectedFromAtlas=id
            } else pick(listOf(id))
        }
        return
    }
    val results=pool.matching(query,region,c.muscles,equipment)
    Column(Modifier.fillMaxSize().imePadding()) {
        PageHeader(title,close)
        SearchControls(query,{query=it;state.requestScrollToItem(0)},pool,c.muscles,equipment,
            {equipment=it;state.requestScrollToItem(0)},pool.map{it.region}.distinct(),region,
            {region=it;state.requestScrollToItem(0)})
        Row(Modifier.fillMaxWidth().padding(horizontal=20.dp,vertical=5.dp),
            verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
            val restricted=!avoiding && pool.size+(if(excluding.isEmpty())0 else 1)<c.catalog.size
            val label=when {
                selectedFromAtlas in selection -> "已选  "+c.index[selectedFromAtlas]?.name.orEmpty()
                restricted -> "已按器械和避开清单筛选"
                else -> "${results.size} 个动作"
            }
            Caption(label,Modifier.weight(1f))
            Row(Modifier.clip(Shape16).background(Peach).clickable {
                focus.clearFocus()
                useAtlas=true
            }.padding(horizontal=14.dp,vertical=10.dp),
                verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(6.dp)) {
                LineIcon(Symbol.Cube,Ember,18.dp)
                Text("3D 选肌肉",color=Ember,fontSize=14.sp,fontWeight=FontWeight.SemiBold)
            }
        }
        if(results.isEmpty()) Caption("没有匹配的动作，试试更换关键词或筛选条件。",Modifier.padding(20.dp))
        LazyColumn(Modifier.weight(1f).fillMaxWidth(),state=state,contentPadding=PaddingValues(horizontal=20.dp)){
            items(results,key={it.id}) { e->
                val index=selection.indexOf(e.id)
                Row(Modifier.fillMaxWidth().clickable {
                    if(wholeList) selection=selection.toggle(e.id) else pick(listOf(e.id))
                }.padding(vertical=10.dp),verticalAlignment=Alignment.CenterVertically,
                    horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                    ExercisePreview(e,c.model,62.dp)
                    Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(4.dp)){
                        Text(e.name,color=Ink,fontWeight=FontWeight.SemiBold,fontSize=16.sp)
                        Caption(e.muscle+"  ·  "+e.equipment)
                    }
                    if(index>=0) TinyTag(if(avoiding)"避开" else "${index+1}")
                    else LineIcon(Symbol.Plus,Muted)
                }
                HorizontalDivider(color=DividerColor)
            }
        }
        if(wholeList) CoachButton((if(avoiding)"确认避开" else "添加动作")+"（${selection.size}）",
            Modifier.fillMaxWidth().padding(horizontal=20.dp,vertical=10.dp),enabled=avoiding||selection.isNotEmpty()){
            pick(selection)
        }
    }
}

internal fun String.decimalField(integer:Int,decimal:Int=2) =
    isEmpty() || matches(Regex("[0-9]{1,$integer}([.,][0-9]{0,$decimal})?"))

@Composable
private fun MoveEditor(c:CoachContext,initial:PlanMove,close:()->Unit,save:(PlanMove)->Unit) {
    var move by rememberSaveable { mutableStateOf(initial) }
    var kg by rememberSaveable { mutableStateOf(if(move.kg==0.0)"" else move.kg.toString().removeSuffix(".0")) }
    var selecting by rememberSaveable { mutableStateOf("") }
    val scroll=rememberScrollState()
    val load=if(move.id=="plank") 0.0 else kg.replace(',','.').toDoubleOrNull()?:0.0
    val back=discardEdits(move.copy(kg=load)!=initial,close)
    if(selecting!="") {
        MovePicker(c,selecting,{selecting=""},excluding=move.id) { ids ->
            val id=ids.first()
            move=if(selecting=="备用动作") move.copy(backup=id)
                else move.copy(id=id,backup=move.backup.takeIf { it!=id }.orEmpty(),
                    reps=when{ id=="plank"->30; move.id=="plank"->10; else ->move.reps })
            if(move.id=="plank") kg=""
            selecting=""
        }
        return
    }
    val e=c.index[move.id] ?: return
    EditFrame("动作设置",back,"保存动作",scroll=scroll,save={save(move.copy(kg=load))}) {
        Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)){
            ExercisePreview(e,c.model,70.dp)
            Column(Modifier.weight(1f)) {
                Text(e.name,color=Ink,fontSize=18.sp,fontWeight=FontWeight.Bold)
                Caption(e.muscle)
            }
            LinkText("替换"){selecting="替换动作"}
        }
        SectionTitle("组型")
        Choices(listOf(STANDARD,WARMUP,DROP,SUPER),listOf(move.kind)){move=move.copy(kind=it)}
        when(move.kind) {
            SUPER->Caption("此动作和下一动作交替执行，在下一动作结束后休息。")
            DROP->Caption("在训练时逐组调整重量，组内连续进行。")
        }
        CoachCard {
            CounterRow("组数",move.sets,1..30){move=move.copy(sets=it)}
            val timed=move.id=="plank"
            CounterRow(if(timed)"每组时长" else "每组次数",move.reps,1..600,if(timed)5 else 1,
                if(timed)"秒" else "次"){move=move.copy(reps=it)}
            CounterRow("组间休息",move.rest,0..900,15,"秒"){move=move.copy(rest=it)}
        }
        if(move.id!="plank") InputBox(kg,"目标重量（kg，可留空）",keyboard=KeyboardType.Decimal){
            if(it.decimalField(4)) kg=it
        }
        ArrowRow("备用动作",c.index[move.backup]?.name ?: "训练时可快速替换","选择"){selecting="备用动作"}
        if(move.backup.isNotEmpty()) LinkText("取消备用动作"){move=move.copy(backup="")}
        CoachButton("查看 3D 教程",bg=Soft,fg=Ink){c.showMove(move.id)}
    }
}

@Composable
internal fun RoutineEditor(c:CoachContext,initial:Routine,title:String,button:String,close:()->Unit,save:(Routine)->Unit) {
    var routine by rememberSaveable { mutableStateOf(initial) }
    var picking by rememberSaveable { mutableStateOf(false) }
    var index by rememberSaveable { mutableIntStateOf(-1) }
    val scroll=rememberScrollState()
    val back=discardEdits(routine!=initial,close)
    if(picking) {
        MovePicker(c,"添加动作",{picking=false},wholeList=true) { selected ->
            routine=routine.copy(moves=routine.moves+selected.map {c.planner.profile.move(it)})
            picking=false
        }
        return
    }
    if(index>=0) {
        MoveEditor(c,routine.moves[index],{index=-1}){ m->
            routine=routine.copy(moves=routine.moves.toMutableList().apply {set(index,m)})
            index=-1
        }
        return
    }
    val issue=when {
        routine.name.isBlank()->"请填写训练名称"
        routine.moves.isEmpty()->"请从动作库添加训练动作"
        routine.moves.last().kind==SUPER || routine.moves.zipWithNext().any { (a,b)->a.kind==SUPER&&b.kind==SUPER } ->
            "超级组要与紧随其后的非超级组动作配对，请调整顺序或组型。"
        else -> null
    }
    EditFrame(title,back,button,issue==null,issue,scroll=scroll,
        save={save(routine.copy(name=routine.name.trim(),skipped=false,rest=false))}) {
        InputBox(routine.name,"训练名称"){routine=routine.copy(name=it.take(24))}
        SectionTitle("动作  ·  ${routine.totalSets} 组","添加动作"){picking=true}
        routine.moves.forEachIndexed { i,m ->
            val e=c.index[m.id] ?: return@forEachIndexed
            CoachCard {
                Row(Modifier.fillMaxWidth().clickable {index=i},verticalAlignment=Alignment.CenterVertically,
                    horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                    ExercisePreview(e,c.model,62.dp)
                    Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(4.dp)) {
                        Text(e.name,fontSize=16.sp,fontWeight=FontWeight.Bold,color=Ink)
                        Caption(m.description())
                        Caption("${m.kind}  ·  休息 ${m.rest} 秒")
                        c.index[m.backup]?.let {Caption("备用  "+it.name)}
                    }
                    LineIcon(Symbol.Chevron,Muted)
                }
                Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
                    LinkText("设置"){index=i}
                    if(i>0)LinkText("上移",color=Ink){routine=routine.copy(moves=routine.moves.reorder(i,i-1))}
                    if(i<routine.moves.lastIndex)LinkText("下移",color=Ink){routine=routine.copy(moves=routine.moves.reorder(i,i+1))}
                    LinkText("移除",color=Muted){routine=routine.copy(moves=routine.moves.filterIndexed { idx,_->idx!=i })}
                }
            }
        }
        CoachButton("从动作库添加",bg=Soft,fg=Ink){picking=true}
    }
}

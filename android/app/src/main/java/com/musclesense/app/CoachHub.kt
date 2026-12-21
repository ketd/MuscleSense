package com.musclesense.app

import android.content.SharedPreferences
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.LifecycleResumeEffect
import kotlinx.coroutines.delay
import java.time.LocalDate

internal data class CoachContext(
    val catalog: List<Exercise>, val muscles: List<Muscle>, val model: BodyModel,
    val templates: List<SplitTemplate>, val planner: Planner, val log: SessionStore,
    val today: LocalDate, val showMove: (String) -> Unit, val showRecord: (WorkoutRecord) -> Unit,
    val begin: (String,List<PlanMove>,Boolean)->Unit, val resume: ()->Unit,
    val edit:(TrainingPlan?)->Unit, val showDate:(LocalDate)->Unit,
    val bodyStore: BodyStore, val body:(String)->Unit,
    val tool:(String)->Unit, val manual:()->Unit, val person:()->Unit, val adjust:()->Unit, val selectTab:(Tab)->Unit,
) {
    val index = catalog.associateBy { it.id }
    val active get() = planner.active
    val current get() = log.active
    fun recorded(date: LocalDate) = log.history.filter { it.date==date }
    fun locked(date:LocalDate) = active?.let { date in log.locks(it) } == true
}

@Composable
internal fun TrainingHub(
    planner: Planner, sessions: SessionStore, preferences: SharedPreferences, exercises: List<Exercise>,
    muscles: List<Muscle>, model: BodyModel, splits: List<SplitTemplate>, favorites: Boolean,
    onMove: (String)->Unit, onAtlas:()->Unit, onGear:()->Unit, onFavorites:()->Unit,
    library: @Composable () -> Unit,
) {
    var tab by rememberSaveable { mutableStateOf(Tab.Today) }
    val app = LocalContext.current.applicationContext
    val bodyStore = remember { BodyStore(app) }
    var bodyStart by rememberSaveable { mutableStateOf("") }
    var page by rememberSaveable { mutableStateOf("") }
    var seed by rememberSaveable { mutableStateOf<TrainingPlan?>(null) }
    var recordId by rememberSaveable { mutableStateOf("") }
    var today by remember { mutableStateOf(LocalDate.now()) }
    var selected by rememberSaveable { mutableStateOf(today) }
    val holder = rememberSaveableStateHolder()
    var alert by rememberSaveable { mutableStateOf("") }

    LaunchedEffect(Unit) {
        while (true) { today=LocalDate.now(); delay(20_000) }
    }
    LifecycleResumeEffect(Unit) {
        today=LocalDate.now()
        onPauseOrDispose {}
    }
    fun close() { page = "" }
    val ctx=CoachContext(
        exercises,muscles,model,splits,planner,sessions,today,onMove,
        showRecord={ recordId=it.id; page="record" },
        begin={ title,moves,scheduled ->
            when {
                sessions.restoreFailed -> alert="上次的训练未能读取，已保留本地原始记录。"
                sessions.active!=null -> alert="已有未结束的训练，请先继续或结束它。"
                moves.isEmpty() -> alert="先添加一个训练动作。"
                else -> {
                    sessions.start(today, if (scheduled) planner.currentId else "",title,moves)
                    if (sessions.active!=null) page="session"
                }
            }
        },
        resume={ page="session" }, edit={seed=it;page="editor"},
        showDate={selected=it;tab=Tab.Calendar;close()},manual={page="manual"},
        bodyStore=bodyStore,body={bodyStart=it;page="body"},
        tool={ page=it }, person={page="profile"},adjust={page="adjust"},selectTab={tab=it;close()},
    )
    if(favorites){library();return}
    BackHandler(page.isNotEmpty() || tab!=Tab.Today) {
        if(page.isNotEmpty()) close() else tab=Tab.Today
    }
    if(alert.isNotEmpty()) ConfirmPrompt("训练提示",alert,if(sessions.active==null)"知道了" else "继续训练",
        {alert=""}) { if(sessions.active!=null) ctx.resume() }
    when(page) {
        "session" -> SessionScreen(sessions,exercises,model,onMove,::close)
        "record" -> {
            val record=sessions.history.find { it.id==recordId }
            if(record!=null) RecordScreen(record,exercises,model,onMove,::close)
            else LaunchedEffect(Unit){close()}
        }
        "chat" -> AskCoach(catalog=exercises,plan=ctx.active?.entry(today)?.moves.orEmpty(),back=::close,bodyModel=model)
        "pose" -> PoseCoach(null,exercises,model,::close)
        "films" -> FilmLibrary(exercises,model,back=::close)
        "health" -> HealthBridge(ctx,::close)
        "editor" -> PlanEditor(ctx, seed, ::close)
        "profile" -> ProfileEditor(ctx,::close)
        "body" -> BodyHub(ctx,bodyStart,::close)
        "manual" -> ManualWorkout(ctx,::close)
        "adjust" -> DateEditor(ctx,selected,::close)
        else -> Column(Modifier.fillMaxSize()) {
            Box(Modifier.weight(1f).fillMaxWidth()) {
                if (splits.none {it.id=="ppl"} && tab!=Tab.Library) {
                    Text("无法加载训练模板，仍可通过「训练」查看动作。",Modifier.padding(24.dp))
                } else if (planner.restoreFailed && tab!=Tab.Library) {
                    Text("无法读取计划，请保留应用数据以便恢复。原始资料未被覆盖。",Modifier.padding(24.dp))
                } else holder.SaveableStateProvider(tab.name) {
                    when(tab) {
                        Tab.Today -> TodayPage(ctx,onAtlas,onGear)
                        Tab.Library -> library()
                        Tab.Coach -> CoachPlans(ctx)
                        Tab.Calendar -> CalendarPage(ctx,selected){selected=it}
                        Tab.Profile -> ProfilePage(ctx,preferences,onFavorites)
                    }
                }
            }
            BottomTabs(tab) { next->tab=next }
        }
    }
}

@Composable
internal fun HabitHeader(title:String,action:String="",onClick:()->Unit={}) {
    Row(Modifier.fillMaxWidth().heightIn(min=64.dp),verticalAlignment=Alignment.CenterVertically) {
        Head(title,Modifier.weight(1f))
        if(action.isNotBlank()) LinkText(action,onClick=onClick)
    }
}

@Composable
private fun TodayPage(c: CoachContext,onAtlas: () -> Unit,onGear: () -> Unit) {
    val day=c.active?.entry(c.today)
    val first=c.today.minusDays((c.today.dayOfWeek.value-1).toLong())
    val done=c.log.history.filter{ !it.date.isBefore(first) && !it.date.isAfter(c.today) }
    val active=c.active
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal=20.dp).padding(bottom=24.dp),
        verticalArrangement=Arrangement.spacedBy(14.dp)) {
        Row(Modifier.fillMaxWidth().padding(top=18.dp),verticalAlignment=Alignment.CenterVertically) {
            Image(painterResource(R.drawable.brand_mark),null,Modifier.size(35.dp))
            Head("今日训练",Modifier.weight(1f).padding(start=10.dp))
            LinkText(c.today.label(),color=Muted){ c.showDate(c.today) }
        }
        Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(5.dp)) {
            repeat(7) { i ->
                val date=first.plusDays(i.toLong())
                val selected=date==c.today
                val logged=done.any{it.date==date}
                val pending=c.active?.entry(date)?.train==true
                Column(Modifier.weight(1f).clip(RoundedCornerShape(15.dp))
                    .background(if(selected)Night else Color.White)
                    .clickable {c.showDate(date)}.padding(vertical=9.dp),
                    horizontalAlignment=Alignment.CenterHorizontally) {
                    Text(DaysCn[i],color=if(selected)Color.LightGray else Muted,fontSize=12.sp)
                    Text(date.dayOfMonth.toString(),Modifier.padding(top=4.dp,bottom=6.dp),fontSize=17.sp,fontWeight=FontWeight.Bold,color=if(selected)Color.White else Ink)
                    Box(Modifier.size(5.dp).background(when{logged->Color(0xff30b39a);selected||pending->Accent;else->DividerColor},CircleShape))
                }
            }
        }
        if(c.log.restoreFailed) Caption("上次的训练未能读取，原有数据已保留。",color=Ember)
        if(c.current!=null) ActiveSessionCard(c)
        when {
            active==null -> {
                CoachCard(color=Night) {
                    TinyTag("专属训练计划",Color(0xff3e322e),Color(0xffffb092))
                    Text("今天想练什么？",fontSize=25.sp,color=Color.White,fontWeight=FontWeight.Bold)
                    Caption("选好分化和训练节奏，日历会自动排好训练日与休息日。",color=Color(0xffd1d5de))
                    Spacer(Modifier.height(1.dp))
                    CoachButton("创建训练计划"){ c.edit(null) }
                }
                if(c.current==null) CoachButton("自由训练",bg=Soft,fg=Ink,onClick=c.manual)
                if(c.templates.isNotEmpty()){
                    SectionTitle("选择分化","查看全部"){c.selectTab(Tab.Coach)}
                    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(10.dp)){
                        for(item in c.templates.filter{it.id in listOf("ppl","five")}){
                            CoachCard(Modifier.weight(1f).clickable { c.edit(newPlan(item,c)) }) {
                                TinyTag("${item.days.size} 个训练日")
                                Text(item.name,fontWeight=FontWeight.Bold,fontSize=17.sp)
                                Caption(item.summary)
                            }
                        }
                    }
                }
            }
            else -> {
                CoachCard(color=Night) {
                    Caption(active.name+"  ·  "+active.frequency(),color=Color(0xffd3d6df))
                    Text(when { c.locked(c.today)&&c.current?.date!=c.today -> "已记录 · ${day?.name.orEmpty()}"
                        day?.skipped==true->"已跳过 · ${day.name}"
                        day!=null->day.name
                        c.today<active.start->"计划尚未开始"
                        else->"本轮已结束" },color=Color.White,fontSize=25.sp,fontWeight=FontWeight.Bold)
                    val next=(1L..42L).map{c.today.plusDays(it)}.firstOrNull{active.entry(it)?.train==true}
                    Caption(when {
                        day?.train==true -> "${day.moves.size} 个动作   ·   ${day.totalSets} 组   ·   目标 ${active.minutes} 分钟"
                        next!=null -> "下次训练  ${next.label()}  ${active.entry(next)?.name.orEmpty()}"
                        c.today<active.start -> "${active.start} 开始"
                        else -> "前往私教切换或新建计划"
                    },color=Color(0xffdadde4))
                    if(day?.train==true && !c.locked(c.today) && c.current==null)
                        CoachButton("开始训练"){c.begin(day.name,day.moves,true)}
                    else CoachButton("查看日历",bg=Color.White,fg=Ink){ c.showDate(c.today) }
                }
                Row(horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                    CoachButton("自由训练",Modifier.weight(1f),bg=Soft,fg=Ink,onClick=c.manual)
                    CoachButton("管理计划",Modifier.weight(1f),bg=Soft,fg=Ink){c.selectTab(Tab.Coach)}
                }
                if(day?.train==true) {
                    SectionTitle("训练清单","调整今天"){ c.showDate(c.today) }
                    MovementList(c,day.moves)
                }
            }
        }
        c.recorded(c.today).forEach { RecordLink(c,it) }
        SectionTitle("本周进度","训练历史"){c.selectTab(Tab.Profile)}
        CoachCard {
            Row(Modifier.fillMaxWidth()) {
                CoachMetric("已训练",done.map { it.date }.distinct().size.toString(),"天",Modifier.weight(1f))
                CoachMetric("完成组数",done.sumOf { it.totalSets }.toString(),"组",Modifier.weight(1f))
                CoachMetric("累计时长",(done.sumOf { it.seconds }/60).toString(),"分钟",Modifier.weight(1f))
            }
        }
        Row(horizontalArrangement=Arrangement.spacedBy(10.dp)){
            CoachButton("肌肉图谱",Modifier.weight(1f),bg=Soft,fg=Ink,onClick=onAtlas)
            CoachButton("器械库",Modifier.weight(1f),bg=Soft,fg=Ink,onClick=onGear)
        }
    }
}

@Composable
internal fun CoachMetric(name:String,value:String,unit:String,modifier:Modifier) {
    Column(modifier,verticalArrangement=Arrangement.spacedBy(3.dp)) {
        Caption(name)
        Row(verticalAlignment=Alignment.Bottom) {
            Text(value,fontSize=23.sp,fontWeight=FontWeight.Bold,color=Ink)
            Caption(unit,Modifier.padding(start=4.dp,bottom=1.dp))
        }
    }
}

@Composable
internal fun ActiveSessionCard(c:CoachContext) {
    val workout=c.current?:return
    CoachCard(color=Peach) {
        Text(if(workout.paused)"训练已暂停" else "训练进行中",color=Ember,fontWeight=FontWeight.SemiBold)
        Text("${workout.title}  ·  ${workout.totalSets}/${workout.expectedSets} 组",color=Ink,fontWeight=FontWeight.Bold,fontSize=18.sp)
        CoachButton("继续训练",onClick=c.resume)
    }
}

@Composable
internal fun RecordLink(c:CoachContext,record:WorkoutRecord) {
    ArrowRow(record.title,"${record.date}  ·  ${record.totalSets} 组  ·  ${record.seconds/60} 分钟",
        if(record.completed) "已完成" else "已记录") { c.showRecord(record) }
}

@Composable
internal fun MovementList(c:CoachContext,moves:List<PlanMove>) {
    Column {
        for(m in moves) {
            val e=c.index[m.id]?:continue
            Row(Modifier.fillMaxWidth().clickable(role=Role.Button) {c.showMove(m.id)}.padding(vertical=8.dp),
                verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                ExercisePreview(e,c.model,60.dp)
                Column(Modifier.weight(1f), verticalArrangement=Arrangement.spacedBy(4.dp)) {
                    Text(e.name,color=Ink,fontWeight=FontWeight.Bold,fontSize=16.sp)
                    Caption(m.description()+"  ·  休息 ${m.rest} 秒")
                }
                LineIcon(Symbol.Cube,Muted)
            }
            HorizontalDivider(color=DividerColor)
        }
    }
}

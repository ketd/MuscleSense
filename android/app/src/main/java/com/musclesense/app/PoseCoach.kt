package com.musclesense.app

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.SystemClock
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.view.LifecycleCameraController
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
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LifecycleResumeEffect
import java.util.Locale
import kotlinx.coroutines.delay

@Composable
internal fun PoseCoach(
    initial:String?,catalog:List<Exercise>,model:BodyModel,back:()->Unit
) {
    val context=LocalContext.current
    val app=context.applicationContext
    val store=remember {FilmStore(app)}
    var selected by rememberSaveable(initial) { mutableStateOf(initial?:"squat") }
    val action=remember(selected){actionFor(selected)}
    var counter by remember(action){mutableStateOf(PoseCounter(action))}
    var front by rememberSaveable { mutableStateOf(true) }
    var wide by rememberSaveable { mutableStateOf(true) }
    var retryStandard by remember { mutableStateOf(false) }
    var selfie by remember { mutableStateOf(SelfieView.Pending) }
    var beep by rememberSaveable { mutableStateOf(false) }
    var live by remember { mutableStateOf(false) }
    var clip by remember { mutableStateOf<Uri?>(null) }
    var denied by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    var reading by remember { mutableStateOf(PoseReading()) }
    var progress by remember { mutableFloatStateOf(0f) }
    var seen by remember { mutableIntStateOf(0) }
    var checked by remember { mutableIntStateOf(0) }
    var complete by remember { mutableStateOf("") }
    var frequent by remember { mutableStateOf(mapOf<String,Int>()) }
    var library by rememberSaveable {mutableStateOf(false)}
    var lastVideo by rememberSaveable { mutableStateOf<String?>(null) }
    var replay by rememberSaveable { mutableStateOf<String?>(null) }
    var camera by remember {mutableStateOf<LifecycleCameraController?>(null)}
    var countdown by remember { mutableStateOf<RecordingCountdown?>(null) }
    var framingHint by remember { mutableStateOf<String?>(null) }
    val preparing = countdown != null
    val digit = countdown?.digit
    var mode by remember { mutableStateOf(CameraMode.Concurrent) }
    var choosing by remember {mutableStateOf(false)}
    var marker by remember {mutableIntStateOf(0)}
    var sound by remember {mutableStateOf<ToneGenerator?>(null)}
    var lastTone by remember { mutableLongStateOf(0) }
    val film=remember(app) {
        FilmRecorder(app,store){file,note->
            live=false
            choosing=false
            complete=if(file!=null)"已保存录像" else ""
            lastVideo=file?.key
            error=note
        }
    }

    if(library) {
        FilmLibrary(catalog,model,replay){
            if(lastVideo?.let { !store.video(it).exists() }==true){lastVideo=null;complete=""}
            library=false; replay=null
        }
        return
    }
    fun reset() {
        countdown=null
        framingHint=null
        counter=PoseCounter(action)
        reading=PoseReading()
        seen=0;checked=0;progress=0f;frequent=emptyMap();marker=0
        error="";complete="";lastVideo=null;lastTone=0
    }
    fun start() { reset();denied=false;mode=CameraMode.Concurrent;retryStandard=false;live=true }
    fun reframe() {
        countdown=null
        framingHint=null
        camera=null
        selfie=SelfieView.Pending
        mode=CameraMode.Concurrent
        retryStandard=false
        counter.pause()
        checked=0
        seen=0
        frequent=emptyMap()
        reading=reading.copy(stage="等待入镜",message="请再次对准镜头",degrees=null,side=null)
    }
    fun receive(sample:PoseReading) {
        if(film.paused || film.saving)return
        checked++
        if(sample.side!=null) {
            seen++
            if(sample.caution) frequent=frequent+(sample.message to ((frequent[sample.message]?:0)+1))
        }
        val alert=film.receive(sample)
        val tick=SystemClock.elapsedRealtime()
        if(beep && tick-lastTone>4000 &&
            (alert || !film.busy && reading.caution && reading.message==sample.message && sample.side!=null)) {
            sound?.startTone(ToneGenerator.TONE_PROP_BEEP2,150)
            lastTone=tick
        }
        reading=sample
    }
    fun startRecording() {
        val cam=camera ?: return
        if (!live || countdown == null || film.busy) return
        reset()
        error=film.start(cam,selected)
    }
    fun receiveLive(sample:PoseReading,hint:String?) {
        if (!live || film.busy && !film.running) return
        framingHint=hint
        val pending=countdown
        if (pending == null) {
            receive(sample)
            return
        }
        val next=pending.observe(SystemClock.elapsedRealtime(),hint==null)
        countdown=next
        if (next.digit==0) startRecording()
        else if (beep && next.digit!=null && pending.digit!=next.digit)
            sound?.startTone(ToneGenerator.TONE_PROP_BEEP,120)
    }
    // A frozen camera never advances the countdown, even if the UI clock keeps ticking.
    LaunchedEffect(preparing) {
        if (!preparing) return@LaunchedEffect
        while (countdown!=null) {
            delay(75L)
            if (countdown?.stale(SystemClock.elapsedRealtime())==true) {
                countdown=RecordingCountdown()
                framingHint="画面已中断，请重新入镜。"
            }
        }
    }
    fun end(label:String) {
        countdown=null
        framingHint=null
        choosing=false
        if(film.busy)film.stop()
        live=false
        clip=null
        counter.pause()
        complete=label
    }
    fun fail(text:String) {
        if(film.busy)film.stop(text)
        end("")
        error=text
    }
    val permission=rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        if(it)start() else denied=true
    }
    val video=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri->
        if(uri!=null){reset();clip=uri}
    }
    val source=clip
    val working=live || source!=null
    BackHandler(working) {
        if(preparing)countdown=null else if(film.busy)film.stop() else end("已停止")
    }
    if(working) {
        val view=LocalView.current
        val activity=context as? Activity
        DisposableEffect(view) {
            val screen=view.keepScreenOn
            val previous=activity?.requestedOrientation
            view.keepScreenOn=true
            if(live) runCatching { activity?.requestedOrientation=ActivityInfo.SCREEN_ORIENTATION_LOCKED }
            onDispose {
                view.keepScreenOn=screen
                if(previous!=null)runCatching {activity.requestedOrientation=previous}
            }
        }
        DisposableEffect(beep) {
            val generator=if(beep)runCatching { ToneGenerator(AudioManager.STREAM_MUSIC,65) }.getOrNull() else null
            sound=generator
            onDispose { sound=null;generator?.release() }
        }
        LifecycleResumeEffect(Unit) {
            onPauseOrDispose {
                if(live || clip!=null) {
                    if(film.busy)film.stop("离开前台，录像已结束。")
                    end("已停止分析")
                }
            }
        }
    }
    if(choosing) {
        ActionChooser(catalog,model,selected,{choosing=false}) { next->
            if(next!=selected) {
                film.switch(next)
                reset()
                selected=next
            }
            choosing=false
        }
    }
    val title=if(working) action.title else "动作纠正"
    Column(Modifier.fillMaxSize()) {
        PageHeader(title,{if(working){if(film.busy)film.stop() else end("已停止")}else back()}) {
            if(!working && !film.busy)LinkText("回看"){library=true}
        }
        if(working) {
            val cameraBox=@Composable { modifier:Modifier->
                Box(modifier.background(Night),contentAlignment=Alignment.Center) {
                    if(source!=null) ClipPose(source,counter,{r,p-> receive(r);progress=p},
                        {end("视频分析完成")},::fail)
                    else key(front,wide,retryStandard,mode) {
                        LivePose(front,wide,retryStandard,counter,
                            preparing || (film.busy && !film.running),film.busy,::receiveLive,::fail,{control,framing->
                            if(control==null)countdown=null
                            camera=control
                            selfie=framing
                        },{failedWide->
                            when {
                                film.busy -> fail("相机中断，录像已结束。")
                                failedWide -> { reframe(); retryStandard=true }
                                mode==CameraMode.AnalysisOnly -> fail("当前镜头不可用，请检查权限或切换镜头。")
                                else -> {
                                    mode=if(mode==CameraMode.Concurrent)CameraMode.PreviewSample else CameraMode.AnalysisOnly
                                    reset()
                                }
                            }
                        },mode,film.paused)
                    }
                    if(preparing) {
                        val prompt=framingHint ?: if(digit==null)"已入镜，请保持位置" else "倒数结束后开始录制"
                        Column(Modifier.padding(horizontal=18.dp).clip(Shape16)
                            .background(Color.Black.copy(alpha=.70f)).padding(horizontal=20.dp,vertical=14.dp),
                            horizontalAlignment=Alignment.CenterHorizontally) {
                            if(digit!=null)Text(digit.toString(),color=Color.White,
                                fontSize=82.sp,lineHeight=90.sp,fontWeight=FontWeight.Bold)
                            Text(prompt,color=Color.White,fontSize=21.sp,lineHeight=29.sp,
                                fontWeight=FontWeight.Bold,textAlign=TextAlign.Center)
                        }
                    } else if(checked==0 || film.paused) Text(if(film.paused)"录制已暂停" else "正在准备本地分析…",
                        color=Color.White,fontSize=14.sp,modifier=Modifier.background(Night.copy(.8f),Shape16).padding(12.dp))
                    if(live) Row(Modifier.align(Alignment.TopStart).padding(12.dp).clip(Shape16)
                        .background(Color.Black.copy(.68f)).padding(horizontal=12.dp,vertical=7.dp),
                        verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(6.dp)){
                        if(film.busy)Box(Modifier.size(9.dp).background(if(film.paused)Color.LightGray else Accent,Shape16))
                        Text(when {
                            film.saving->"正在保存…"
                            film.paused->"已暂停  "+movieTime(film.ms)
                            film.running->movieTime(film.ms)+"   "+movieSize(film.size)
                            film.busy->"正在启动录制…"
                            preparing->"准备中 · 未录制"
                            else->"仅预览 · 未录制"
                        },color=Color.White,fontSize=13.sp,fontWeight=FontWeight.Bold)
                    }
                    if(live && front && !film.busy && !preparing && selfie!=SelfieView.Pending) {
                        val canSwitch=selfie==SelfieView.Standard || selfie==SelfieView.Wide
                        val label=when(selfie) {
                            SelfieView.Wide -> "广角 · 切回标准"
                            SelfieView.Standard -> "标准 · 切到广角"
                            SelfieView.Fallback -> "广角不可用，已用标准"
                            else -> "系统仅提供标准视野"
                        }
                        Text(label, color=Color.White, fontSize=13.sp, fontWeight=FontWeight.Medium,
                            modifier=Modifier.align(Alignment.BottomCenter).padding(bottom=10.dp)
                                .clip(Shape16).background(Color.Black.copy(.72f))
                                .clickable(enabled=canSwitch) {
                                    if (!film.busy) { reframe();wide=!wide }
                                }.padding(horizontal=14.dp,vertical=10.dp))
                    }
                    if(source!=null)LinearProgressIndicator(progress={progress},modifier=Modifier.align(Alignment.BottomCenter).fillMaxWidth(),color=Accent)
                }
            }
            val report = @Composable { modifier:Modifier->
                Column(modifier.verticalScroll(rememberScrollState()).padding(horizontal=16.dp,vertical=8.dp),
                    verticalArrangement=Arrangement.spacedBy(6.dp)) {
                    if(preparing) {
                        Text("稳定入镜后倒数 3 秒，准备期间不录像、不计次。",color=Ink,
                            fontSize=16.sp,lineHeight=22.sp,fontWeight=FontWeight.Medium)
                        CoachButton("立即开始",enabled=camera!=null){startRecording()}
                        CoachButton("取消倒数",bg=Soft,fg=Ink){countdown=null}
                        return@Column
                    }
                    if(film.paused)Caption("暂停期间不录制或计次。")
                    else if(action.hasRules)ReadingBar(action,reading)
                    else Caption("仅检查取景，暂不判断动作是否标准。",color=Ember)
                    val guidance=framingHint.takeIf { live && !film.busy }
                    Text(if(film.paused)"恢复后请重新就位" else guidance ?: reading.message,
                        modifier=Modifier.heightIn(min=42.dp),color=if(guidance!=null || reading.caution)Ember else Ink,
                        fontSize=16.sp,fontWeight=FontWeight.Medium,lineHeight=21.sp)
                    if(error.isNotBlank())Caption(error,color=Ember)
                    if(live && !film.busy) {
                        if(mode==CameraMode.AnalysisOnly)Caption("该镜头不支持同时录制，仅提供实时分析。",color=Ember)
                        Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
                            LinkText("切换镜头",color=Muted){
                                if (!film.busy) { reframe();front=!front }
                            }
                            LinkText("切换动作"){choosing=true}
                            LinkText("结束分析",color=Muted){end("已结束")}
                        }
                        if(mode!=CameraMode.AnalysisOnly)CoachButton("开始录制",enabled=camera!=null&&checked>0) {
                            if (camera!=null && !film.busy) {
                                val hint=framingHint
                                reset()
                                framingHint=hint ?: "请保持单人入镜。"
                                countdown=RecordingCountdown()
                            }
                        }
                    } else if(live) {
                        Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
                            if(film.running && !film.saving) {
                                LinkText(if(film.paused)"继续录制" else "暂停",color=Ink) {counter.pause();film.pauseResume()}
                                LinkText("切换动作"){choosing=true}
                                if(!film.paused)LinkText(if(marker==0)"标记一组" else "标记一组 · "+marker) {marker=film.mark()}
                            }
                        }
                        CoachButton(if(film.saving)"正在保存…" else "停止并保存",bg=Night,enabled=!film.saving){ film.stop() }
                    } else CoachButton("结束分析",bg=Night){end("已结束")}
                }
            }
            BoxWithConstraints(Modifier.fillMaxSize()) {
                if(maxWidth>maxHeight)Row(Modifier.fillMaxSize()) {
                    cameraBox(Modifier.weight(1f).fillMaxHeight())
                    report(Modifier.weight(1f))
                } else Column(Modifier.fillMaxSize()) {
                    // A CameraX viewport resize tears down the encoder. Keep geometry
                    // fixed while messages, count labels and controls change.
                    val controlsHeight=(this@BoxWithConstraints.maxHeight*.40f).coerceAtMost(230.dp)
                    cameraBox(Modifier.fillMaxWidth().weight(1f))
                    report(Modifier.fillMaxWidth().height(controlsHeight))
                }
            }
        } else Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())
            .padding(start=18.dp,end=18.dp,top=4.dp,bottom=24.dp),verticalArrangement=Arrangement.spacedBy(14.dp)) {
            if(film.busy) Caption("正在结束录像并保存，请稍候。")
            if(complete.isNotEmpty()&&!film.busy) {
                CoachCard(color=if(seen>0 || lastVideo!=null)Mist else Peach) {
                    if(action.hasRules) ReadingBar(action,reading.copy(stage=complete,degrees=null))
                    else Text(complete,color=Ink,fontWeight=FontWeight.Bold)
                    if(seen==0)Caption("未识别到完整姿势，请调整构图后再试。",color=Ember)
                    else {
                        Caption("当前动作有可用关节的画面 $seen / $checked 帧")
                        frequent.maxByOrNull { it.value }?.let { Text(it.key,color=Ink) }
                    }
                    if(lastVideo!=null) CoachButton("回看录像 · "+movieTime(film.ms),bg=Night){ replay=lastVideo;library=true }
                    Caption("结果仅供回顾，不会自动写入训练组。")
                }
            }
            if(error.isNotBlank())Caption(error,color=Ember)
            if(denied) {
                Caption("未获相机权限，仍可选择视频分析。",color=Ember)
                LinkText("打开应用设置") {context.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,Uri.parse("package:"+context.packageName)))}
            }
            SectionTitle("本次动作","切换动作"){choosing=true}
            val item=catalog.find { it.id==selected }
            CoachCard(Modifier.clickable{choosing=true},color=Night) {
                Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                    if(item!=null)ExercisePreview(item,model,62.dp)
                    Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(5.dp)) {
                        Text(action.title,fontSize=19.sp,fontWeight=FontWeight.Bold,color=Color.White)
                        Text(action.viewHint,color=Color.LightGray,fontSize=14.sp)
                    }
                    TinyTag(if(action.hasRules) "动作提示" else "取景检查")
                }
                Text(action.instruction,color=Color.White,fontSize=15.sp,lineHeight=22.sp)
                if(!action.hasRules)Caption("可连续录像和标记组数，暂不判断动作是否标准。",color=Color.LightGray)
            }
            Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                Text("相机",color=Ink,modifier=Modifier.weight(1f),fontWeight=FontWeight.Medium)
                Choices(listOf("前置","后置"),listOf(if(front)"前置" else "后置")) {front=it=="前置"}
            }
            if(front)Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                Text("自拍视野",color=Ink,modifier=Modifier.weight(1f),fontWeight=FontWeight.Medium)
                Choices(listOf("标准","优先广角"),listOf(if(wide)"优先广角" else "标准")) {wide=it=="优先广角"}
            }
            Row(verticalAlignment=Alignment.CenterVertically) {
                Text("纠正提示音",fontWeight=FontWeight.Medium,color=Ink,modifier=Modifier.weight(1f))
                Switch(beep,{beep=it})
            }
            CoachButton("开启相机预览",enabled=!film.busy){
                if(ContextCompat.checkSelfPermission(context,Manifest.permission.CAMERA)==PackageManager.PERMISSION_GRANTED)start()
                else permission.launch(Manifest.permission.CAMERA)
            }
            Caption("预览不录像。点「开始录制」后，稳定入镜倒数 3 秒开始无声录制。也可立即开始。录制中可切换动作和标记每组。离开前台、空间不足或相机中断时自动结束并尝试保存。")
            CoachButton("分析已有视频 · 最长 60 秒",bg=Soft,fg=Ink,enabled=!film.busy) {
                runCatching {video.launch(arrayOf("video/*"))}.onFailure{error="当前设备不能选择视频。"}
            }
            Caption("视频仅保存在本机，不上传、不调用大语言模型。关节由本机 ML Kit 识别，Google 可能收集 SDK 性能和使用统计。")
            Caption("请固定机位，保持单人入镜，避开旁人。提示受遮挡和角度影响，不能评判安全性。请勿为计数加大动作幅度。")
        }
    }
}

@Composable
private fun ActionChooser(catalog:List<Exercise>,model:BodyModel,selected:String,close:()->Unit,pick:(String)->Unit) {
    var input by remember { mutableStateOf("") }
    var coachingOnly by remember { mutableStateOf(false) }
    Dialog(onDismissRequest=close) {
        Column(Modifier.fillMaxWidth().fillMaxHeight(.78f).clip(Shape16).background(Color.White).padding(16.dp)) {
            SectionTitle("切换动作","关闭",close)
            OutlinedTextField(input,{input=it.take(35)},singleLine=true,label={Text("动作、肌肉或器械")},modifier=Modifier.fillMaxWidth())
            Row(verticalAlignment=Alignment.CenterVertically){
                Checkbox(coachingOnly,{coachingOnly=it})
                Text("只看有纠正提示的动作",fontSize=14.sp,color=Ink)
            }
            val rows=catalog.filter { (!coachingOnly || actionFor(it.id).hasRules) &&
                (it.name+it.muscle+it.equipment+it.region).contains(input.trim(),ignoreCase=true) }
            LazyColumn(Modifier.weight(1f)) {
                if(rows.isEmpty())item{Caption("没有匹配的动作。")}
                items(rows,key={it.id}){item->
                    Row(Modifier.fillMaxWidth().clickable{pick(item.id)}.padding(vertical=8.dp),
                        verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(10.dp)){
                        ExercisePreview(item,model,44.dp)
                        Column(Modifier.weight(1f)) {
                            Text(item.name,color=if(item.id==selected)Ember else Ink,fontSize=15.sp,fontWeight=FontWeight.Bold)
                            Caption(if(actionFor(item.id).hasRules) "动作提示" else "取景检查")
                        }
                    }
                    HorizontalDivider(color=DividerColor)
                }
            }
        }
    }
}

@Composable
private fun ReadingBar(action:PoseAction,reading:PoseReading) {
    Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(9.dp)) {
        val value=if(action==PoseAction.Plank) String.format(Locale.ROOT,"%.1f 秒",reading.heldMs/1000.0) else reading.reps.toString()+" 次"
        Text(value,color=Ink,fontSize=24.sp,fontWeight=FontWeight.Bold)
        Text(reading.stage,color=Muted,fontSize=14.sp,modifier=Modifier.weight(1f))
        if(reading.degrees!=null)TinyTag(action.angleName+" "+reading.degrees+"°",
            if(reading.caution) Peach else Mist,if(reading.caution) Ember else Leaf)
    }
}

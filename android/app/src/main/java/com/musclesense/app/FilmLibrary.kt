package com.musclesense.app

import android.graphics.SurfaceTexture
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.view.Surface
import android.view.TextureView
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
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
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.compose.LifecycleResumeEffect
import kotlinx.coroutines.*
import java.io.File
import java.text.SimpleDateFormat
import java.util.*

private fun clipStamp(ms:Long):String =
    SimpleDateFormat("yyyy-MM-dd  HH:mm",Locale.ROOT).format(Date(ms))

internal fun movieSize(bytes:Long):String =
    if(bytes < 1024*1024) (bytes/1024).toString()+" KB"
    else String.format(Locale.ROOT,"%.1f MB",bytes/(1024.0*1024))

@Composable
internal fun FilmLibrary(catalog:List<Exercise>,model:BodyModel,initial:String?=null,back:()->Unit) {
    val ctx=LocalContext.current.applicationContext
    val store=remember { FilmStore(ctx) }
    val names=remember(catalog){catalog.associate{it.id to it.name}}
    var picked by rememberSaveable { mutableStateOf(initial) }
    var query by rememberSaveable { mutableStateOf("") }
    var movies by remember { mutableStateOf<List<FilmEntry>?>(null) }
    var failure by remember { mutableStateOf("") }
    var deleting by remember { mutableStateOf<FilmEntry?>(null) }
    val scope=rememberCoroutineScope()
    val listState=rememberLazyListState()
    LaunchedEffect(Unit) {
        movies=withContext(Dispatchers.IO){store.all()}
        if(picked!=null && movies?.none { it.key==picked }==true)picked=null
    }
    fun leave() { if(picked!=null) picked=null else back() }
    BackHandler {leave()}
    fun title(entry:FilmEntry)=entry.exercises.mapNotNull(names::get).joinToString(" · ").ifEmpty{"未完整保存"}
    val playing=movies?.firstOrNull{it.key==picked}
    deleting?.let { item->
        ConfirmPrompt("删除这段录像？","视频、组标记和动作提示将从本机移除，无法恢复。不会删除已保存的训练记录。","删除",{deleting=null}) {
            deleting=null
            picked=null
            scope.launch {
                try {
                    withContext(Dispatchers.IO) {store.delete(item.key)}
                    movies=movies.orEmpty().filterNot { it.key==item.key }
                } catch(e:CancellationException){throw e}
                catch(_:Exception) {failure="删除失败，请重新打开录像列表再试。"}
            }
        }
    }
    Column(Modifier.fillMaxSize()) {
        PageHeader(if(playing!=null)"录像回看" else "训练录像",::leave) {
            if(playing!=null)LinkText("删除",color=Ember){deleting=playing}
        }
        if(playing!=null) {
            key(playing.key) { MovieReview(playing,store.video(playing.key),names) }
            return@Column
        }
        val rows=movies.orEmpty().filter {
            query.isBlank() || (clipStamp(it.created)+" "+title(it)).contains(query.trim(),ignoreCase=true)
        }
        LazyColumn(Modifier.fillMaxSize(),state=listState,contentPadding=PaddingValues(horizontal=18.dp,vertical=8.dp),
            verticalArrangement=Arrangement.spacedBy(14.dp)) {
            item {
                CoachCard(color=Night) {
                    Text(if(movies==null)"正在读取本机录像…" else
                        movies.orEmpty().size.toString()+" 段录像    "+movieSize(movies.orEmpty().sumOf{it.bytes}),
                        fontWeight=FontWeight.Bold,color=Color.White,fontSize=20.sp)
                    Caption("仅存于本机，不会上传或备份。卸载或清除应用数据后将丢失。",color=Color(0xffdce1e9))
                }
            }
            if(failure.isNotBlank())item {Caption(failure,color=Ember)}
            if(!movies.isNullOrEmpty())item {
                OutlinedTextField(query,{query=it.take(60)},label={Text("按动作名或日期筛选")},singleLine=true,
                    modifier=Modifier.fillMaxWidth(),shape=Shape16)
            }
            if(movies!=null && rows.isEmpty())item {
                Caption(if(movies.isNullOrEmpty())"还没有训练录像。到「私教 → 动作纠正」选择动作并开启相机，再点「开始录制」。"
                    else "没有匹配录像。试试动作名或日期，例如 2026-12。")
            }
            items(rows,key={it.key}) { item->
                val ex=catalog.find { it.id==item.exercises.firstOrNull() }
                CoachCard(Modifier.clickable {picked=item.key}) {
                    Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                        Box(Modifier.size(62.dp).clip(Shape16).background(Color.White),contentAlignment=Alignment.Center) {
                            if(ex!=null) ExercisePreview(ex,model,60.dp) else LineIcon(Symbol.Play,Ember)
                        }
                        Column(Modifier.weight(1f),verticalArrangement=Arrangement.spacedBy(5.dp)) {
                            Text(title(item),fontSize=16.sp,fontWeight=FontWeight.Bold,color=Ink,maxLines=2)
                            Caption(clipStamp(item.created))
                            Caption(movieTime(item.length)+"   "+movieSize(item.bytes))
                        }
                        LineIcon(Symbol.Play,Ember)
                    }
                    Row(verticalAlignment=Alignment.CenterVertically) {
                        Caption("组标记 "+item.marks.count { it.kind==FilmKind.Set }+"   动作提示 "+
                            item.marks.count { it.kind==FilmKind.Cue },Modifier.weight(1f))
                        LinkText("删除",color=Muted){deleting=item}
                    }
                    if(item.interrupted) Caption("录像曾中断，请检查文件是否完整。",color=Ember)
                }
            }
        }
    }
}

/** MediaPlayer only ever opens a path obtained from FilmStore in app-private storage. */
@Composable
private fun MovieReview(entry:FilmEntry,file:File,names:Map<String,String>) {
    val context=LocalContext.current
    val view=remember { TextureView(context) }
    var player by remember { mutableStateOf<MediaPlayer?>(null) }
    var ratio by remember { mutableFloatStateOf(16f/9) }
    var playing by remember { mutableStateOf(false) }
    var duration by remember { mutableLongStateOf(entry.length) }
    var at by rememberSaveable { mutableLongStateOf(0L) }
    var scrub by remember { mutableStateOf<Long?>(null) }
    var speed by rememberSaveable { mutableFloatStateOf(1f) }
    var error by remember { mutableStateOf("") }
    var resume by remember { mutableStateOf(false) }
    var filter by rememberSaveable { mutableStateOf("全部") }
    val marks=remember(entry,filter){entry.marks.filter { filter=="全部" || it.kind.title==filter }}
    val eventList=rememberLazyListState()
    LaunchedEffect(filter) { eventList.scrollToItem(0) }
    val current=entry.marks.lastOrNull { it.kind==FilmKind.Exercise && it.at<=at }
    val cue=entry.marks.lastOrNull{ it.kind==FilmKind.Cue && it.at<=at && at-it.at<=3500L && it.at>=(current?.at?:0) }
    fun seek(ms:Long) {
        val target=ms.coerceIn(0L,(duration-1).coerceAtLeast(0))
        runCatching {player?.seekTo(target,MediaPlayer.SEEK_CLOSEST);at=target}
    }
    fun play() {
        val p=player?:return
        runCatching {
            if(at>=duration)seek(0)
            p.start()
            runCatching {p.playbackParams=p.playbackParams.setSpeed(speed)}.onFailure {speed=1f}
            playing=true
        }.onFailure{error="此设备无法播放该文件。"}
    }
    fun pause() { runCatching {player?.pause()};playing=false }
    LifecycleResumeEffect(Unit) {
        resume=true
        onPauseOrDispose {resume=false;pause()}
    }
    LaunchedEffect(playing,player) {
        while(playing&&player!=null) {
            runCatching {player?.currentPosition?.let { at=it.toLong() }}
            delay(160)
        }
    }
    LaunchedEffect(file) {
        val measured=withContext(Dispatchers.IO) {
            val info=MediaMetadataRetriever()
            try {
                info.setDataSource(file.path)
                val w=info.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toFloatOrNull()?:0f
                val h=info.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toFloatOrNull()?:0f
                val angle=info.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull()?:0
                if(w<=0f || h<=0f)null else if(angle%180==0)w/h else h/w
            } catch(_:Exception){null}finally{runCatching {info.release()}}
        }
        if(measured!=null)ratio=measured
    }
    DisposableEffect(view,file) {
        var active:MediaPlayer?=null
        fun release() {
            active?.release()
            player=null;active=null;playing=false
        }
        fun prepare(texture:SurfaceTexture) {
            if(active!=null)return
            try {
                val p=MediaPlayer()
                active=p
                val surface=Surface(texture)
                try {p.setSurface(surface)}finally{surface.release()}
                p.setDataSource(file.path)
                p.setVolume(0f,0f)
                p.setOnPreparedListener { ready->
                    if(active===ready) {
                        player=ready
                        duration=ready.duration.toLong().coerceAtLeast(1)
                        seek(at)
                        // Show a still frame and let the user choose when to play.
                    }
                }
                p.setOnCompletionListener {if(active===it){playing=false;at=duration}}
                p.setOnErrorListener { origin, _, _ ->
                    if(origin===active) {
                        player=null;playing=false;error="此录像未能播放。文件可能因中断而不完整。"
                    }
                    true
                }
                p.prepareAsync()
            } catch(_:Exception){release();error="无法打开本机录像。"}
        }
        view.surfaceTextureListener=object:TextureView.SurfaceTextureListener {
            override fun onSurfaceTextureAvailable(t:SurfaceTexture,w:Int,h:Int)=prepare(t)
            override fun onSurfaceTextureDestroyed(t:SurfaceTexture):Boolean {release();return true}
            override fun onSurfaceTextureSizeChanged(t:SurfaceTexture,w:Int,h:Int){}
            override fun onSurfaceTextureUpdated(t:SurfaceTexture){}
        }
        view.surfaceTexture?.let(::prepare)
        onDispose {view.surfaceTextureListener=null;release()}
    }

    val screen=@Composable { mod:Modifier ->
        Box(mod.background(Color.Black),contentAlignment=Alignment.Center) {
            AndroidView(factory={view},modifier=Modifier.aspectRatio(ratio))
            if(player==null) Text(error.ifBlank{"正在读取…"},color=Color.White,modifier=Modifier.padding(20.dp))
            if(cue!=null) Text(cue.text,Modifier.align(Alignment.BottomCenter).padding(10.dp)
                .clip(Shape16).background(Night.copy(.85f)).padding(10.dp),color=Color.White,fontSize=14.sp)
        }
    }
    val controls=@Composable { mod:Modifier->
        Column(mod.padding(horizontal=16.dp)) {
            Row(verticalAlignment=Alignment.CenterVertically) {
                LinkText(if(playing)"暂停" else "播放"){if(playing)pause() else if(resume)play()}
                Spacer(Modifier.width(8.dp))
                Caption(movieTime(scrub?:at)+" / "+movieTime(duration),Modifier.weight(1f))
                LinkText(if(speed==1f)"1×" else speed.toString()+"×") {
                    speed=when(speed){1f->0.5f;0.5f->0.75f;0.75f->1.5f;else->1f}
                    if(playing) play()
                }
            }
            Slider(value=(scrub?:at).toFloat().coerceIn(0f,duration.toFloat().coerceAtLeast(1f)),
                valueRange=0f..duration.toFloat().coerceAtLeast(1f),enabled=player!=null,
                onValueChange={scrub=it.toLong()},onValueChangeFinished={scrub?.let(::seek);scrub=null},
                colors=SliderDefaults.colors(thumbColor=Accent,activeTrackColor=Accent))
            Text(names[current?.exercise]?:"训练录像",fontWeight=FontWeight.Bold,fontSize=17.sp,color=Ink,maxLines=1)
            LazyRow(horizontalArrangement=Arrangement.spacedBy(6.dp)) {
                items(listOf("全部")+FilmKind.entries.map{it.title}) { option->
                    LinkText(option,color=if(option==filter)Ember else Muted){ filter=option }
                }
            }
            LazyColumn(Modifier.fillMaxSize(),state=eventList) {
                if(marks.isEmpty())item{Caption("没有相关标记。")}
                items(marks) { event->
                    val tint=if(event.kind==FilmKind.Cue)Ember else Ink
                    Row(Modifier.fillMaxWidth().clickable {seek(event.at);if(resume)play()}
                        .padding(vertical=12.dp),verticalAlignment=Alignment.CenterVertically,
                        horizontalArrangement=Arrangement.spacedBy(12.dp)){
                        Text(movieTime(event.at),fontSize=14.sp,color=Ember)
                        Column(Modifier.weight(1f)) {
                            Text(if(event.kind==FilmKind.Exercise)names[event.exercise]?:event.text else event.text,
                                color=tint,fontWeight=FontWeight.Medium,fontSize=15.sp)
                            Caption(if(event.kind==FilmKind.Exercise)event.text else names[event.exercise].orEmpty())
                        }
                        LineIcon(Symbol.Chevron,Muted,16.dp)
                    }
                    HorizontalDivider(color=DividerColor)
                }
            }
        }
    }
    BoxWithConstraints(Modifier.fillMaxSize()){
        if(maxWidth>maxHeight) Row {
            screen(Modifier.weight(1f).fillMaxHeight())
            controls(Modifier.weight(1f))
        } else Column {
            screen(Modifier.fillMaxWidth().weight(.47f))
            controls(Modifier.weight(.53f))
        }
    }
}

package com.musclesense.app

import android.content.Context
import android.media.MediaMetadataRetriever
import android.util.AtomicFile
import androidx.camera.video.FileOutputOptions
import androidx.camera.video.Recording
import androidx.camera.video.VideoRecordEvent
import androidx.camera.view.LifecycleCameraController
import androidx.camera.view.video.AudioConfig
import androidx.compose.runtime.*
import androidx.core.content.ContextCompat
import kotlinx.coroutines.*
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

/** Only MP4 plus discrete events. Never serialize landmarks or use public media storage. */
internal class FilmStore(context:Context) {
    private val root=File(context.noBackupFilesDir,"training-clips")
    private val valid=Regex("[a-f0-9-]{36}")
    private fun path(key:String,ext:String):File {
        require(valid.matches(key))
        return File(root,"$key.$ext")
    }
    fun video(key:String)=path(key,"mp4")
    private fun sidecar(key:String) = AtomicFile(path(key,"json"))
    fun begin(key:String):File {
        check(root.isDirectory || root.mkdirs())
        val file=video(key)
        check(!file.exists())
        check(root.usableSpace>128L*1024*1024)
        inUse.add(key)
        return file
    }
    fun release(key:String) {inUse.remove(key)}
    fun lowSpace() = root.usableSpace<80L*1024*1024
    private fun write(entry:FilmEntry) {
        val marks=JSONArray()
        for(mark in entry.marks) marks.put(JSONObject().put("at",mark.at)
            .put("kind",mark.kind.name).put("exercise",mark.exercise).put("text",mark.text))
        val bytes=JSONObject().put("time",entry.created).put("length",entry.length)
            .put("marks",marks).put("interrupted",entry.interrupted).toString().toByteArray()
        val meta=sidecar(entry.key)
        val out=meta.startWrite()
        try {out.write(bytes);meta.finishWrite(out)}
        catch(e:Exception){meta.failWrite(out);throw e}
    }
    private fun read(key:String):FilmEntry {
        val file=video(key)
        val data=JSONObject(sidecar(key).readFully().toString(Charsets.UTF_8))
        val marks=data.getJSONArray("marks")
        val list=List(marks.length()) { i->
            val item=marks.getJSONObject(i)
            FilmMark(item.getLong("at"),item.getString("exercise"),FilmKind.valueOf(item.getString("kind")),item.getString("text"))
        }
        return FilmEntry(key,data.getLong("time"),data.getLong("length"),list,data.optBoolean("interrupted"),file.length())
    }
    private fun duration(file:File):Long {
        val r=MediaMetadataRetriever()
        return try {
            r.setDataSource(file.path)
            r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()?:0L
        } catch(_:Exception) {0L} finally {runCatching { r.release() }}
    }
    fun all():List<FilmEntry> {
        return root.listFiles().orEmpty().asSequence().filter {
            it.isFile && it.extension=="mp4" && valid.matches(it.nameWithoutExtension)
        }.mapNotNull { file->
            val key=file.nameWithoutExtension
            if(key in inUse)return@mapNotNull null
            // A killed process may leave a file after a checkpoint. Let the owner
            // play or remove it rather than discarding a potentially valid movie.
            val row=runCatching { read(key) }.getOrNull()
            when {
                row==null -> FilmEntry(key,file.lastModified(),duration(file),emptyList(),true,file.length())
                row.interrupted && row.length==0L -> row.copy(length=duration(file))
                else -> row
            }
        }.sortedByDescending { it.created }.toList()
    }
    fun delete(key:String) {
        check(key !in inUse)
        val file=video(key)
        check(!file.exists() || file.delete())
        sidecar(key).delete()
    }
    fun checkpoint(entry:FilmEntry) {
        writer.launch { runCatching { write(entry.copy(length=0L,interrupted=true)) } }
    }
    fun finalize(entry:FilmEntry,notice:String,callback:(FilmEntry?,String)->Unit) {
        writer.launch {
            val file=video(entry.key)
            var text=notice
            var saved:FilmEntry?=null
            try {
                if(!file.isFile || file.length()==0L) {
                    file.delete()
                    sidecar(entry.key).delete()
                    text=notice.ifBlank{"视频为空，未保存。请等待录制计时开始后再结束。"}
                } else {
                    val measured=duration(file)
                    val result=entry.copy(length=measured.takeIf{it>0}?:entry.length,
                        interrupted=entry.interrupted || measured==0L,bytes=file.length())
                    if(measured==0L)text="录制未完整结束。已保留文件，请检查能否播放。"
                    saved=result
                    write(result)
                }
            } catch(_:Exception) {
                text="录像索引写入失败。视频若已生成，会保留在训练录像中。"
            } finally {
                release(entry.key)
                withContext(Dispatchers.Main) {callback(saved,text)}
            }
        }
    }
    companion object {
        private val inUse=ConcurrentHashMap.newKeySet<String>()
        // Finalization must outlive screen disposal. Never hold the view or activity here.
        private val writer=CoroutineScope(SupervisorJob()+Dispatchers.IO.limitedParallelism(1))
    }
}

/** CameraX callbacks and marker insertion are serialized on the main executor. */
internal class FilmRecorder(
    private val context:Context,
    private val store:FilmStore,
    private val onSaved:(FilmEntry?,String)->Unit
) {
    private var capture:Recording?=null
    private var timeline:FilmTimeline?=null
    private var key=""
    private var created=0L
    private var nextSpaceCheck=0L
    private var nextJournal=0L
    private var stopNote=""
    var ms by mutableLongStateOf(0);private set
    var size by mutableLongStateOf(0);private set
    var busy by mutableStateOf(false);private set
    var running by mutableStateOf(false);private set
    var saving by mutableStateOf(false);private set
    var paused by mutableStateOf(false);private set

    private fun row()=FilmEntry(key,created,ms,timeline!!.snapshot())
    private fun checkpoint() {store.checkpoint(row());nextJournal=ms+15_000}
    fun mark():Int {
        if(!running||saving||paused)return 0
        val n=timeline!!.set(ms)
        checkpoint()
        return n
    }
    fun switch(id:String) {
        if(!running || saving)return
        timeline!!.switch(id,ms)
        checkpoint()
    }
    fun receive(row:PoseReading):Boolean {
        if(!running || saving || paused)return false
        return timeline!!.read(ms,row).also { if(it)checkpoint() }
    }

    // Explicit AudioConfig.AUDIO_DISABLED. No microphone permission is requested.
    @android.annotation.SuppressLint("MissingPermission")
    fun start(controller:LifecycleCameraController,id:String):String {
        if(busy)return "请先结束当前录制"
        key=UUID.randomUUID().toString()
        val output=try {store.begin(key)} catch(_:Exception){return "请检查可用空间，开始录制至少需要 128 MB。"}
        created=System.currentTimeMillis()
        ms=0;size=0;stopNote="";nextSpaceCheck=0L
        timeline=FilmTimeline(id)
        busy=true;paused=false;running=false;saving=false
        return try {
            capture=controller.startRecording(FileOutputOptions.Builder(output).build(), AudioConfig.AUDIO_DISABLED,
                ContextCompat.getMainExecutor(context)) { event ->
                val stats=event.recordingStats
                ms=maxOf(ms,stats.recordedDurationNanos/1_000_000)
                size=stats.numBytesRecorded
                when(event) {
                    is VideoRecordEvent.Start -> {running=true;checkpoint()}
                    is VideoRecordEvent.Pause -> paused=true
                    is VideoRecordEvent.Resume -> paused=false
                    is VideoRecordEvent.Finalize -> {
                        saving=true;running=false;capture=null
                        val message=stopNote.ifBlank {
                            when(event.error) {
                                VideoRecordEvent.Finalize.ERROR_NONE -> ""
                                VideoRecordEvent.Finalize.ERROR_INSUFFICIENT_STORAGE -> "存储空间不足，录像已停止。"
                                VideoRecordEvent.Finalize.ERROR_SOURCE_INACTIVE -> "镜头中断，录像已停止。"
                                VideoRecordEvent.Finalize.ERROR_NO_VALID_DATA -> "没有可编码的画面，请检查镜头后重试。"
                                else -> "录像被中断，请检查可用空间与镜头。"
                            }
                        }
                        store.finalize(row().copy(interrupted=message.isNotEmpty()),message){result,warning->
                            busy=false;running=false;saving=false;paused=false;timeline=null
                            onSaved(result,warning)
                        }
                    }
                    is VideoRecordEvent.Status -> if(!saving) {
                        if(ms>=nextJournal)checkpoint()
                        if(ms>=nextSpaceCheck) {
                            nextSpaceCheck=ms+2_000
                            if(store.lowSpace())stop("存储空间不足，已提前停止录制。")
                        }
                    }
                }
            }
            ""
        } catch(_:Exception) {
            busy=false;capture=null;timeline=null
            if(output.length()==0L)output.delete()
            store.release(key)
            "当前设备无法开始录制，请重试或切换镜头。"
        }
    }
    fun pauseResume() {
        if(!running||saving)return
        timeline?.breakCue()
        runCatching {if(paused)capture?.resume() else capture?.pause()}
            .onFailure {stop("录制中断。")}
    }
    fun stop(note:String="") {
        if(!busy||saving)return
        stopNote=note
        saving=true
        capture?.stop()
    }
}

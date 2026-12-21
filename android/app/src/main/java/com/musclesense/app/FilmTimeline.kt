package com.musclesense.app

import java.util.Locale

/** Timestamps follow the encoded stream. No wall-clock jumps or unrecorded pauses. */
internal enum class FilmKind(val title:String) {
    Exercise("动作"), Set("组"), Cue("提示"), Rep("次数")
}
internal data class FilmMark(
    val at:Long,val exercise:String,val kind:FilmKind,val text:String
)
internal data class FilmEntry(
    val key:String, val created:Long,val length:Long,val marks:List<FilmMark>,
    val interrupted:Boolean=false,val bytes:Long=0,
) {
    val exercises get() = marks.filter { it.kind==FilmKind.Exercise }.map { it.exercise }.distinct()
}

internal class FilmTimeline(first:String) {
    private var exercise=first
    private var sets=0
    private var reps=0
    private var lastFault=""
    private var lastFaultAt=-10_000L
    private var candidate=""
    private var firstFault=0L
    private val events=mutableListOf(FilmMark(0L,exercise,FilmKind.Exercise,"开始录制"))
    fun snapshot()=events.toList()
    fun breakCue() { candidate="";firstFault=0L;lastFault="";lastFaultAt=-10_000L }
    fun switch(next:String,at:Long) {
        if(next==exercise)return
        exercise=next
        sets=0;reps=0;breakCue()
        events+=FilmMark(at,exercise,FilmKind.Exercise,"切换动作")
    }
    fun set(at:Long):Int {
        sets++
        events+=FilmMark(at,exercise,FilmKind.Set,"第 "+sets+" 组")
        return sets
    }
    /** One marker for a sustained warning. Suppress isolated frames and tone spam. */
    fun read(at:Long,row:PoseReading):Boolean {
        if(row.reps>reps) {
            reps=row.reps
            events+=FilmMark(at,exercise,FilmKind.Rep,"第 "+reps+" 次")
        }
        if(!row.caution || row.side==null) {
            candidate=""
            if(at-lastFaultAt>=6_000) lastFault=""
            return false
        }
        if(row.message!=candidate) {
            candidate=row.message;firstFault=at
            return false
        }
        if(at-firstFault<240 || candidate==lastFault || at-lastFaultAt<2_500)return false
        events+=FilmMark(at,exercise,FilmKind.Cue,row.message)
        lastFault=row.message;lastFaultAt=at
        return true
    }
}

internal fun movieTime(ms:Long):String {
    val sec=ms.coerceAtLeast(0)/1000
    return if(sec<3600) String.format(Locale.ROOT,"%02d:%02d",sec/60,sec%60)
    else String.format(Locale.ROOT,"%d:%02d:%02d",sec/3600,sec/60%60,sec%60)
}

package com.musclesense.app

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.window.Dialog
import kotlinx.coroutines.*
import java.io.File
import java.util.UUID

private fun attachment(ctx:Context,id:String)=File(ctx.noBackupFilesDir,"report-${UUID.fromString(id)}")
private fun staged(ctx:Context,token:String)=File(ctx.cacheDir,"attach-${UUID.fromString(token)}")
internal fun clearStage(ctx:Context,token:String?) {
    if(!token.isNullOrBlank()) staged(ctx,token).delete()
}
internal fun removeAttachment(ctx:Context,id:String) { attachment(ctx,id).delete() }

// null keeps the existing report. An empty token explicitly detaches it.
internal fun commitWithAttachment(ctx:Context,id:String,token:String?,save:()->String?):String? {
    if(token==null) return save()
    val file=attachment(ctx,id)
    val old=File(ctx.cacheDir,"attach-${UUID.randomUUID()}")
    val scratch=if(token.isBlank()) null else staged(ctx,token)
    if(scratch!=null && !scratch.exists()) return "暂存的原件已失效，请重新选择。"
    if(file.exists() && !file.renameTo(old)) return "无法更新报告原件，请检查可用空间。"
    if(scratch!=null && !scratch.renameTo(file)) {
        if(old.exists()) old.renameTo(file)
        return "未能保存报告，请重试。"
    }
    val failure=save()
    if(failure!=null) {
        if(scratch!=null) file.renameTo(scratch)
        if(old.exists()) old.renameTo(file)
    } else old.delete()
    return failure
}

private data class Paper(val page:Bitmap,val count:Int)
private fun openPaper(file:File,page:Int):Paper {
    if(file.inputStream().use { it.read() } == '%'.code) {
        ParcelFileDescriptor.open(file,ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
            PdfRenderer(fd).use { doc ->
                doc.openPage(page.coerceIn(0,doc.pageCount-1)).use { p ->
                    require(p.height>0 && p.width>0)
                    val scale=2024.0/maxOf(p.width,p.height)
                    val b=Bitmap.createBitmap(maxOf(1,(scale*p.width).toInt()),maxOf(1,(scale*p.height).toInt()),Bitmap.Config.ARGB_8888)
                    b.eraseColor(android.graphics.Color.WHITE)
                    p.render(b,null,null,PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                    return Paper(b,doc.pageCount)
                }
            }
        }
    }
    val options=BitmapFactory.Options().apply{inJustDecodeBounds=true}
    BitmapFactory.decodeFile(file.path,options)
    require(options.outWidth in 1..24000 && options.outHeight in 1..24000)
    while(maxOf(options.outHeight,options.outWidth)/options.inSampleSize.coerceAtLeast(1) > 2304) {
        options.inSampleSize=options.inSampleSize.coerceAtLeast(1)*2
    }
    options.inJustDecodeBounds=false
    return Paper(requireNotNull(BitmapFactory.decodeFile(file.path,options)),1)
}

@Composable
internal fun AttachmentView(id:String,token:String?=null,change:((String?)->Unit)?=null,loading:(Boolean)->Unit={}) {
    val ctx=LocalContext.current
    val scope=rememberCoroutineScope()
    var error by remember{mutableStateOf("")}
    var pending by remember{mutableStateOf(false)}
    var viewing by remember{mutableStateOf(false)}
    val file=when {
        token==null -> attachment(ctx,id)
        token.isEmpty()->null
        else->staged(ctx,token)
    }?.takeIf{it.exists()}
    val open=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if(uri!=null && change!=null) scope.launch {
            pending=true; loading(true)
            error=""
            val key=UUID.randomUUID().toString()
            val copy=staged(ctx,key)
            try {
                withContext(Dispatchers.IO) {
                    requireNotNull(ctx.contentResolver.openInputStream(uri)).use { input ->
                        copy.outputStream().use { out->
                            val buffer=ByteArray(16384)
                            var total=0
                            while(true) {
                                val n=input.read(buffer)
                                if(n<=0) break
                                total+=n
                                require(total<=5*1024*1024)
                                out.write(buffer,0,n)
                            }
                        }
                    }
                    openPaper(copy,0).page.recycle()
                }
                clearStage(ctx,token); change(key)
                viewing=true
            } catch(e:CancellationException){copy.delete();throw e}
              catch(_:Exception){copy.delete();error="无法打开，请选取 5 MiB 内的图片或非加密 PDF。"}
            finally{pending=false; loading(false)}
        }
    }
    if(file!=null || change!=null) {
        Column(verticalArrangement=Arrangement.spacedBy(4.dp)) {
            if(file!=null) ArrowRow("已附报告原件","点按查看，支持双指缩放"){viewing=true}
            if(change!=null) {
                Row(Modifier.fillMaxWidth(),verticalAlignment=Alignment.CenterVertically) {
                    LinkText(if(file==null)"附上图片或 PDF" else "替换原件") {
                        if(!pending) open.launch(arrayOf("image/*","application/pdf"))
                    }
                    Spacer(Modifier.weight(1f))
                    if(file!=null) LinkText("移除",color=Muted){if(!pending){clearStage(ctx,token);change("")}}
                }
                Caption("最多一份原件（5 MiB），仅在本机留存。请对照报告手动填写指标。")
            }
            if(error.isNotBlank()) Caption(error,color=Ember)
            if(pending) LinearProgressIndicator(Modifier.fillMaxWidth())
        }
    }
    if(viewing && file!=null) Dialog(onDismissRequest={viewing=false}) {
        Column(Modifier.clip(Shape16).background(Color.White).padding(12.dp)) {
            var page by remember {mutableIntStateOf(0)}
            var failed by remember {mutableStateOf(false)}
            var paper by remember {mutableStateOf<Paper?>(null)}
            LaunchedEffect(file,page) {
                paper=null; failed=false
                try {paper=withContext(Dispatchers.IO){openPaper(file,page)}}
                catch(e:CancellationException){throw e}
                catch(_:Exception){failed=true}
            }
            val doc=paper
            Row(verticalAlignment=Alignment.CenterVertically) {
                Text("报告原件",Modifier.weight(1f),color=Ink,fontWeight=FontWeight.Bold)
                LinkText("关闭"){viewing=false}
            }
            if(failed) Caption("无法预览此页，请检查原件格式。",color=Ember)
            else if(doc==null) LinearProgressIndicator(Modifier.fillMaxWidth())
            else {
                var zoom by remember(page) {mutableFloatStateOf(1f)}
                var shift by remember(page) {mutableStateOf(androidx.compose.ui.geometry.Offset.Zero)}
                Box(Modifier.fillMaxWidth().fillMaxHeight(.68f).clip(RoundedCornerShape(6.dp)).pointerInput(doc) {
                    detectTransformGestures { _,pan,z,_ ->
                        zoom=(zoom*z).coerceIn(1f,6f)
                        val x=size.width*(zoom-1)/2
                        val y=size.height*(zoom-1)/2
                        shift=androidx.compose.ui.geometry.Offset((shift.x+pan.x).coerceIn(-x,x),(shift.y+pan.y).coerceIn(-y,y))
                    }
                }) {
                    Image(doc.page.asImageBitmap(),"报告第 ${page+1} 页",Modifier.fillMaxSize().graphicsLayer {
                        scaleX=zoom;scaleY=zoom;translationX=shift.x;translationY=shift.y
                    })
                }
                if(doc.count>1) Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.SpaceBetween,
                    modifier=Modifier.fillMaxWidth()){
                    LinkText("上一页"){if(page>0)page--}
                    Caption("${page+1} / ${doc.count}")
                    LinkText("下一页"){if(page+1<doc.count)page++}
                }
            }
        }
    }
}

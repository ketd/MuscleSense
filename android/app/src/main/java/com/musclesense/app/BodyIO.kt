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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import kotlinx.coroutines.*
import java.io.IOException

@Composable
internal fun BodyImport(c:CoachContext,back:()->Unit,manual:()->Unit,exportFirst:Boolean,done:(Int)->Unit) {
    val context=LocalContext.current
    val store=c.bodyStore
    val scope=rememberCoroutineScope()
    var text by remember {mutableStateOf("")}
    var date by rememberSaveable {mutableStateOf(c.today)}
    var source by rememberSaveable {mutableStateOf("导入")}
    var preview by remember { mutableStateOf<BodyPreview?>(null) }
    var busy by remember {mutableStateOf(false)}
    var issue by remember {mutableStateOf("")}
    var exporting by rememberSaveable {mutableStateOf("")}
    var ask by rememberSaveable {mutableStateOf(exportFirst)}
    var notice by remember {mutableStateOf("")}
    val scroll=rememberScrollState()
    LaunchedEffect(issue,notice) {
        if(issue.isNotBlank() || notice.isNotBlank()) scroll.scrollTo(0)
    }
    fun read(parse:()->BodyPreview) {
        if(busy) return
        issue="";notice=""
        scope.launch {
            busy=true
            try {
                preview=withContext(Dispatchers.IO){parse()}
            } catch (e:CancellationException){ throw e }
              catch (_:Exception){ issue="无法读取文件。请检查格式和文件访问权限。"}
            finally {busy=false}
        }
    }
    val open=rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri->
        if(uri!=null) read {
            context.contentResolver.openInputStream(uri)?.use { store.propose(it,date,source) }
                ?: throw IOException()
        }
    }
    val create=rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("text/csv")) { uri->
        if(uri!=null) scope.launch {
            val template=exporting=="template"
            issue="";notice="";busy=true
            try {
                val records=store.records
                withContext(Dispatchers.IO) {
                    val bytes=if(template) store.template() else store.export(records)
                    context.contentResolver.openOutputStream(uri,"wt")?.use { it.write(bytes) } ?: throw IOException()
                }
                notice=if(template)"已导出空白模板" else "已导出 ${records.size} 条体测记录"
            } catch(e:CancellationException){throw e}
              catch(_:Exception){issue="无法写入文件，请更换保存位置后重试。"}
            finally{busy=false}
        }
    }
    if(ask) ConfirmPrompt("导出体测数据？","CSV 包含所有体测记录的原始数值、来源与备注。附件和推算结果不会导出。请选择可信位置保存。","选择位置",{ask=false}) {
        exporting="data"; create.launch("MuscleSense-${c.today}.csv")
    }
    val batch=preview
    if(batch!=null) {
        BatchReview(c,batch,{preview=null},done)
        return
    }
    val exit=discardEdits(text.isNotBlank(),back)
    BackHandler(busy) {}
    Column(Modifier.fillMaxSize().imePadding()) {
        PageHeader("导入与导出",{if(!busy) exit()})
        Column(Modifier.fillMaxSize().verticalScroll(scroll).padding(horizontal=20.dp,vertical=6.dp),
            verticalArrangement=Arrangement.spacedBy(11.dp)) {
            if(issue.isNotEmpty()) Caption(issue,color=Ember)
            if(notice.isNotEmpty()) Caption(notice,color=Leaf)
            if(busy) LinearProgressIndicator(Modifier.fillMaxWidth())
            SectionTitle("导入数据","下载模板") {
                if(!busy) {
                    exporting="template";create.launch("MuscleSense-template.csv")
                }
            }
            CoachCard {
                Text("体测报告或化验表格",fontSize=17.sp,color=Ink,fontWeight=FontWeight.SemiBold)
                Caption("CSV、TSV、TXT 或 XLSX 首张工作表。文件上限 5 MiB，每批最多 500 条。读取后先预览，确认后写入。")
                CoachButton("选择数据文件",enabled=!busy) {
                    open.launch(arrayOf("*/*"))
                }
                ArrowRow("照片或 PDF 原件","手动录入数值并附上原件，不自动识别。") {if(!busy)manual()}
            }
            Caption("缺少日期或来源时，使用以下默认值。表格按行记录，或采用「项目、结果、单位」三列。")
            DateRow("默认日期",date){date=it}
            InputBox(source,"默认来源"){source=it.take(100)}
            SectionTitle("粘贴数据",if(text.isBlank())"填入示例" else "清空") {
                text=if(text.isBlank())"date,source,weight[kg],fatPct[%],waist[cm]\n$date,示例,69.5,19.3,75.2" else ""
            }
            OutlinedTextField(text,{ if(it.length<=100000) text=it else issue="粘贴内容过长，请使用文件导入。" },
                Modifier.fillMaxWidth(),minLines=4,maxLines=10,shape=Shape16,
                placeholder={Text("从表格复制并粘贴，首行包含指标名称。请移除姓名和证件号码等信息。",fontSize=14.sp)})
            CoachButton("预览粘贴内容",bg=Night,enabled=text.isNotBlank() && !busy){read{store.propose(text,date,source)}}
            HorizontalDivider(color=DividerColor)
            SectionTitle("导出体测历史")
            Caption("导出为 UTF-8 CSV。报告图片、PDF 及估算值不在文件内。")
            CoachButton("导出 ${store.records.size} 条体测记录",bg=Soft,fg=Ink,enabled=store.records.isNotEmpty()&&!busy){ask=true}
            Spacer(Modifier.height(12.dp))
        }
    }
}

@Composable
private fun BatchReview(c:CoachContext,batch:BodyPreview,back:()->Unit,done:(Int)->Unit) {
    var selected by remember(batch) { mutableStateOf(batch.records.mapTo(mutableSetOf()){it.id}.toSet()) }
    var expanded by remember(batch){mutableStateOf<String?>(batch.records.firstOrNull()?.id)}
    var error by remember {mutableStateOf("")}
    BackHandler(onBack=back)
    Column(Modifier.fillMaxSize()) {
        PageHeader("核对导入内容",back)
        LazyColumn(Modifier.fillMaxWidth().weight(1f),contentPadding=PaddingValues(horizontal=20.dp,vertical=6.dp),
            verticalArrangement=Arrangement.spacedBy(12.dp)) {
            item {
                CoachCard(color=if(batch.issues.isEmpty()) Mist else Peach) {
                    Text("可导入 ${batch.records.size} 条   ·   跳过 ${batch.skipped} 条",color=Ink,fontWeight=FontWeight.Bold,fontSize=18.sp)
                    Caption("只保存勾选的记录。请核对日期、来源、数值和单位，已有数据不会被覆盖。")
                    if(batch.issues.isNotEmpty()) Text("导入提示（${batch.issues.size}）",fontWeight=FontWeight.Bold,color=Ember)
                }
            }
            items(batch.issues){ Caption(it,color=Ember) }
            if(batch.records.size>1) item {
                SectionTitle("待导入",if(selected.size==batch.records.size)"取消全选" else "全选"){
                    selected=if(selected.size==batch.records.size) emptySet() else batch.records.map{it.id}.toSet()
                }
            }
            items(batch.records,key={it.id}) { record->
                CoachCard {
                    Row(verticalAlignment=Alignment.CenterVertically) {
                        Checkbox(record.id in selected,onCheckedChange={ checked->
                            selected=if(checked)selected+record.id else selected-record.id
                        })
                        Text("${record.date}  ·  ${record.source.ifBlank{"导入"}}",Modifier.weight(1f),fontSize=16.sp,fontWeight=FontWeight.SemiBold,color=Ink)
                        LinkText(if(record.id==expanded)"收起" else "展开") {expanded=if(record.id==expanded)null else record.id}
                    }
                    if(record.id==expanded) {
                        if(record.note.isNotBlank()) Caption(record.note)
                        BodyValues(record,c.bodyStore.metrics,false)
                    } else Caption(record.shortText(c.bodyStore.metrics))
                }
            }
        }
        HorizontalDivider(color=DividerColor)
        if(error.isNotBlank()) Caption(error,Modifier.padding(horizontal=20.dp),Ember)
        if(batch.records.isEmpty()) CoachButton("返回修改",Modifier.fillMaxWidth().padding(horizontal=20.dp,vertical=10.dp),onClick=back)
        else CoachButton("确认导入 ${selected.size} 条",Modifier.fillMaxWidth().padding(horizontal=20.dp,vertical=10.dp),enabled=selected.isNotEmpty()) {
            val rows=batch.records.filter{it.id in selected}.map{it.snap(c.planner.profile,c.today)}
            val problem=c.bodyStore.addAll(rows)
            if(problem==null) done(rows.size) else error=problem
        }
    }
}

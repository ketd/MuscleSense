package com.musclesense.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.google.mlkit.genai.common.FeatureStatus
import kotlinx.coroutines.*

@Composable
internal fun CoachTools(c:CoachContext) {
    Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.spacedBy(12.dp)) {
        listOf("chat","pose").forEach { id ->
            val chat = id=="chat"
            Column(Modifier.weight(1f).clip(Shape16).background(if(chat)Night else Peach)
                .clickable { c.tool(id) }.padding(15.dp),verticalArrangement=Arrangement.spacedBy(6.dp)) {
                Row(Modifier.fillMaxWidth(),horizontalArrangement=Arrangement.SpaceBetween) {
                    TinyTag(if(chat)"问答" else "姿态",if(chat)Color(0xff393d43) else Color.White,if(chat)Color(0xffffbc9d) else Ember)
                    LineIcon(Symbol.External,if(chat)Color.LightGray else Ember,18.dp)
                }
                Text(if(chat)"问私教" else "动作纠正",fontSize=19.sp,fontWeight=FontWeight.Bold,
                    color=if(chat)Color.White else Ink)
                Caption(if(chat)"训练与发力" else "连续录制与回看",color=if(chat)Color.LightGray else Muted)
            }
        }
    }
}

private enum class ChatMode(val label:String) {
    DEVICE("设备模型"), CUSTOM("自定义服务"), GUIDE("动作资料")
}

// Mode switches discard the conversation. Secrets, prompts and responses are never persisted.
private class ChatPreferences(val mode:ChatMode, val address:String,val model:String,val token:String="")
private class ChatSend(val client:CoachEndpoint,val question:String,val messages:List<ChatLine>,val notes:TechniqueNotes?)

@Composable
internal fun AskCoach(catalog:List<Exercise>,plan:List<PlanMove>,initial:String?=null,back:()->Unit,bodyModel:BodyModel=BodyModel.Male) {
    val context=LocalContext.current
    val prefs=remember { context.getSharedPreferences("coach-model",0) }
    var config by remember { mutableStateOf(ChatPreferences(ChatMode.GUIDE,prefs.getString("url","").orEmpty(),prefs.getString("name","").orEmpty())) }
    var input by remember { mutableStateOf("") }
    var movement by remember { mutableStateOf(initial ?: plan.firstOrNull()?.id ?: "squat") }
    val current=catalog.firstOrNull{it.id==movement} ?: catalog.firstOrNull()
    var lines by remember { mutableStateOf(listOf<ChatLine>()) }
    var working by remember { mutableStateOf<Job?>(null) }
    var notice by remember { mutableStateOf("") }
    var settings by remember { mutableStateOf(false) }
    var choosing by remember { mutableStateOf(false) }
    var preview by remember { mutableStateOf<ChatSend?>(null) }
    var includePlan by remember { mutableStateOf(false) }
    val focus=LocalFocusManager.current
    val scope=rememberCoroutineScope()
    val scroll=rememberScrollState()
    val guide=config.mode==ChatMode.GUIDE
    val today=plan.mapNotNull { m->catalog.find { it.id==m.id }?.let { e->
        e.name+" "+m.sets+" 组 × "+m.reps+if(m.id=="plank")" 秒" else " 次"
    } }.joinToString("、")
    fun clear() { lines=emptyList();notice="";includePlan=false }
    fun stop() {
        working?.cancel()
        working=null
        if(lines.lastOrNull()?.role=="user") {
            if(input.isEmpty()) input=lines.last().text
            lines=lines.dropLast(1)
        }
    }
    fun ask(q:String,messages:List<ChatLine>,client:CoachEndpoint?,notes:TechniqueNotes?) {
        lines=lines+ChatLine("user",q)
        input=""
        val job=scope.launch(start=CoroutineStart.LAZY) {
            try {
                val answer=withTimeout(90000) { if(client!=null)client.answer(messages) else CoachModel.local(messages) }
                ensureActive()
                lines=lines+(notes?.answer(answer,q) ?: ChatLine("assistant",answer.replace("**","")))
            } catch(e:Exception) {
                if(!isActive)return@launch
                lines=lines.dropLast(1)
                if(input.isEmpty()) input=q
                notice=(e as? ChatError)?.reason ?: if(client==null)"设备模型未能作答，请检查可用状态或缩短问题。" else "连接失败，请检查模型地址、网络和证书。"
            } finally {
                if(isActive)working=null
            }
        }
        working=job
        job.start()
    }
    fun submit(raw:String) {
        val q=raw.trim()
        if(working!=null || q.isEmpty()) return
        focus.clearFocus()
        notice=""
        input=q
        if(listOf("疼","痛","麻木","受伤","眩晕","晕厥","胸闷","损伤").any{it in q}) {
            lines=lines+listOf(ChatLine("user",q,"本地安全提示"),ChatLine("assistant","请先暂停训练。仅凭文字无法判断原因，请向合适的专业人员寻求评估。","本地安全提示"))
            input=""
            return
        }
        val explicit=catalog.filter{q.contains(it.name)}.maxByOrNull{it.name.length}
        val move=explicit ?: current ?: return
        movement=move.id
        if(guide) {
            val answer=when {
                "错" in q || "注意" in q -> move.name+"\n"+move.mistake
                "步骤" in q || "怎么做" in q -> move.name+"\n"+move.steps.mapIndexed{i,s->(i+1).toString()+". "+s}.joinToString("\n")
                explicit!=null || "发力" in q || "要点" in q -> listOf(move.name+" · "+move.muscle,move.cue,"常见错误",move.mistake).joinToString("\n")
                else -> "资料模式只查阅发力、步骤和常见错误。其他训练问题请先在右上角设置大模型。"
            }
            lines=lines+listOf(ChatLine("user",q),ChatLine("assistant",answer))
            input=""
            return
        }
        val reference=explicit?.let{"提及动作 "+it.name+"（"+it.muscle+"）"}.orEmpty()
        val notes=if(TechniqueNotes.applies(q))TechniqueNotes(move.name+"（"+move.muscle+"）",listOf(move.cue)+move.steps+move.mistake) else null
        val messages=notes?.request(q)?:CoachModel.messages(q,reference,if(includePlan && today.isNotEmpty())"今日计划 "+today else "",lines.filter{it.label!="本地安全提示"})
        if(config.mode==ChatMode.CUSTOM) {
            try { preview=ChatSend(CoachEndpoint(config.address,config.model,config.token),q,messages,notes) }
            catch(e:ChatError){notice=e.reason}
        } else ask(q,messages,null,notes)
    }
    if(settings) {
        ChatSetup(config,{settings=false}) { revised ->
            if(config.mode!=revised.mode || config.address!=revised.address || config.model!=revised.model) clear()
            config=revised
            prefs.edit().putString("url",revised.address).putString("name",revised.model).apply()
            settings=false
        }
        return
    }
    if(choosing) {
        var query by remember { mutableStateOf("") }
        BackHandler { choosing=false }
        Column(Modifier.fillMaxSize()) {
            PageHeader("选择动作",{choosing=false})
            OutlinedTextField(query,{query=it},label={ Text("动作、肌肉或器械") },singleLine=true,
                modifier=Modifier.fillMaxWidth().padding(horizontal=18.dp))
            LazyColumn(Modifier.weight(1f),contentPadding=PaddingValues(18.dp)) {
                items(catalog.filter{(it.name+it.region+it.muscle+it.equipment).contains(query.trim(),true)},key={it.id}) { e->
                    ArrowRow(e.name,e.muscle,e.region) { movement=e.id;choosing=false }
                }
            }
        }
        return
    }
    preview?.let { send->
        BackHandler {preview=null}
        Column(Modifier.fillMaxSize()) {
            PageHeader("确认发送内容",{ preview=null })
            Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(18.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
                Text(send.client.uri.toString(),fontWeight=FontWeight.Bold,color=Ink)
                Caption("模型 "+send.client.model+"。仅在确认后向此地址发送下列文字，请核对个人信息。")
                send.messages.forEach { line->
                    CoachCard {
                        Caption(when(line.role) { "system"->"教练指令";"user"->"提问与附带资料";else->"上文回答" },color=Ember)
                        Text(line.text,fontSize=15.sp,lineHeight=23.sp,color=Ink)
                    }
                }
            }
            CoachButton("确认发送",Modifier.fillMaxWidth().padding(16.dp)){preview=null;ask(send.question,send.messages,send.client,send.notes)}
        }
        return
    }
    LaunchedEffect(lines.size,notice) { if(lines.isNotEmpty() || notice.isNotEmpty()) { delay(100);scroll.animateScrollTo(scroll.maxValue) } }
    Column(Modifier.fillMaxSize().imePadding()) {
        PageHeader("问私教",back) { LinkText("设置 ▾"){if(working==null)settings=true} }
        Column(Modifier.weight(1f).verticalScroll(scroll).padding(horizontal=18.dp,vertical=8.dp),
            verticalArrangement=Arrangement.spacedBy(12.dp)) {
            TinyTag(config.mode.label)
            if(current!=null) {
                CoachCard {
                    Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(12.dp)) {
                        ExercisePreview(current,bodyModel,58.dp)
                        Column(Modifier.weight(1f)) {
                            Text(current.name,color=Ink,fontWeight=FontWeight.Bold,fontSize=17.sp)
                            Caption(current.muscle)
                        }
                        if(catalog.size>1) LinkText("换动作") { if(working==null)choosing=true }
                    }
                }
            }
            if(lines.isEmpty()) {
                Text(if(guide)"从动作要点开始" else "今天想练好什么？",fontSize=21.sp,fontWeight=FontWeight.Bold,color=Ink)
                Caption(if(guide)"当前查阅本地动作库原文。可使用设备模型或连接你自己的模型服务进行对话。"
                    else "动作技术问题由模型从动作资料中挑选原文。训练安排可以附上今日动作和组次。不会自动发送健康数据、笔记或视频。")
                if(guide) LinkText("设置大模型"){settings=true}
                if(current!=null) for(q in listOf(current.name+"怎么找到发力感？",current.name+"最容易犯什么错误？",current.name+"的动作步骤是什么？")) {
                    Row(Modifier.fillMaxWidth().clip(Shape16).background(Soft).clickable{submit(q)}.padding(14.dp),verticalAlignment=Alignment.CenterVertically) {
                        Text(q,Modifier.weight(1f),color=Ink,fontWeight=FontWeight.Medium)
                        LineIcon(Symbol.External,Ember,18.dp)
                    }
                }
            } else {
                if(working==null) LinkText("清空对话",color=Muted){clear()}
                for(line in lines) {
                    val user=line.role=="user"
                    Column(Modifier.fillMaxWidth(),horizontalAlignment=if(user)Alignment.End else Alignment.Start) {
                        if(!user) Caption(line.label ?: if(guide)"本地动作资料" else "模型回答 · 请核对",Modifier.padding(bottom=6.dp))
                        Text(line.text,Modifier.clip(Shape16).background(if(user)Night else Soft).padding(14.dp),
                            color=if(user)Color.White else Ink,lineHeight=24.sp)
                    }
                }
            }
            if(notice.isNotBlank())Caption(notice,color=Ember)
            if(working!=null)Caption("正在生成回答…",color=Ember)
        }
        HorizontalDivider(color=DividerColor)
        Column(Modifier.padding(horizontal=16.dp,vertical=10.dp),verticalArrangement=Arrangement.spacedBy(7.dp)) {
            if(today.isNotEmpty() && !guide) {
                Row(verticalAlignment=Alignment.CenterVertically) {
                    Checkbox(includePlan,{includePlan=it})
                    Caption(if(includePlan)today else "附上今日动作和组次")
                }
            }
            Row(verticalAlignment=Alignment.CenterVertically,horizontalArrangement=Arrangement.spacedBy(10.dp)) {
                OutlinedTextField(input,{input=it.take(800)},Modifier.weight(1f),maxLines=4,shape=Shape16,
                    placeholder={ Text(if(guide)"动作、发力或步骤" else "输入训练问题") })
                CoachButton(if(working!=null)"停止" else "发送",Modifier.width(74.dp),enabled=working!=null || input.isNotBlank()) {
                    if(working!=null) stop() else submit(input)
                }
            }
            Caption(if(guide)"动作资料检索 · 不调用大模型" else "离开后清除对话 · 仅供训练参考，不做诊断")
        }
    }
}

@Composable
private fun ChatSetup(current:ChatPreferences,cancel:()->Unit,save:(ChatPreferences)->Unit) {
    BackHandler(onBack=cancel)
    var mode by remember { mutableStateOf(current.mode) }
    var url by remember { mutableStateOf(current.address) }
    var model by remember { mutableStateOf(current.model) }
    var key by remember { mutableStateOf(current.token) }
    var checking by remember { mutableStateOf(false) }
    var status by remember { mutableStateOf<Int?>(null) }
    var problem by remember { mutableStateOf("") }
    val scope=rememberCoroutineScope()
    fun check(request:Boolean) {
        if(checking)return
        checking=true
        problem=""
        scope.launch {
            try { status=CoachModel.status(request) }
            catch(e:CancellationException) { throw e }
            catch(e:Exception) {
                status=FeatureStatus.UNAVAILABLE
                problem=(e as? ChatError)?.reason ?: "无法连接系统模型，可检查设备支持和 AICore 状态。"
            } finally { checking=false }
        }
    }
    LaunchedEffect(mode) { if(mode==ChatMode.DEVICE)check(false) }
    val issue=when(mode) {
        ChatMode.GUIDE -> null
        ChatMode.CUSTOM -> try { CoachEndpoint(url,model,key); null } catch(e:ChatError) { e.reason }
        ChatMode.DEVICE -> when {
            checking -> "正在检查或下载模型…"
            problem.isNotEmpty() -> problem
            status==FeatureStatus.AVAILABLE -> null
            status==FeatureStatus.DOWNLOADABLE -> "这台设备可以下载 Gemini Nano。"
            status==FeatureStatus.DOWNLOADING -> "系统模型正在下载，请稍后刷新。"
            else -> "当前设备或系统服务不支持 Gemini Nano。"
        }
    }
    Column(Modifier.fillMaxSize().imePadding()) {
        PageHeader("私教设置",cancel)
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(horizontal=18.dp),verticalArrangement=Arrangement.spacedBy(12.dp)) {
            SectionTitle("回答方式")
            Choices(ChatMode.entries.map{it.label},listOf(mode.label)) { choice -> mode=ChatMode.entries.first{it.label==choice} }
            when(mode) {
                ChatMode.GUIDE -> Caption("从内置动作库查找发力、步骤和常见错误，离线可用。")
                ChatMode.DEVICE -> {
                    CoachCard {
                        Text("Gemini Nano",fontWeight=FontWeight.Bold,color=Ink)
                        Caption("通过 Android AICore 在设备上生成回答。可用性由设备、系统模型和地区决定。")
                        if(issue==null) Caption("设备模型已就绪",color=Leaf)
                        if(checking) LinearProgressIndicator(Modifier.fillMaxWidth())
                        else if(status==FeatureStatus.DOWNLOADABLE) LinkText("下载系统模型（建议使用 Wi-Fi）"){check(true)}
                        else LinkText("重新检查"){check(false)}
                    }
                }
                ChatMode.CUSTOM -> {
                    OutlinedTextField(url,{url=it.trim();key=""},Modifier.fillMaxWidth(),
                        label={Text("完整 Chat Completions 地址")},keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Uri),singleLine=true)
                    OutlinedTextField(model,{model=it},Modifier.fillMaxWidth(),label={Text("模型名称")},singleLine=true)
                    OutlinedTextField(key,{key=it},Modifier.fillMaxWidth(),label={Text("访问令牌（如需要）")},
                        singleLine=true,visualTransformation=PasswordVisualTransformation(),keyboardOptions=KeyboardOptions(keyboardType=KeyboardType.Password))
                    LinkText("使用本机测试地址") {
                        url="http://127.0.0.1:18089/v1/chat/completions";model="muscle-coach";key=""
                    }
                    Caption("请填写可信的 HTTPS 服务或本机回环地址。模型名与地址只保存在本机，令牌仅本次对话有效。外部服务可能保留确认发送的文字。")
                }
            }
            if(issue!=null)Caption(issue,color=Ember)
        }
        CoachButton("使用",Modifier.fillMaxWidth().padding(16.dp),enabled=issue==null) {
            if(mode==ChatMode.CUSTOM) save(ChatPreferences(mode,url,model,key))
            else save(ChatPreferences(mode,current.address,current.model))
        }
    }
}

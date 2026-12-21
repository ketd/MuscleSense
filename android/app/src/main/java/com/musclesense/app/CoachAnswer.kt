package com.musclesense.app

import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.common.DownloadStatus
import com.google.mlkit.genai.prompt.Generation
import kotlinx.coroutines.*
import org.json.JSONArray
import org.json.JSONObject
import java.net.URI
import java.net.HttpURLConnection

internal data class ChatLine(val role:String, val text:String, val label:String?=null)
internal class ChatError(val reason:String):Exception(reason)

internal class CoachEndpoint(address:String,modelName:String,secret:String) {
    val uri:URI = runCatching { URI(address.trim()) }.getOrElse { throw ChatError("请填写完整的 Chat Completions 地址。") }
    val model = modelName.trim()
    private val key = secret.trim()

    init {
        val host=uri.host?.lowercase().orEmpty()
        val local = host in setOf("127.0.0.1","localhost")
        if(host.isBlank() || uri.userInfo!=null || uri.query!=null || uri.fragment!=null ||
            '%' in uri.toString() || '@' in uri.toString() || uri.path.isNullOrBlank() ||
            uri.port != -1 && uri.port !in 1..65535 ||
            !(uri.scheme=="https" || uri.scheme=="http" && local))
            throw ChatError("请填写完整 HTTPS 接口地址，不含凭据或查询参数。仅本机回环地址允许 HTTP。")
        if(model.isBlank() || model.length>150) throw ChatError("请填写模型名称。")
        if(key.length>4096 || key.any { it.code !in 33..126 }) throw ChatError("请检查访问令牌格式。")
        if(key.isNotEmpty() && uri.scheme!="https") throw ChatError("只允许通过 HTTPS 发送令牌。")
    }

    suspend fun answer(lines:List<ChatLine>):String = withContext(Dispatchers.IO) {
        val http=uri.toURL().openConnection() as HttpURLConnection
        try {
            http.connectTimeout=12000
            http.readTimeout=60000
            http.instanceFollowRedirects=false
            http.useCaches=false
            http.requestMethod="POST"
            http.doOutput=true
            http.setRequestProperty("Content-Type","application/json; charset=UTF-8")
            if(key.isNotEmpty()) http.setRequestProperty("Authorization","Bearer "+key)
            val messages=JSONArray()
            for (message in lines) messages.put(JSONObject().put("role",message.role).put("content",message.text))
            val body=JSONObject().put("messages",messages).put("model",model)
                .put("max_tokens",512).put("temperature",if(lines.firstOrNull()?.text==TechniqueNotes.instruction)0.0 else 0.25).put("stream",false).toString().toByteArray()
            http.setFixedLengthStreamingMode(body.size)
            ensureActive()
            http.outputStream.use { it.write(body) }
            val code=http.responseCode
            if(code !in 200..299) throw ChatError(when(code) {
                401,403 -> "服务拒绝访问，请检查模型权限或令牌。"
                429 -> "请求太多，请稍后重试。"
                in 300..399 -> "接口返回重定向，已停止。请填写最终地址。"
                else -> "模型服务异常（HTTP "+code+"）。请确认地址和模型名称。"
            })
            val bytes = java.io.ByteArrayOutputStream()
            http.inputStream.use { input ->
                val buffer=ByteArray(4096)
                while(true) {
                    ensureActive()
                    val n=input.read(buffer)
                    if(n<0) break
                    if(bytes.size()+n>512*1024) throw ChatError("回答过长，请缩短问题后重试。")
                    bytes.write(buffer,0,n)
                }
            }
            val content=runCatching {
                JSONObject(bytes.toString("UTF-8")).getJSONArray("choices").getJSONObject(0)
                    .getJSONObject("message").get("content") as String
            }.getOrElse { throw ChatError("无法读取回答，请核对 Chat Completions 接口。") }
            CoachModel.checked(content)
        } finally { http.disconnect() }
    }
}

internal object CoachModel {
    const val instruction="你是肌感的中文力量训练教练。只回答健身问题，肌感中的分化指把一轮训练分配给不同的训练日（如三分化推、拉、腿），频率是每周实际训练天数。两者独立配置，A/B 在练完整轮后切换。只讲训练安排与一般知识，不自行提供具体姿势口令，动作技术请用户打开动作资料核对。用简体中文纯文本，最多三条简短提示，不使用 Markdown。区分已知信息和建议。不编造成绩、测量结果或来源，不声称看到了用户、摄像头或健康数据。不诊断、不解读检验结果、不推荐极限重量、药物或带痛训练。提到疼痛时优先提示暂停并寻求专业评估。你不能操作设备或更改计划。"
    fun messages(question:String,reference:String,plan:String,history:List<ChatLine>):List<ChatLine> {
        val context=listOf(reference,plan).filter{it.isNotBlank()}.joinToString("\n")
        return listOf(ChatLine("system",instruction))+history.takeLast(4).map { it.copy(text=it.text.take(600)) }+
            ChatLine("user",if(context.isEmpty()) question else context+"\n问题\n"+question)
    }

    fun checked(value:String?):String = value?.trim()?.take(6000)?.takeIf { it.isNotEmpty() }
        ?: throw ChatError("模型未返回可显示的文字，请换个问法。")

    suspend fun status(download:Boolean=false):Int = withContext(Dispatchers.IO) {
        val client=Generation.getClient()
        try {
            val before=client.checkStatus()
            if(download && before==FeatureStatus.DOWNLOADABLE) {
                client.download().collect { if(it is DownloadStatus.DownloadFailed) throw ChatError("下载未完成，请检查设备支持、存储空间和网络。") }
                client.checkStatus()
            } else before
        } finally { client.close() }
    }

    suspend fun local(lines:List<ChatLine>):String = withContext(Dispatchers.IO) {
        val client=Generation.getClient()
        try {
            if(client.checkStatus()!=FeatureStatus.AVAILABLE) throw ChatError("设备模型暂时不可用，请在私教设置中检查。")
            val prompt=lines.joinToString("\n") { line->
                when(line.role) { "system"->"要求\n"; "assistant"->"教练\n"; else->"用户\n" }+line.text
            }
            val reply = client.generateContent(prompt)
            checked(reply.candidates.firstOrNull()?.text)
        } finally { client.close() }
    }
}


/** For technique prompts the model is a selector, never the author of lifting instructions. */
internal class TechniqueNotes(val title:String,val lines:List<String>) {
    companion object {
        const val instruction="你是力量训练资料检索员。根据最后的问题，在给定的动作资料中选择最有帮助的原文条目。只输出1至3个相关条目的编号，用英文逗号分隔。不要改写原文，不要解释。如果资料不能回答就输出0。"
        private val topics=listOf("发力","怎么做","怎么练","动作","姿势","姿态","步骤","错误","口令","纠正","注意","脚","蹲","挺","手腕","膝","肘","肩","背部","腰","颈","髋","胸","支撑","弯举","呼吸","角度","下放","蹬","卧推","划船","硬拉","抬","推起","下沉","握","form","technique")
        fun applies(question:String):Boolean {
            val schedule=listOf("分化","安排","训练计划","排期","先练","每周","休息日","顺序","训练周期","组间休息","几天","一周")
            val form=listOf("发力","姿势","错误","纠正","步骤","怎么做","怎么练","下放","角度")
            if(schedule.any{it in question} && form.none{it in question})return false
            return topics.any{ question.contains(it,true) }
        }
    }

    fun request(question:String):List<ChatLine> {
        val excerpt=lines.mapIndexed{i,s->(i+1).toString()+". "+s}.joinToString("\n")
        return listOf(ChatLine("system",instruction),ChatLine("user","动作："+title+"\n"+excerpt+"\n问题："+question+"\n只输出编号。"))
    }

    fun answer(raw:String,question:String):ChatLine {
        val parts=raw.trim().replace('，',',').split(',')
        val ids=parts.mapNotNull { it.trim().toIntOrNull() }
        if(parts.size !in 1..3 || ids.size!=parts.size || ids.any {it !in 1..lines.size}) {
            return ChatLine("assistant","未能从现有资料中核对回答。可以换一个问法或查看所选动作的 3D 示范。","未找到可引用的要点")
        }
        val selected=ids.toMutableSet()
        if("发力" in question)selected.add(1)
        if("错误" in question)selected.add(lines.size)
        val result=selected.sorted().joinToString("\n\n") { "• "+lines[it-1] }
        return ChatLine("assistant",title+"\n\n"+result,"模型选取 · 动作库原文")
    }
}

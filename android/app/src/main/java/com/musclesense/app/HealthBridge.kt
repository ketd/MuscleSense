package com.musclesense.app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.BodyFatRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeightRecord
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.lifecycle.compose.LifecycleResumeEffect
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import kotlin.reflect.KClass

private val healthRead = linkedMapOf(
    "体重" to HealthPermission.getReadPermission(WeightRecord::class),
    "身高" to HealthPermission.getReadPermission(HeightRecord::class),
    "体脂率" to HealthPermission.getReadPermission(BodyFatRecord::class)
)
private val healthWrite = HealthPermission.getWritePermission(ExerciseSessionRecord::class)
private const val policy = "肌感仅在你主动选择时读取身高、体重和体脂率，展示来源并在确认后存入本机身体数据。只会将你选中的力量训练时段和有效时长写入 Health Connect。不会传送个人笔记、化验报告和摄像头画面。"
private const val retention = "可随时在 Health Connect 管理授权。撤销权限不会删除已有副本。请分别在肌感的身体数据和系统健康记录中删除不再需要的内容。肌感不会把健康同步记录自动发送给在线私教。"

/** Opened from the Health Connect permission dialog on Android 9–13 and Android 14+. */
class HealthPrivacyActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme(colorScheme=lightColorScheme(primary=Accent,surface=Color.White,onSurface=Ink)) {
                Surface(Modifier.fillMaxSize()) {
                    LazyColumn(Modifier.safeDrawingPadding().padding(horizontal=20.dp),
                        verticalArrangement=Arrangement.spacedBy(16.dp)) {
                        item { PageHeader("健康数据使用说明", { finish() }) }
                        item { Text("肌感与 Health Connect",fontSize=20.sp,fontWeight=FontWeight.Bold) }
                        item { Text(policy) }
                        item { Text(retention) }
                        item { Text("拒绝授权后仍可手动记录测量和训练。导出的 CSV 含健康信息，请妥善保管。") }
                    }
                }
            }
        }
    }
}

private suspend fun HealthConnectClient.previewReadings(
    c: CoachContext, permissions: Set<String>, days: Int
): BodyPreview {
    val from = c.today.minusDays(days-1L).atStartOfDay(ZoneId.systemDefault()).toInstant()
    val filter = TimeRangeFilter.between(from, Instant.now())
    val rows = mutableListOf<HealthPoint>()
    var limited = false
    suspend fun <T:androidx.health.connect.client.records.Record> load(
        type: KClass<T>, transform:(T)->HealthPoint
    ) {
        if (HealthPermission.getReadPermission(type) !in permissions) return
        var token: String? = null
        var remaining = 2000
        do {
            val page = readRecords(ReadRecordsRequest(recordType=type,timeRangeFilter=filter,
                ascendingOrder=false,pageSize=minOf(500,remaining),pageToken=token))
            rows.addAll(page.records.map(transform))
            remaining -= page.records.size
            token = page.pageToken
        } while (token!=null && remaining>0 && page.records.isNotEmpty())
        if (token!=null) limited=true
    }
    load(HeightRecord::class) { HealthPoint(it.time,it.zoneOffset,it.metadata.dataOrigin.packageName,
        "height",it.height.inMeters*100.0) }
    load(WeightRecord::class) { HealthPoint(it.time,it.zoneOffset,it.metadata.dataOrigin.packageName,
        "weight",it.weight.inKilograms) }
    // Health Connect Percentage.value is already 0...100.
    load(BodyFatRecord::class) { HealthPoint(it.time,it.zoneOffset,it.metadata.dataOrigin.packageName,
        "fatPct",it.percentage.value) }
    val preview = healthPreview(rows,c.bodyStore.records,c.bodyStore.metrics,c.today)
    return if (limited) preview.copy(issues=preview.issues+"单项最多读取最近 2000 条") else preview
}

private suspend fun HealthConnectClient.shareSessions(rows:List<HealthWorkout>) {
    val zone = ZoneId.systemDefault()
    insertRecords(rows.map { workout ->
        ExerciseSessionRecord(
            startTime=workout.start,startZoneOffset=zone.rules.getOffset(workout.start),
            endTime=workout.end,endZoneOffset=zone.rules.getOffset(workout.end),
            metadata=Metadata.manualEntry(clientRecordId=workout.key,clientRecordVersion=1L),
            exerciseType=ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
            title="肌感 · 力量训练",notes="有效时长 "+healthDuration(workout.activeSeconds)
        )
    })
}

private fun statusOf(context:Context) = runCatching {
    HealthConnectClient.getSdkStatus(context)
}.getOrDefault(HealthConnectClient.SDK_UNAVAILABLE)

@Composable
internal fun HealthBridge(c:CoachContext, back:()->Unit) {
    val context = LocalContext.current
    var status by remember { mutableIntStateOf(statusOf(context)) }
    var message by remember { mutableStateOf("") }
    LifecycleResumeEffect(Unit) {
        status=statusOf(context)
        onPauseOrDispose {}
    }
    BackHandler(onBack=back)
    Column(Modifier.fillMaxSize().padding(horizontal=20.dp)) {
        PageHeader("健康同步",back)
        if (status==HealthConnectClient.SDK_AVAILABLE) {
            ConnectedHealth(c)
        } else {
            LazyColumn(verticalArrangement=Arrangement.spacedBy(12.dp)) {
                item {
                    CoachCard {
                        Text("Health Connect",fontSize=20.sp,fontWeight=FontWeight.Bold)
                        Caption(when {
                            Build.VERSION.SDK_INT<28 -> "此功能需要 Android 9 或以上系统。"
                            Build.VERSION.SDK_INT>=34 -> "此设备未提供可用的健康数据服务，请检查系统版本和系统更新。"
                            else -> "请检查是否已安装并更新 Health Connect。"
                        })
                        if (Build.VERSION.SDK_INT in 28..33) {
                            CoachButton("查看 Health Connect") {
                                runCatching { context.startActivity(Intent(Intent.ACTION_VIEW,
                                    Uri.parse("https://play.google.com/store/apps/details?id=com.google.android.apps.healthdata"))) }
                                    .onFailure { message="请在应用商店中查找 Health Connect。" }
                            }
                        }
                        CoachButton("重新检查",bg=Night) { status=statusOf(context) }
                        if (message.isNotEmpty()) Caption(message)
                    }
                }
                item { Caption(policy) }
                item { Caption(retention) }
            }
        }
    }
}

@Composable
private fun ConnectedHealth(c:CoachContext) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var sharing by remember { mutableStateOf(false) }
    var days by remember { mutableIntStateOf(30) }
    var busy by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf("") }
    var pending by remember { mutableStateOf<List<BodyRecord>>(emptyList()) }
    var selected by remember { mutableStateOf(emptySet<String>()) }
    var confirmed by remember { mutableStateOf(false) }
    var readings by remember { mutableStateOf(healthRead.keys.toSet()) }
    val completed = remember(c.log.history) {
        val now = System.currentTimeMillis()
        c.log.history.mapNotNull { session -> session.healthWorkout(now)?.let { session to it } }
    }
    // Ask only for the selected operation. A permission result never writes without the preceding confirmation.
    suspend fun synchronize(write:Boolean, requested:Set<String>, exports:List<HealthWorkout>) {
        busy=true
        try {
            val client = HealthConnectClient.getOrCreate(context)
            val allowed = requested.intersect(client.permissionController.getGrantedPermissions())
            if (allowed.isEmpty()) {
                message="未获授权。可在 Health Connect 管理肌感的权限。"
            } else if (write) {
                if (healthWrite in allowed && exports.isNotEmpty()) {
                    client.shareSessions(exports)
                    message="已向系统提交 "+exports.size+" 条力量训练。同一训练只保留一份。"
                    selected=emptySet()
                } else { message="请重新选择要写入的训练。" }
            } else {
                val response = client.previewReadings(c,allowed,days)
                pending=response.records.map { it.snap(c.planner.profile,c.today) }
                selected=pending.mapTo(mutableSetOf()){it.id}
                message=buildList {
                    if (allowed.size<requested.size) add("仅读取获授权的项目")
                    if (pending.isEmpty()) add("期间没有可导入的新记录")
                    else add("核对后保存到本机，可取消勾选")
                    addAll(response.issues)
                }.joinToString("。")
            }
        } catch (e: CancellationException) { throw e }
        catch (_: SecurityException) { message="健康权限已变更，请在系统中核对后重试。" }
        catch (_: Exception) { message="无法完成同步，请检查系统健康服务、设备解锁状态及权限后重试。" }
        finally { busy=false }
    }
    var awaiting by remember { mutableStateOf<Set<String>>(emptySet()) }
    var outgoing by remember { mutableStateOf<List<HealthWorkout>>(emptyList()) }
    val launcher = rememberLauncherForActivityResult(
        PermissionController.createRequestPermissionResultContract()
    ) {
        val requested=awaiting
        val exports=outgoing
        awaiting=emptySet();outgoing=emptyList()
        if (requested.isNotEmpty()) scope.launch { synchronize(healthWrite in requested,requested,exports) }
        else { busy=false;message="授权流程已结束，请重新选择要同步的数据。" }
    }
    fun begin(requested:Set<String>,exports:List<HealthWorkout> = emptyList()) {
        if (busy || requested.isEmpty()) return
        busy=true
        message=""
        scope.launch {
            try {
                val client=HealthConnectClient.getOrCreate(context)
                val missing=requested-client.permissionController.getGrantedPermissions()
                if (missing.isEmpty()) synchronize(healthWrite in requested,requested,exports)
                else {
                    awaiting=requested;outgoing=exports
                    launcher.launch(missing)
                }
            } catch (e: CancellationException) { throw e }
            catch (_:Exception) {
                awaiting=emptySet();outgoing=emptyList()
                busy=false;message="健康授权服务暂不可用，请检查系统更新或稍后重试。"
            }
        }
    }

    val exports = if (sharing) completed.filter { it.first.id in selected }.map { it.second } else emptyList()
    if (confirmed) ConfirmPrompt("写入 "+exports.size+" 条力量训练？",
        "仅向 Health Connect 写入力量训练起止时间和有效时长。系统统计时段可能包含暂停时间。若手表也在记录，请避免重复。","确认写入",
        {confirmed=false}) {
        confirmed=false
        begin(setOf(healthWrite),exports)
    }

    LazyColumn(Modifier.fillMaxSize(),contentPadding=PaddingValues(bottom=20.dp),
        verticalArrangement=Arrangement.spacedBy(12.dp)) {
        item {
            CoachCard(color=Night) {
                Text("Health Connect",fontSize=21.sp,fontWeight=FontWeight.Bold,color=Color.White)
                Caption("由你选择，确认后同步。无需开启后台读取。",color=Color.LightGray)
            }
        }
        item {
            Choices(listOf("读取体测","写入训练"),listOf(if(sharing)"写入训练" else "读取体测")) { label ->
                if (!busy && (label=="写入训练")!=sharing) {
                    sharing=!sharing;pending=emptyList();selected=emptySet();message=""
                }
            }
        }
        if (!sharing) item {
            CoachCard {
                Text("选择读取项目",fontWeight=FontWeight.SemiBold,color=Ink)
                Choices(healthRead.keys.toList(),readings) {
                    if (!busy) {
                        readings=readings.toggle(it); pending=emptyList();selected=emptySet();message=""
                    }
                }
                Choices(listOf("近 7 天","近 30 天"),listOf("近 $days 天")) {
                    if (!busy) {
                        days=if(it=="近 7 天")7 else 30
                        pending=emptyList();selected=emptySet();message=""
                    }
                }
                CoachButton("授权并预览",enabled=readings.isNotEmpty()&&!busy&&c.bodyStore.error==null) {
                    pending=emptyList();selected=emptySet()
                    begin(readings.mapNotNull{ healthRead[it] }.toSet())
                }
                c.bodyStore.error?.let { Caption(it,color=Ember) }
            }
        }
        if (sharing) item {
            Caption("仅列出至少完成一组、有效时长满一秒的已结束训练。每次最多写入 50 条，可安全重试同一条。")
            if (completed.isEmpty()) Caption("完成训练并保存后，可以在这里选择要写入的记录。")
        }
        if (busy) item { LinearProgressIndicator(Modifier.fillMaxWidth()) }
        if (message.isNotBlank()) item { Caption(message,color=Ember) }
        if (sharing && completed.isNotEmpty()) {
            item { CoachButton("写入选中训练（"+exports.size+"）",enabled=!busy&&exports.size in 1..50){ confirmed=true } }
            items(completed,key={it.first.id}) { (session,row) ->
                val time=row.start.atZone(ZoneId.systemDefault()).format(DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm"))
                HealthChoice(session.title,time+"  ·  "+healthDuration(row.activeSeconds),
                    session.id in selected,!busy) {
                    if (session.id in selected || selected.size<50) selected=selected.toggle(session.id)
                    else message="每次最多选择 50 条"
                }
            }
        } else if (!sharing && pending.isNotEmpty()) {
            item {
                SectionTitle("待导入 "+pending.size+" 条", if(selected.size==pending.size)"取消全选" else "全选") {
                    selected=if(selected.size==pending.size)emptySet() else pending.mapTo(hashSetOf()){it.id}
                }
                CoachButton("确认导入（"+selected.size+"）",enabled=!busy&&selected.isNotEmpty()) {
                    val result=c.bodyStore.addAll(pending.filter { it.id in selected })
                    message=result ?: "已导入 "+selected.size+" 条，可在身体数据查看。"
                    if(result==null) { pending=emptyList();selected=emptySet() }
                }
            }
            items(pending,key={it.id}) { row ->
                val details = c.bodyStore.metrics.filter { it.id in row.values }.joinToString("  ") {
                    it.name+" "+bodyNumber(row.values.getValue(it.id))+" "+it.unit
                }
                HealthChoice(row.date.toString()+"  "+row.note,details+"\n"+row.source,row.id in selected,!busy) {
                    selected=selected.toggle(row.id)
                }
            }
        }
        item {
            HorizontalDivider(color=DividerColor)
            Caption(policy,Modifier.padding(top=14.dp))
            Caption(retention,Modifier.padding(top=8.dp))
            LinkText("管理系统授权") {
                runCatching { context.startActivity(Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)) }
                    .onFailure { message="请在系统设置中打开 Health Connect。" }
            }
        }
    }
}

@Composable
private fun HealthChoice(title:String,subtitle:String,checked:Boolean,enabled:Boolean,toggle:()->Unit) {
    Row(Modifier.fillMaxWidth().clickable(enabled=enabled,onClick=toggle),verticalAlignment=Alignment.CenterVertically) {
        Checkbox(checked,onCheckedChange=null,enabled=enabled)
        Column(Modifier.padding(start=12.dp).weight(1f)) {
            Text(title,fontWeight=FontWeight.SemiBold,fontSize=16.sp,color=Ink)
            Caption(subtitle)
        }
    }
}

private fun Set<String>.toggle(value: String) = if (value in this) this-value else this+value

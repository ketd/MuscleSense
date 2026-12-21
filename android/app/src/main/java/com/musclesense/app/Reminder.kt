package com.musclesense.app

import android.Manifest
import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.text.format.DateFormat
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import java.time.LocalDate
import java.time.ZonedDateTime
import java.util.Locale

private const val ENABLED = "reminder.enabled"
private const val CLOCK_MINUTE = "reminder.minute"
private const val LAST_DAY = "reminder.sent"
private const val DAILY = "training_days"
private const val REST = "rest_watch"
private const val NOTICE_ID = 7301
private const val REST_ID = 7302
private const val ALARM = "com.musclesense.app.TRAINING_DAY"

private fun Context.allowed(): Boolean =
    (Build.VERSION.SDK_INT < 33 || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
        getSystemService(NotificationManager::class.java).areNotificationsEnabled()

private fun Context.canRemind(): Boolean = allowed() &&
    getSystemService(NotificationManager::class.java).getNotificationChannel(DAILY)?.importance != NotificationManager.IMPORTANCE_NONE

internal fun nextReminder(now: ZonedDateTime, minute: Int): ZonedDateTime {
    val local = minute.coerceIn(0, 1439)
    val target = now.toLocalDate().atTime(local / 60, local % 60)
    val today = target.atZone(now.zone)
    return if (today.isAfter(now)) today else target.plusDays(1).atZone(now.zone)
}

internal fun refreshTrainingReminder(context: Context, preferences: SharedPreferences) {
    val intent = PendingIntent.getBroadcast(context, NOTICE_ID,
        Intent(context, TrainingAlarm::class.java).setAction(ALARM),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    val manager = context.getSystemService(AlarmManager::class.java)
    if (!preferences.getBoolean(ENABLED, false) || !context.canRemind()) {
        manager.cancel(intent)
        return
    }
    val next = nextReminder(ZonedDateTime.now(), preferences.getInt(CLOCK_MINUTE, 18 * 60))
    // No exact-alarm permission. Recompute the next local date across DST and time-zone changes.
    manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.toInstant().toEpochMilli(), intent)
}

private fun Context.channel(id: String, name: String, level: Int): Notification.Builder {
    getSystemService(NotificationManager::class.java).createNotificationChannel(NotificationChannel(id, name, level))
    val intent = PendingIntent.getActivity(this, 0,
        Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    return Notification.Builder(this, id)
        .setSmallIcon(R.drawable.ic_training).setColor(0xfff35425.toInt())
        .setContentIntent(intent).setAutoCancel(true)
}

class TrainingAlarm : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences("library", Context.MODE_PRIVATE)
        refreshTrainingReminder(context, prefs)
        if (intent.action != ALARM || !prefs.getBoolean(ENABLED, false) || !context.canRemind()) return
        val today = LocalDate.now()
        if (prefs.getString(LAST_DAY, null) == today.toString()) return
        val plan = Planner(prefs).active ?: return
        val routine = plan.entry(today)?.takeIf { it.train } ?: return
        val sessions = SessionStore(prefs)
        if (sessions.active != null || sessions.history.any { it.date == today && it.planId == plan.id }) return
        val notification = context.channel(DAILY, "训练日提醒", NotificationManager.IMPORTANCE_DEFAULT)
            .setContentTitle("今天的训练 · " + routine.name)
            .setContentText("${routine.moves.size} 个动作，${routine.totalSets} 组 · 点击查看计划")
            .setTimeoutAfter(4 * 60 * 60 * 1000L)
            .build()
        try {
            context.getSystemService(NotificationManager::class.java).notify(NOTICE_ID, notification)
            prefs.edit().putString(LAST_DAY, today.toString()).apply()
        } catch (_: SecurityException) {
            // Permission can be revoked between checking and posting.
        }
    }
}

internal fun Context.syncRestNotice(record: WorkoutRecord?) {
    val manager = getSystemService(NotificationManager::class.java)
    val now = System.currentTimeMillis()
    if (record == null || record.paused || record.restUntil <= now || !allowed()) {
        manager.cancel(REST_ID)
        return
    }
    val notice = channel(REST, "组间倒计时", NotificationManager.IMPORTANCE_LOW)
        .setContentTitle("组间休息").setContentText("轻点返回肌感")
        .setVisibility(Notification.VISIBILITY_PUBLIC)
        .setWhen(record.restUntil).setUsesChronometer(true).setChronometerCountDown(true)
        .setShowWhen(true).setOnlyAlertOnce(true).setTimeoutAfter(record.restUntil - now)
        .build()
    try {
        manager.notify(REST_ID, notice)
    } catch (_: SecurityException) {
        // The in-app timer remains available with notifications off.
    }
}

@Composable
internal fun ReminderSettings(preferences: SharedPreferences) {
    val context = LocalContext.current
    var enabled by remember { mutableStateOf(preferences.getBoolean(ENABLED, false)) }
    var minutes by remember { mutableIntStateOf(preferences.getInt(CLOCK_MINUTE, 18 * 60)) }
    var granted by remember { mutableStateOf(context.canRemind()) }
    var denied by remember { mutableStateOf(false) }
    val owner = LocalLifecycleOwner.current
    DisposableEffect(owner, context) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                granted = context.canRemind()
                refreshTrainingReminder(context, preferences)
            }
        }
        owner.lifecycle.addObserver(observer)
        onDispose { owner.lifecycle.removeObserver(observer) }
    }

    fun setEnabled(value: Boolean) {
        enabled = value
        preferences.edit().putBoolean(ENABLED, value).apply()
        refreshTrainingReminder(context, preferences)
    }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
        granted = context.canRemind()
        denied = !it || !granted
        setEnabled(it && granted)
    }
    Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("训练日提醒", fontWeight = FontWeight.SemiBold, color = Ink, fontSize = 17.sp)
                Text("仅在有计划且还未训练的当天通知", color = Muted, fontSize = 13.sp)
            }
            Switch(enabled && granted, onCheckedChange = {
                when {
                    !it || context.canRemind() -> setEnabled(it)
                    Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                        PackageManager.PERMISSION_GRANTED -> ask.launch(Manifest.permission.POST_NOTIFICATIONS)
                    else -> denied = true
                }
            })
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("提醒时间", color = Ink, modifier = Modifier.weight(1f))
            TextButton(onClick = {
                TimePickerDialog(context, { _, hour, minute ->
                    minutes = hour * 60 + minute
                    preferences.edit().putInt(CLOCK_MINUTE, minutes).apply()
                    refreshTrainingReminder(context, preferences)
                }, minutes / 60, minutes % 60, DateFormat.is24HourFormat(context)).show()
            }) { Text(String.format(Locale.ROOT, "%02d:%02d", minutes / 60, minutes % 60)) }
        }
        if (!granted && (enabled || denied || Build.VERSION.SDK_INT < 33)) {
            TextButton(onClick = {
                val settings = if (context.allowed()) {
                    Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_CHANNEL_ID, DAILY)
                } else Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                context.startActivity(settings.putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))
            }) { Text("去系统设置允许通知") }
        }
        Text("提醒按本地时间发送，省电模式下可能延后。允许通知后，组间倒计时也可在锁屏查看。", color = Muted, fontSize = 13.sp, lineHeight = 20.sp)
    }
}

package com.example.lae_reminder

import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.example.lae_reminder.utils.AlarmScheduler
import com.example.lae_reminder.utils.SurveyAlarmScheduler
import com.example.lae_reminder.services.ScreenMonitorService
import com.example.lae_reminder.services.SurveyForegroundService
import androidx.core.content.ContextCompat
import android.os.Bundle

class MainActivity : FlutterActivity() {
    private val CHANNEL = "lae_reminder/alarm"
    private val TAG = "MainActivity"

    private var methodChannel: MethodChannel? = null
    private var surveyChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        surveyChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lae_reminder/survey")
        
        surveyChannel?.setMethodCallHandler { call, result ->
            if (call.method == "refresh_notifications") {
                Log.i(TAG, "Flutter calls: refresh_notifications")
                SurveyAlarmScheduler.schedule(this)
                val serviceIntent = Intent(this, SurveyForegroundService::class.java)
                ContextCompat.startForegroundService(this, serviceIntent)
                result.success(true)
            } else {
                result.notImplemented()
            }
        }

        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermissions" -> {
                    requestRequiredPermissions()
                    result.success(true)
                }
                "setAlarm" -> {
                    val id = call.argument<String>("id") ?: ""
                    val hour = call.argument<Int>("hour") ?: 0
                    val minute = call.argument<Int>("minute") ?: 0
                    val message = call.argument<String>("message") ?: "LAE 强制提醒"
                    Log.i(TAG, "Flutter calls: setAlarm($id, $hour, $minute, $message)")
                    AlarmScheduler.schedule(this, id, hour, minute, message)
                    result.success(true)
                }
                "cancelAlarm" -> {
                    val id = call.argument<String>("id") ?: ""
                    Log.i(TAG, "Flutter calls: cancelAlarm($id)")
                    AlarmScheduler.cancel(this, id)
                    result.success(true)
                }
                "cancelAlarms" -> {
                    val ids = call.argument<List<String>>("ids") ?: emptyList()
                    Log.i(TAG, "Flutter calls: cancelAlarms($ids)")
                    ids.forEach { AlarmScheduler.cancel(this, it) }
                    result.success(true)
                }
                "testAlarm" -> {
                    val seconds = call.argument<Int>("delaySeconds") ?: 5
                    val message = call.argument<String>("message") ?: "Test"
                    Log.i(TAG, "Flutter calls: testAlarm($seconds 秒, $message)")
                    AlarmScheduler.scheduleTest(this, seconds, message)
                    result.success(true)
                }
                "scheduleAt" -> {
                    val id = call.argument<String>("id") ?: ""
                    val triggerTimeMs = call.argument<Any>("triggerTimeMs")?.let {
                        when (it) {
                            is Long -> it
                            is Int -> it.toLong()
                            else -> 0L
                        }
                    } ?: 0L
                    val message = call.argument<String>("message") ?: "LAE 日程提醒"
                    Log.i(TAG, "Flutter calls: scheduleAt($id, $triggerTimeMs, $message)")
                    AlarmScheduler.scheduleAt(this, id, triggerTimeMs, message)
                    result.success(true)
                }
                "cancelScheduleAlarm" -> {
                    val id = call.argument<String>("id") ?: ""
                    Log.i(TAG, "Flutter calls: cancelScheduleAlarm($id)")
                    AlarmScheduler.cancelOnce(this, id)
                    result.success(true)
                }
                "startScreenMonitor" -> {
                    Log.i(TAG, "Flutter calls: startScreenMonitor")
                    val serviceIntent = Intent(this, ScreenMonitorService::class.java)
                    ContextCompat.startForegroundService(this, serviceIntent)
                    result.success(true)
                }
                "stopScreenMonitor" -> {
                    Log.i(TAG, "Flutter calls: stopScreenMonitor")
                    val serviceIntent = Intent(this, ScreenMonitorService::class.java)
                    stopService(serviceIntent)
                    result.success(true)
                }
                "setContextAlarm" -> {
                    val id = call.argument<String>("id") ?: ""
                    val hour = call.argument<Int>("hour") ?: 0
                    val minute = call.argument<Int>("minute") ?: 0
                    val contextName = call.argument<String>("contextName") ?: "提醒"
                    Log.i(TAG, "Flutter calls: setContextAlarm($id, $hour, $minute, $contextName)")
                    AlarmScheduler.scheduleContext(this, id, hour, minute, contextName)
                    result.success(true)
                }
                "setContextAlarmOnce" -> {
                    val id = call.argument<String>("id") ?: ""
                    val delayMinutes = call.argument<Int>("delayMinutes") ?: 0
                    val contextName = call.argument<String>("contextName") ?: "提醒"
                    val alertType = call.argument<String>("alertType") ?: "start"
                    val contextId = call.argument<String>("contextId")
                    Log.i(TAG, "Flutter calls: setContextAlarmOnce($id, $delayMinutes, $contextName, $alertType, contextId=$contextId)")
                    AlarmScheduler.scheduleContextOnce(this, delayMinutes, id, contextName, alertType, contextId)
                    result.success(true)
                }
                "cancelContextAlarm" -> {
                    val id = call.argument<String>("id") ?: ""
                    Log.i(TAG, "Flutter calls: cancelContextAlarm($id)")
                    AlarmScheduler.cancelContext(this, id)
                    result.success(true)
                }
                "cancelContextAlarmOnce" -> {
                    val id = call.argument<String>("id") ?: ""
                    Log.i(TAG, "Flutter calls: cancelContextAlarmOnce($id)")
                    AlarmScheduler.cancelContextOnce(this, id)
                    result.success(true)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
        handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent) {
        val cmd = intent.getStringExtra("cmd")
        if (cmd == "start_bedtime") {
            methodChannel?.invokeMethod("onBedtimeStartRequested", null)
            intent.removeExtra("cmd") // consume it
        } else if (cmd == "start_context") {
            val contextId = intent.getStringExtra("context_id")
            methodChannel?.invokeMethod("onContextStartRequested", contextId)
            intent.removeExtra("cmd")
            intent.removeExtra("context_id")
        } else if (cmd == "end_context") {
            val contextId = intent.getStringExtra("context_id")
            methodChannel?.invokeMethod("onContextEndRequested", contextId)
            intent.removeExtra("cmd")
            intent.removeExtra("context_id")
        }
        
        val route = intent.getStringExtra("route")
        if (route != null) {
            surveyChannel?.invokeMethod("navigate", route)
            intent.removeExtra("route")
        }
    }

    private fun requestRequiredPermissions() {
        // 1. 请求通知权限 (Android 13+)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val hasNotificationPermission = checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
            if (!hasNotificationPermission) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                    100
                )
            }
        }
        
        // 2. 请求全屏通知意图权限 (Android 14+)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val notificationManager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            if (!notificationManager.canUseFullScreenIntent()) {
                val intent = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                    data = android.net.Uri.parse("package:$packageName")
                }
                startActivity(intent)
            }
        }

        // 3. 请求精确闹钟权限 (Android 12+)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val alarmManager = getSystemService(ALARM_SERVICE) as android.app.AlarmManager
            if (!alarmManager.canScheduleExactAlarms()) {
                val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                    data = android.net.Uri.parse("package:$packageName")
                }
                startActivity(intent)
            }
        }
    }
}

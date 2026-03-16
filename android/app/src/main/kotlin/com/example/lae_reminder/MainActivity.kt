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

class MainActivity : FlutterActivity() {
    private val CHANNEL = "lae_reminder/alarm"
    private val TAG = "MainActivity"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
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
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun requestRequiredPermissions() {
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
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val notificationManager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            if (!notificationManager.canUseFullScreenIntent()) {
                val intent = Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                    data = android.net.Uri.parse("package:$packageName")
                }
                startActivity(intent)
            }
        }
    }
}

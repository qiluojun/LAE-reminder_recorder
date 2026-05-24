package com.example.lae_reminder.services

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat
import com.example.lae_reminder.activities.AlarmActivity

/**
 * 屏幕状态监控前台服务
 *
 * 采用 LAE-watcher 的累积计时方案：
 * - 每秒 tick 检查累积亮屏时长
 * - 检查服务启动时的初始屏幕状态
 * - hasTriggered 标志防止同一亮屏周期内重复触发
 * - 超过阈值后重置计时器，下次亮屏重新开始
 */
class ScreenMonitorService : Service() {

    private val TAG = "ScreenMonitorService"
    private var screenReceiver: BroadcastReceiver? = null
    private val handler = Handler(Looper.getMainLooper())

    // 累积计时状态（LAE-watcher 方案）
    private var accumulatedTimeMs: Long = 0L
    private var screenOnStartTime: Long = 0L
    private var isScreenCurrentlyOn = false
    private var hasTriggered = false

    // 触发阈值（秒）
    private val THRESHOLD_SECONDS = 30

    companion object {
        const val NOTIFICATION_ID = 2001
        const val CHANNEL_ID = "lae_screen_monitor"
    }

    // 每秒 tick，检查是否超过阈值
    private val tickRunnable = object : Runnable {
        override fun run() {
            if (isScreenCurrentlyOn) {
                val currentSessionMs = SystemClock.elapsedRealtime() - screenOnStartTime
                val totalMs = accumulatedTimeMs + currentSessionMs
                val totalSeconds = totalMs / 1000

                if (totalSeconds % 5 == 0L) {
                    Log.d(TAG, "⏱ 亮屏计时中: ${totalSeconds}s / ${THRESHOLD_SECONDS}s")
                }

                if (totalSeconds >= THRESHOLD_SECONDS && !hasTriggered) {
                    Log.i(TAG, "⚠️ 亮屏超过 ${THRESHOLD_SECONDS}s，触发全屏提醒！")
                    hasTriggered = true
                    // 重置累积时间，为下一轮做准备
                    accumulatedTimeMs = 0L
                    screenOnStartTime = SystemClock.elapsedRealtime()
                    triggerScreenAlarm()
                }
            }
            handler.postDelayed(this, 1000)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification())
        registerScreenReceiver()
        checkInitialScreenState()   // 关键：检查启动时屏幕状态
        handler.post(tickRunnable)  // 启动每秒 tick
        Log.i(TAG, "ScreenMonitorService 已启动，阈值 ${THRESHOLD_SECONDS}s")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.i(TAG, "ScreenMonitorService onStartCommand")
        return START_STICKY
    }

    /**
     * 服务启动时检查屏幕是否已经亮着
     * 若已亮屏则立即开始计时，避免漏掉"服务启动前已亮屏"的情况
     */
    private fun checkInitialScreenState() {
        try {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            val isScreenOn = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT_WATCH) {
                powerManager.isInteractive
            } else {
                @Suppress("DEPRECATION")
                powerManager.isScreenOn
            }
            Log.d(TAG, "初始屏幕状态: ${if (isScreenOn) "亮屏" else "息屏"}")
            if (isScreenOn) {
                isScreenCurrentlyOn = true
                screenOnStartTime = SystemClock.elapsedRealtime()
                Log.i(TAG, "✓ 服务启动时已亮屏，开始计时")
            }
        } catch (e: Exception) {
            Log.e(TAG, "检查初始屏幕状态失败", e)
        }
    }

    private fun registerScreenReceiver() {
        screenReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                when (intent.action) {
                    Intent.ACTION_SCREEN_ON -> onScreenOn()
                    Intent.ACTION_SCREEN_OFF -> onScreenOff()
                }
            }
        }
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
        }
        registerReceiver(screenReceiver, filter)
    }

    private fun onScreenOn() {
        if (isScreenCurrentlyOn) return
        Log.i(TAG, "📱 屏幕亮起，开始计时")
        isScreenCurrentlyOn = true
        screenOnStartTime = SystemClock.elapsedRealtime()
        hasTriggered = false  // 新的亮屏周期，允许再次触发
    }

    private fun onScreenOff() {
        if (!isScreenCurrentlyOn) return
        Log.i(TAG, "📱 屏幕熄灭，暂停计时")
        isScreenCurrentlyOn = false
        val sessionMs = SystemClock.elapsedRealtime() - screenOnStartTime
        accumulatedTimeMs += sessionMs
        Log.d(TAG, "本次亮屏: ${sessionMs / 1000}s，累计: ${accumulatedTimeMs / 1000}s")
    }

    private fun triggerScreenAlarm() {
        Log.i(TAG, "🚨 启动 AlarmActivity（亮屏警告）")
        val alarmIntent = Intent(this, AlarmActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra(AlarmActivity.EXTRA_ALARM_ID, "screen_warning")
            putExtra(AlarmActivity.EXTRA_ALARM_MESSAGE, "放下手机！\n你已连续看了 ${THRESHOLD_SECONDS} 秒屏幕。")
        }
        try {
            startActivity(alarmIntent)
            Log.i(TAG, "✓ AlarmActivity 已启动")
        } catch (e: Exception) {
            Log.e(TAG, "✗ 启动 AlarmActivity 失败", e)
        }
    }

    private fun buildNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("LAE 状态监控中")
            .setContentText("监控手机亮屏时长（>${THRESHOLD_SECONDS}s 提醒）")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setOngoing(true)
            .build()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "LAE Screen Monitor",
                NotificationManager.IMPORTANCE_LOW
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        handler.removeCallbacks(tickRunnable)
        screenReceiver?.let {
            try { unregisterReceiver(it) } catch (e: Exception) { }
        }
        Log.i(TAG, "ScreenMonitorService Destroyed")
    }

    override fun onBind(intent: Intent?): IBinder? = null
}

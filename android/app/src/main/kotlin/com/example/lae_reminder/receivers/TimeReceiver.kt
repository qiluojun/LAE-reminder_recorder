package com.example.lae_reminder.receivers

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import android.util.Log
import androidx.core.content.ContextCompat
import com.example.lae_reminder.activities.AlarmActivity
import com.example.lae_reminder.services.SurveyForegroundService
import com.example.lae_reminder.utils.AlarmScheduler
import com.example.lae_reminder.utils.SurveyAlarmScheduler

class TimeReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "TimeReceiver"
        const val ACTION_ALARM = "com.example.lae_reminder.ACTION_ALARM"
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_ALARM -> {
                handleAlarm(context, intent)
            }
            Intent.ACTION_BOOT_COMPLETED -> {
                Log.i(TAG, "Boot completed — rescheduling survey alarms and restarting fallback service")
                SurveyAlarmScheduler.schedule(context)
                val serviceIntent = Intent(context, SurveyForegroundService::class.java)
                ContextCompat.startForegroundService(context, serviceIntent)
            }
        }
    }

    private fun handleAlarm(context: Context, intent: Intent) {
        Log.i(TAG, "Alarm triggered")
        
        val alarmId = intent.getStringExtra("alarm_id") ?: "unknown"
        val alarmMessage = intent.getStringExtra("alarm_message") ?: "提醒"
        val hour = intent.getIntExtra("alarm_hour", 0)
        val minute = intent.getIntExtra("alarm_minute", 0)
        val isOneTime = intent.getBooleanExtra("alarm_is_one_time", false)

        wakeUpScreen(context)

        Log.d(TAG, "Starting AlarmActivity...")
        val activityIntent = Intent(context, AlarmActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS or
                    Intent.FLAG_ACTIVITY_NO_USER_ACTION
            putExtra(AlarmActivity.EXTRA_ALARM_ID, alarmId)
            putExtra(AlarmActivity.EXTRA_ALARM_MESSAGE, alarmMessage)
            putExtra(AlarmActivity.EXTRA_ALARM_HOUR, hour)
            putExtra(AlarmActivity.EXTRA_ALARM_MINUTE, minute)
        }

        try {
            context.startActivity(activityIntent)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to start AlarmActivity", e)
        }

        if (alarmId != "test" && !isOneTime) {
            AlarmScheduler.schedule(context, alarmId, hour, minute, alarmMessage)
        }
    }

    private fun wakeUpScreen(context: Context) {
        try {
            val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            val wakeLock = powerManager.newWakeLock(
                PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                PowerManager.ACQUIRE_CAUSES_WAKEUP or
                PowerManager.ON_AFTER_RELEASE,
                "LAEReminder:AlarmWakeLock"
            )
            wakeLock.acquire(3000L)
        } catch (e: Exception) {
            Log.e(TAG, "WakeUpScreen failed", e)
        }
    }
}

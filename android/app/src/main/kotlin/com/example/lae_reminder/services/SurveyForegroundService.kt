package com.example.lae_reminder.services

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationCompat
import com.example.lae_reminder.MainActivity
import com.example.lae_reminder.utils.SurveyAlarmScheduler
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

class SurveyForegroundService : Service() {

    private val TAG = "SurveyForegroundService"
    private val notifHandler = Handler(Looper.getMainLooper())
    private val alarmStaleHandler = Handler(Looper.getMainLooper())
    
    private val notifRunnable = object : Runnable {
        override fun run() {
            checkAndFireSurveyNotifications()
            // Poll every 3 minutes for simplicity, or 1 minute to be more precise
            notifHandler.postDelayed(this, 3 * 60_000L)
        }
    }

    private val alarmStaleRunnable = object : Runnable {
        override fun run() {
            SurveyAlarmScheduler.schedule(this@SurveyForegroundService)
            alarmStaleHandler.postDelayed(this, 15 * 60_000L)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        Log.i(TAG, "Service started")
        createNotificationChannels()

        // Build an invisible (silent, no text) persistent notification.
        // The channel importance is NONE so it won't appear in the shade.
        val notifBuilder = NotificationCompat.Builder(this, "survey_foreground_channel")
            .setSmallIcon(android.R.drawable.ic_menu_recent_history)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .setShowWhen(false)
            .setSilent(true)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // FOREGROUND_SERVICE_DEFERRED = don't show notification immediately
            startForeground(
                2000,
                notifBuilder.build(),
                android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(2000, notifBuilder.build())
        }

        notifHandler.post(notifRunnable)
        alarmStaleHandler.post(alarmStaleRunnable)

        return START_STICKY
    }

    override fun onDestroy() {
        Log.i(TAG, "Service destroyed")
        notifHandler.removeCallbacks(notifRunnable)
        alarmStaleHandler.removeCallbacks(alarmStaleRunnable)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            // Foreground service channel: IMPORTANCE_NONE → invisible in notification shade
            if (nm.getNotificationChannel("survey_foreground_channel") == null) {
                val fgChannel = NotificationChannel(
                    "survey_foreground_channel",
                    "Survey Service (Background)",
                    NotificationManager.IMPORTANCE_NONE
                ).apply {
                    setShowBadge(false)
                }
                nm.createNotificationChannel(fgChannel)
            }

            // Fallback reminder channel: keep HIGH importance
            try { nm.deleteNotificationChannel("survey_reminder_channel") } catch (e: Exception) {}
            nm.createNotificationChannel(
                NotificationChannel(
                    "survey_reminder_channel",
                    "Survey Reminders (Fallback)",
                    NotificationManager.IMPORTANCE_HIGH
                )
            )
        }
    }


    private fun checkAndFireSurveyNotifications() {
        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val todayStr = SimpleDateFormat("yyyy-MM-dd", Locale.getDefault()).format(Date())
        
        var idList = emptyList<String>()
        try {
            val rawListStr = prefs.getString("flutter.survey_active_ids", "") ?: ""
            if (rawListStr.startsWith("VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu")) {
                val jsonStr = rawListStr.substring("VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu".length)
                val jsonArray = org.json.JSONArray(jsonStr)
                val temp = mutableListOf<String>()
                for (i in 0 until jsonArray.length()) {
                    temp.add(jsonArray.getString(i))
                }
                idList = temp
            }
        } catch (e: Exception) {}

        val cal = Calendar.getInstance()
        val nowMinutes = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)

        for (id in idList) {
            val hour = prefs.getLong("flutter.survey_time_${id}_hour", 8L).toInt()
            val min = prefs.getLong("flutter.survey_time_${id}_minute", 0L).toInt()
            
            val targetMinutes = hour * 60 + min
            
            // Fallback window: +10 to +15 mins
            if (nowMinutes in (targetMinutes + 10)..(targetMinutes + 15)) {
                val isCompleted = prefs.getBoolean("flutter.survey_completed_${id}_$todayStr", false)
                val isOsSent = prefs.getString("survey_os_sent_${id}", "") == todayStr
                val isFallbackSent = prefs.getString("survey_fallback_sent_${id}", "") == todayStr
                
                if (!isCompleted && !isOsSent && !isFallbackSent) {
                    showSurveyReminderNotification(id)
                    prefs.edit().putString("survey_fallback_sent_${id}", todayStr).apply()
                }
            }
        }
    }

    private fun showSurveyReminderNotification(blueprintId: String) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        
        val intent = Intent(this, MainActivity::class.java).apply {
            putExtra("route", "/")
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            blueprintId.hashCode() + 1000,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(this, "survey_reminder_channel")
            .setSmallIcon(com.example.lae_reminder.R.mipmap.ic_launcher)
            .setContentTitle("问卷提醒")
            .setContentText("请填写问卷")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)

        nm.notify(blueprintId.hashCode() + 1000, builder.build())
        Log.i(TAG, "Fallback notification shown for $blueprintId")
    }
}

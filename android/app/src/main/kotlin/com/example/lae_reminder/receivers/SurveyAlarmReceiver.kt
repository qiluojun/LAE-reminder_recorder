package com.example.lae_reminder.receivers

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.app.NotificationCompat
import com.example.lae_reminder.MainActivity
import com.example.lae_reminder.utils.SurveyAlarmScheduler
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class SurveyAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val blueprintId = intent.getStringExtra("blueprint_id") ?: return
        Log.i("SurveyAlarmReceiver", "Received alarm for survey: $blueprintId")

        // Reschedule for next day immediately
        SurveyAlarmScheduler.schedule(context)

        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val todayStr = SimpleDateFormat("yyyy-MM-dd", Locale.getDefault()).format(Date())
        
        // Check if already completed today
        val isCompleted = prefs.getBoolean("flutter.survey_completed_${blueprintId}_$todayStr", false)
        if (isCompleted) {
            Log.i("SurveyAlarmReceiver", "Survey $blueprintId already completed today. Skipping notification.")
            return
        }

        // Show Notification
        showNotification(context, blueprintId)

        // Mark as sent in OS layer today to prevent foreground service fallback from sending duplicate
        prefs.edit().putString("survey_os_sent_${blueprintId}", todayStr).apply()
    }

    private fun showNotification(context: Context, blueprintId: String) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        
        val intent = Intent(context, MainActivity::class.java).apply {
            putExtra("route", "/")
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }

        val pendingIntent = PendingIntent.getActivity(
            context,
            blueprintId.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        // Generic title and text as requested
        val title = "问卷提醒"
        val text = "请填写问卷"

        val builder = NotificationCompat.Builder(context, "survey_os_channel")
            .setSmallIcon(com.example.lae_reminder.R.mipmap.ic_launcher) // App Launcher icon
            .setContentTitle(title)
            .setContentText(text)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .setVibrate(longArrayOf(1000, 1000, 1000))

        nm.notify(blueprintId.hashCode(), builder.build())
        Log.i("SurveyAlarmReceiver", "Notification shown for $blueprintId")
    }
}

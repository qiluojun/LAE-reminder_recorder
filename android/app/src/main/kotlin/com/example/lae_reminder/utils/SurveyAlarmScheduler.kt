package com.example.lae_reminder.utils

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import com.example.lae_reminder.receivers.SurveyAlarmReceiver
import java.util.Calendar

object SurveyAlarmScheduler {

    private const val TAG = "SurveyAlarmScheduler"
    private const val REQUEST_CODE_BASE = 5000

    fun schedule(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (!alarmManager.canScheduleExactAlarms()) {
                Log.w(TAG, "No SCHEDULE_EXACT_ALARM permission, using inexact alarms")
            }
        }

        // Create/recreate channel with high importance
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                nm.deleteNotificationChannel("survey_os_channel")
            } catch (e: SecurityException) {
                // ignore
            }
            val channel = NotificationChannel(
                "survey_os_channel",
                "Survey Reminders",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                enableVibration(true)
            }
            nm.createNotificationChannel(channel)
        }

        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val activeIdsStr = prefs.getString("flutter.survey_active_ids", "[]") ?: "[]"
        // This is a JSON string array of IDs saved by Flutter, but Flutter's setStringList actually
        // saves it slightly differently if not careful. Let's assume it's a JSON array if we used jsonEncode,
        // but Flutter SharedPreferences uses a special format for string lists.
        // Wait, in dart we used `setStringList('survey_active_ids', activeIds)`.
        // The native SharedPreferences will have it as a String set or a special JSON?
        // Flutter shared_preferences actually prefixes list items with a specific format,
        // or starting from newer versions it uses a JSON string: '["id1","id2"]' or prefix `VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu` which is base64.
        // Actually, shared_preferences on Android saves List<String> as a JSON string starting with `VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu` + JSON array.
        // Let's decode it safely.
        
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
        } catch (e: Exception) {
            Log.e(TAG, "Failed to parse survey_active_ids", e)
        }

        Log.i(TAG, "Scheduling surveys for active IDs: $idList")

        for (id in idList) {
            val hour = prefs.getLong("flutter.survey_time_${id}_hour", 8L).toInt()
            val min = prefs.getLong("flutter.survey_time_${id}_minute", 0L).toInt()

            val calendar = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, min)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) {
                    add(Calendar.DAY_OF_MONTH, 1)
                }
            }

            val intent = Intent(context, SurveyAlarmReceiver::class.java).apply {
                putExtra("blueprint_id", id)
            }
            
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE_BASE + id.hashCode(),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    if (alarmManager.canScheduleExactAlarmsCompat()) {
                        alarmManager.setExactAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            calendar.timeInMillis,
                            pendingIntent
                        )
                    } else {
                        alarmManager.setAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            calendar.timeInMillis,
                            pendingIntent
                        )
                    }
                } else {
                    alarmManager.setExact(AlarmManager.RTC_WAKEUP, calendar.timeInMillis, pendingIntent)
                }
                Log.i(TAG, "Survey alarm set for $id at $hour:$min")
            } catch (e: SecurityException) {
                Log.e(TAG, "Failed to schedule exact alarm", e)
            }
        }
    }

    private fun AlarmManager.canScheduleExactAlarmsCompat(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            this.canScheduleExactAlarms()
        } else {
            true
        }
    }
}

package com.example.lae_reminder.utils

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import com.example.lae_reminder.receivers.TimeReceiver
import java.util.Calendar

object AlarmScheduler {

    private const val TAG = "AlarmScheduler"
    private const val REQUEST_CODE_BASE = 1000
    private const val REQUEST_CODE_TEST = 1999
    private const val REQUEST_CODE_ONCE_BASE = 3000

    fun schedule(context: Context, id: String, hour: Int, minute: Int, message: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (!alarmManager.canScheduleExactAlarms()) {
                Log.e(TAG, "No SCHEDULE_EXACT_ALARM permission.")
                return
            }
        }

        val intent = Intent(context, TimeReceiver::class.java).apply {
            action = TimeReceiver.ACTION_ALARM
            putExtra("alarm_id", id)
            putExtra("alarm_message", message)
            putExtra("alarm_hour", hour)
            putExtra("alarm_minute", minute)
        }

        val requestCode = REQUEST_CODE_BASE + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val triggerTime = calculateNextTriggerTime(hour, minute)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = Intent(context, com.example.lae_reminder.MainActivity::class.java)
                val showPendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    showIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerTime, showPendingIntent)
                alarmManager.setAlarmClock(alarmClockInfo, pendingIntent)
            } else {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerTime,
                    pendingIntent
                )
            }
            Log.i(TAG, "Alarm set: ID=[$id] at $hour:$minute")
        } catch (e: SecurityException) {
            Log.e(TAG, "Failed to set alarm", e)
        }
    }

    fun scheduleOnce(context: Context, delayMinutes: Int, id: String, message: String, hour: Int, minute: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (!alarmManager.canScheduleExactAlarms()) return
        }

        val intent = Intent(context, TimeReceiver::class.java).apply {
            action = TimeReceiver.ACTION_ALARM
            putExtra("alarm_id", id)
            putExtra("alarm_message", message)
            putExtra("alarm_hour", hour)
            putExtra("alarm_minute", minute)
        }
        val requestCode = REQUEST_CODE_BASE + 5555 + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val triggerTime = System.currentTimeMillis() + (delayMinutes * 60 * 1000L)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = Intent(context, com.example.lae_reminder.MainActivity::class.java)
                val showPendingIntent = PendingIntent.getActivity(
                    context, 0, showIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerTime, showPendingIntent)
                alarmManager.setAlarmClock(alarmClockInfo, pendingIntent)
            } else {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed", e)
        }
    }

    fun cancel(context: Context, id: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, TimeReceiver::class.java).apply {
            action = TimeReceiver.ACTION_ALARM
        }
        val requestCode = REQUEST_CODE_BASE + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarmManager.cancel(pendingIntent)
        Log.i(TAG, "Alarm canceled: ID=[$id]")
    }

    private fun calculateNextTriggerTime(hour: Int, minute: Int): Long {
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_MONTH, 1)
            }
        }
        return calendar.timeInMillis
    }

    fun scheduleAt(context: Context, id: String, triggerTimeMs: Long, message: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (!alarmManager.canScheduleExactAlarms()) {
                Log.e(TAG, "No SCHEDULE_EXACT_ALARM permission.")
                return
            }
        }

        val intent = Intent(context, TimeReceiver::class.java).apply {
            action = TimeReceiver.ACTION_ALARM
            putExtra("alarm_id", id)
            putExtra("alarm_message", message)
            putExtra("alarm_hour", 0)
            putExtra("alarm_minute", 0)
            putExtra("alarm_is_one_time", true)
        }

        val requestCode = REQUEST_CODE_ONCE_BASE + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = Intent(context, com.example.lae_reminder.MainActivity::class.java)
                val showPendingIntent = PendingIntent.getActivity(
                    context, 0, showIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerTimeMs, showPendingIntent)
                alarmManager.setAlarmClock(alarmClockInfo, pendingIntent)
            } else {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTimeMs, pendingIntent)
            }
            Log.i(TAG, "One-time alarm set: ID=[$id] at $triggerTimeMs")
        } catch (e: SecurityException) {
            Log.e(TAG, "Failed to set one-time alarm", e)
        }
    }

    fun cancelOnce(context: Context, id: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, TimeReceiver::class.java).apply {
            action = TimeReceiver.ACTION_ALARM
        }
        val requestCode = REQUEST_CODE_ONCE_BASE + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarmManager.cancel(pendingIntent)
        Log.i(TAG, "One-time alarm canceled: ID=[$id]")
    }

    fun scheduleTest(context: Context, delaySeconds: Int, message: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (!alarmManager.canScheduleExactAlarms()) return
        }

        val intent = Intent(context, TimeReceiver::class.java).apply {
            action = TimeReceiver.ACTION_ALARM
            putExtra("alarm_id", "test")
            putExtra("alarm_message", message)
            putExtra("alarm_hour", 0)
            putExtra("alarm_minute", 0)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_TEST,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val triggerTime = System.currentTimeMillis() + (delaySeconds * 1000L)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = Intent(context, com.example.lae_reminder.MainActivity::class.java)
                val showPendingIntent = PendingIntent.getActivity(
                    context, 0, showIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerTime, showPendingIntent)
                alarmManager.setAlarmClock(alarmClockInfo, pendingIntent)
            } else {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            }
        } catch (e: SecurityException) {
            Log.e(TAG, "Failed test alarm", e)
        }
    }

    private const val REQUEST_CODE_CONTEXT_BASE = 4000

    fun scheduleContext(context: Context, id: String, hour: Int, minute: Int, contextName: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (!alarmManager.canScheduleExactAlarms()) return
        }

        val intent = Intent(context, com.example.lae_reminder.receivers.ContextAlarmReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("contextName", contextName)
        }

        val requestCode = REQUEST_CODE_CONTEXT_BASE + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val triggerTime = calculateNextTriggerTime(hour, minute)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = Intent(context, com.example.lae_reminder.MainActivity::class.java)
                val showPendingIntent = PendingIntent.getActivity(
                    context, 0, showIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerTime, showPendingIntent)
                alarmManager.setAlarmClock(alarmClockInfo, pendingIntent)
            } else {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            }
            Log.i(TAG, "Context Alarm set: ID=[$id] at $hour:$minute")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to set context alarm", e)
        }
    }

    /**
     * [contextId] only needs to be supplied for tag alarms (alertType="start").
     * For end alarms (alertType="end"), [id] itself is the context ID and
     * the trigger time is automatically persisted to SharedPreferences so that
     * snooze logic in ContextAlertActivity can extend the end alarm when needed.
     */
    fun scheduleContextOnce(context: Context, delayMinutes: Int, id: String, contextName: String, alertType: String = "start", contextId: String? = null) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (!alarmManager.canScheduleExactAlarms()) return
        }

        val triggerTime = System.currentTimeMillis() + (delayMinutes * 60 * 1000L)

        // Persist end alarm trigger time so ContextAlertActivity can extend it on snooze
        if (alertType == "end") {
            val prefs = context.getSharedPreferences("lae_context_prefs", Context.MODE_PRIVATE)
            prefs.edit().putLong("end_time_$id", triggerTime).apply()
            Log.i(TAG, "Stored context end time: contextId=$id, triggerTime=$triggerTime")
        }

        val intent = Intent(context, com.example.lae_reminder.receivers.ContextAlarmReceiver::class.java).apply {
            putExtra("id", id)
            putExtra("contextName", contextName)
            putExtra("alertType", alertType)
            if (contextId != null) putExtra("contextId", contextId)
        }

        val requestCode = REQUEST_CODE_CONTEXT_BASE + 5555 + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val showIntent = Intent(context, com.example.lae_reminder.MainActivity::class.java)
                val showPendingIntent = PendingIntent.getActivity(
                    context, 0, showIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val alarmClockInfo = AlarmManager.AlarmClockInfo(triggerTime, showPendingIntent)
                alarmManager.setAlarmClock(alarmClockInfo, pendingIntent)
            } else {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerTime, pendingIntent)
            }
            Log.i(TAG, "Context Once alarm set: ID=[$id] alertType=$alertType delay=${delayMinutes}min contextId=$contextId")
        } catch (e: Exception) {
            Log.e(TAG, "Failed", e)
        }
    }

    /** Returns the stored end alarm trigger timestamp for [contextId], or 0 if not found. */
    fun getContextEndTime(context: Context, contextId: String): Long {
        val prefs = context.getSharedPreferences("lae_context_prefs", Context.MODE_PRIVATE)
        return prefs.getLong("end_time_$contextId", 0L)
    }

    fun cancelContextOnce(context: Context, id: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, com.example.lae_reminder.receivers.ContextAlarmReceiver::class.java)
        val requestCode = REQUEST_CODE_CONTEXT_BASE + 5555 + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarmManager.cancel(pendingIntent)
        Log.i(TAG, "Context Once alarm canceled: ID=[$id]")
    }

    fun cancelContext(context: Context, id: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, com.example.lae_reminder.receivers.ContextAlarmReceiver::class.java)
        val requestCode = REQUEST_CODE_CONTEXT_BASE + id.hashCode()
        val pendingIntent = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        alarmManager.cancel(pendingIntent)
        Log.i(TAG, "Context Alarm canceled: ID=[$id]")
    }
}


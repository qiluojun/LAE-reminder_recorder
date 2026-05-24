package com.example.lae_reminder.receivers

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import com.example.lae_reminder.activities.ContextAlertActivity

class ContextAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: return
        val contextName = intent.getStringExtra("contextName") ?: "提醒"
        val alertType = intent.getStringExtra("alertType") ?: "start"
        val contextId = intent.getStringExtra("contextId")

        Log.d("ContextAlarmReceiver", "Received context alarm for ID: $id, Name: $contextName, alertType: $alertType, contextId: $contextId")

        val alertIntent = Intent(context, ContextAlertActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("id", id)
            putExtra("contextName", contextName)
            putExtra("alertType", alertType)
            if (contextId != null) putExtra("contextId", contextId)
        }
        context.startActivity(alertIntent)
    }
}

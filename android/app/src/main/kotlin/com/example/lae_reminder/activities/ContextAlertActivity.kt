package com.example.lae_reminder.activities

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.EditText
import android.widget.TextView
import android.widget.Toast
import com.example.lae_reminder.R
import com.example.lae_reminder.utils.AlarmScheduler

class ContextAlertActivity : Activity() {

    companion object {
        private const val TAG = "ContextAlertActivity"
    }

    private var wakeLock: PowerManager.WakeLock? = null
    private var vibrator: Vibrator? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        Log.i(TAG, "ContextAlertActivity onCreate")
        acquireWakeLock()
        setupWindowFlags()
        setContentView(R.layout.activity_context_alert)
        triggerAlertFeedback()
        initViews()
    }

    private fun acquireWakeLock() {
        try {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = powerManager.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK or
                PowerManager.ACQUIRE_CAUSES_WAKEUP or
                PowerManager.ON_AFTER_RELEASE,
                "LAEReminder:ContextAlertWakeLock"
            )
            wakeLock?.acquire(30000L) // Release after 30 seconds if unused
        } catch (e: Exception) {
            Log.e(TAG, "WakeLock failed", e)
        }
    }

    private fun setupWindowFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }
        window.addFlags(
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
            WindowManager.LayoutParams.FLAG_ALLOW_LOCK_WHILE_SCREEN_ON
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val keyguardManager = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                keyguardManager.requestDismissKeyguard(this, null)
            } catch (e: Exception) { }
        }
    }

    private fun triggerAlertFeedback() {
        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vibratorManager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vibratorManager.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }

            if (vibrator?.hasVibrator() == true) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val pattern = longArrayOf(0, 300, 200, 300)
                    val effect = VibrationEffect.createWaveform(pattern, -1)
                    vibrator?.vibrate(effect)
                } else {
                    @Suppress("DEPRECATION")
                    vibrator?.vibrate(longArrayOf(0, 300, 200, 300), -1)
                }
            }
        } catch (e: Exception) { }
    }

    private fun initViews() {
        val titleText = findViewById<TextView>(R.id.contextTitleText)
        val btnStart = findViewById<Button>(R.id.btnStartContext)
        val btnEnd = findViewById<Button>(R.id.btnEndContext)
        val btnSnooze5 = findViewById<Button>(R.id.btnSnooze5)
        val btnSnooze10 = findViewById<Button>(R.id.btnSnooze10)
        val btnSnooze20 = findViewById<Button>(R.id.btnSnooze20)
        val editSnoozeMinutes = findViewById<EditText>(R.id.editSnoozeMinutes)
        val btnSnoozeCustom = findViewById<Button>(R.id.btnSnoozeCustom)
        
        val contextName = intent.getStringExtra("contextName") ?: "未知情境"
        val id = intent.getStringExtra("id") ?: ""
        val alertType = intent.getStringExtra("alertType") ?: "start"
        // For end alarms, contextId == id; for tag alarms, contextId is passed separately
        val contextId = intent.getStringExtra("contextId") ?: if (alertType == "end") id else null

        Log.i(TAG, "initViews: id=$id, contextName=$contextName, alertType=$alertType, contextId=$contextId")
        
        titleText.text = contextName
        
        if (alertType == "end") {
            // End mode: hide start button, show end button
            btnStart.visibility = View.GONE
            btnEnd.visibility = View.VISIBLE
            
            btnEnd.setOnClickListener {
                val launchIntent = Intent(this, com.example.lae_reminder.MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    putExtra("cmd", "end_context")
                    putExtra("context_id", id)
                }
                startActivity(launchIntent)
                finish()
            }
        } else {
            // Start mode: show start button, hide end button
            btnStart.visibility = View.VISIBLE
            btnEnd.visibility = View.GONE
            
            btnStart.setOnClickListener {
                val launchIntent = Intent(this, com.example.lae_reminder.MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                    putExtra("cmd", "start_context")
                    putExtra("context_id", id)
                }
                startActivity(launchIntent)
                finish()
            }
        }
        
        // Snooze buttons work in both modes, preserving alertType
        btnSnooze5.setOnClickListener { snoozeAndFinish(5, id, contextName, alertType, contextId) }
        btnSnooze10.setOnClickListener { snoozeAndFinish(10, id, contextName, alertType, contextId) }
        btnSnooze20.setOnClickListener { snoozeAndFinish(20, id, contextName, alertType, contextId) }

        // Custom snooze
        btnSnoozeCustom.setOnClickListener {
            val input = editSnoozeMinutes.text.toString().trim()
            val minutes = input.toIntOrNull()
            if (minutes != null && minutes > 0) {
                snoozeAndFinish(minutes, id, contextName, alertType, contextId)
            } else {
                Toast.makeText(this, "请输入有效的分钟数", Toast.LENGTH_SHORT).show()
            }
        }
    }

    private fun snoozeAndFinish(delayMinutes: Int, id: String, contextName: String, alertType: String, contextId: String?) {
        Log.i(TAG, "Snoozing context alert: ID=$id, alertType=$alertType, delay=${delayMinutes}min, contextId=$contextId")
        // Re-schedule this alarm (carry contextId forward so subsequent snoozes can also extend)
        AlarmScheduler.scheduleContextOnce(this, delayMinutes, id, contextName, alertType, contextId)

        // Auto-extend context end alarm if this tag alarm's snooze exceeds the current end time
        var extended = false
        if (alertType != "end" && contextId != null) {
            val snoozeFireTime = System.currentTimeMillis() + (delayMinutes * 60 * 1000L)
            val storedEndTime = AlarmScheduler.getContextEndTime(this, contextId)
            if (storedEndTime > 0L && snoozeFireTime >= storedEndTime) {
                // Add 3-minute buffer so the end alert fires after the user handles the tag alarm
                val newEndTime = snoozeFireTime + (3 * 60 * 1000L)
                val newEndDelayMinutes = maxOf(1, ((newEndTime - System.currentTimeMillis()) / 60000).toInt())
                val baseContextName = contextName.substringBefore(" - ")
                val endContextName = "$baseContextName - 时间到了"
                AlarmScheduler.cancelContextOnce(this, contextId)
                // alertType="end" → scheduleContextOnce will update SharedPreferences automatically
                AlarmScheduler.scheduleContextOnce(this, newEndDelayMinutes, contextId, endContextName, "end")
                extended = true
                Log.i(TAG, "Auto-extended context end: contextId=$contextId, newEndDelay=${newEndDelayMinutes}min")
            }
        }

        val msg = if (extended) "${delayMinutes}分钟后再次提醒（情境时长已自动延长）" else "${delayMinutes}分钟后再次提醒"
        Toast.makeText(this, msg, Toast.LENGTH_SHORT).show()
        finish()
    }

    override fun onDestroy() {
        super.onDestroy()
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (e: Exception) { }
        try {
            vibrator?.cancel()
        } catch (e: Exception) { }
    }
}

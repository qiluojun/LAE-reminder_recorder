package com.example.lae_reminder.activities

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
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
import android.widget.TextView
import android.os.CountDownTimer
import android.content.Intent
import com.example.lae_reminder.R
import com.example.lae_reminder.utils.AlarmScheduler

class AlarmActivity : Activity() {

    companion object {
        private const val TAG = "AlarmActivity"
        const val EXTRA_ALARM_ID = "alarm_id"
        const val EXTRA_ALARM_MESSAGE = "alarm_message"
        const val EXTRA_ALARM_HOUR = "alarm_hour"
        const val EXTRA_ALARM_MINUTE = "alarm_minute"
    }

    private var wakeLock: PowerManager.WakeLock? = null
    private var vibrator: Vibrator? = null
    private var countDownTimer: CountDownTimer? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        Log.i(TAG, "AlarmActivity onCreate")
        acquireWakeLock()
        setupWindowFlags()
        setContentView(R.layout.activity_alarm)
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
                "LAEReminder:AlarmActivityWakeLock"
            )
            wakeLock?.acquire(30000L)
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
            } catch (e: Exception) {
            }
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
                    val pattern = longArrayOf(0, 500, 200, 500, 200, 500)
                    val effect = VibrationEffect.createWaveform(pattern, -1)
                    vibrator?.vibrate(effect)
                } else {
                    @Suppress("DEPRECATION")
                    vibrator?.vibrate(longArrayOf(0, 500, 200, 500, 200, 500), -1)
                }
            }
        } catch (e: Exception) { }

        try {
            val alarmUri: Uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)

            val ringtone = RingtoneManager.getRingtone(applicationContext, alarmUri)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val audioAttributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                ringtone.audioAttributes = audioAttributes
            }
            ringtone.play()

            window.decorView.postDelayed({
                if (ringtone.isPlaying) {
                    ringtone.stop()
                }
            }, 3000L)
        } catch (e: Exception) { }
    }

    private fun initViews() {
        val titleText = findViewById<TextView>(R.id.alarmTitle)
        val dismissButton = findViewById<Button>(R.id.dismissButton)
        val snoozeButton = findViewById<Button>(R.id.snoozeButton)

        val message = intent.getStringExtra(EXTRA_ALARM_MESSAGE) ?: "LAE 强制提醒"
        val id = intent.getStringExtra(EXTRA_ALARM_ID) ?: "test"
        val hour = intent.getIntExtra(EXTRA_ALARM_HOUR, 0)
        val minute = intent.getIntExtra(EXTRA_ALARM_MINUTE, 0)

        titleText.text = message

        val isBedtime = id.startsWith("bedtime")

        val regularLayout = findViewById<View>(R.id.regularOptionsLayout)
        val bedtimeLayout = findViewById<View>(R.id.bedtimeOptionsLayout)

        if (isBedtime) {
            regularLayout.visibility = View.GONE
            bedtimeLayout.visibility = View.VISIBLE
            setupBedtimeViews(id, message, hour, minute)
        } else {
            regularLayout.visibility = View.VISIBLE
            bedtimeLayout.visibility = View.GONE
            dismissButton.setOnClickListener {
                finish()
            }
            snoozeButton.setOnClickListener {
                AlarmScheduler.scheduleOnce(this, 5, id, message, hour, minute)
                finish()
            }
        }
    }

    private fun setupBedtimeViews(id: String, message: String, hour: Int, minute: Int) {
        val tvCountdown = findViewById<TextView>(R.id.bedtimeCountdownText)

        countDownTimer = object : CountDownTimer(60000, 1000) {
            override fun onTick(millisUntilFinished: Long) {
                tvCountdown.text = "${millisUntilFinished / 1000}秒后自动开始"
            }
            override fun onFinish() {
                tvCountdown.text = "正在启动..."
                startBedtimeContextFromNative()
                finish()
            }
        }.start()

        val delays = mapOf(
            R.id.btnDelay5 to 5, R.id.btnDelay10 to 10, R.id.btnDelay20 to 20,
            R.id.btnDelay30 to 30, R.id.btnDelay40 to 40, R.id.btnDelay50 to 50, R.id.btnDelay60 to 60
        )

        for ((btnId, mins) in delays) {
            findViewById<Button>(btnId).setOnClickListener {
                countDownTimer?.cancel()
                val shortId = id.replace(Regex("_[0-9]+$"), "") // keep base id if delayed
                AlarmScheduler.scheduleOnce(this, mins, shortId, message, hour, minute)
                finish()
            }
        }

        findViewById<Button>(R.id.btnDelayCancel).setOnClickListener {
            countDownTimer?.cancel()
            finish()
        }

        findViewById<Button>(R.id.startBedtimeButton).setOnClickListener {
            countDownTimer?.cancel()
            startBedtimeContextFromNative()
            finish()
        }
    }

    private fun startBedtimeContextFromNative() {
        val alarmId = intent.getStringExtra(EXTRA_ALARM_ID) ?: ""
        val bpId = alarmId.replace(Regex("^bedtime_"), "")

        val launchIntent = Intent(this, com.example.lae_reminder.MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra("cmd", "start_bedtime")
            putExtra("blueprint_id", bpId)
        }
        startActivity(launchIntent)
    }

    override fun onDestroy() {
        super.onDestroy()
        countDownTimer?.cancel()
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (e: Exception) { }
        try {
            vibrator?.cancel()
        } catch (e: Exception) { }
    }
}

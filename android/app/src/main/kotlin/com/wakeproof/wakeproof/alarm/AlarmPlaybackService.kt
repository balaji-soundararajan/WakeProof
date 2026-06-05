package com.wakeproof.wakeproof.alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import com.wakeproof.wakeproof.MainActivity
import com.wakeproof.wakeproof.R

class AlarmPlaybackService : Service() {
    private var mediaPlayer: MediaPlayer? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureNotificationChannel()
    }

    override fun onDestroy() {
        mediaPlayer?.stop()
        mediaPlayer?.release()
        mediaPlayer = null
        super.onDestroy()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val alarmId = intent?.getStringExtra("alarmId") ?: "alarm"
        val label = intent?.getStringExtra("label") ?: "WakeProof Alarm"
        val scheduledAt = intent?.getStringExtra("scheduledAt") ?: ""
        val triggeredAt = intent?.getStringExtra("triggeredAt") ?: ""

        val activityIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra("alarmId", alarmId)
            putExtra("label", label)
            putExtra("scheduledAt", scheduledAt)
            putExtra("triggeredAt", triggeredAt)
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            alarmId.hashCode(),
            activityIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        startForeground(notificationId, buildNotification(label, pendingIntent))
        playAlarm()
        return START_STICKY
    }

    private fun buildNotification(label: String, pendingIntent: PendingIntent): Notification {
        return NotificationCompat.Builder(this, notificationChannelId)
            .setContentTitle("WakeProof")
            .setContentText(label)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setOngoing(true)
            .setFullScreenIntent(pendingIntent, true)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val manager = getSystemService(NotificationManager::class.java)
        val channel = NotificationChannel(
            notificationChannelId,
            "WakeProof Alarm",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Alarm playback for WakeProof"
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    private fun playAlarm() {
        if (mediaPlayer != null) {
            return
        }
        val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        mediaPlayer = MediaPlayer().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            isLooping = true
            setDataSource(this@AlarmPlaybackService, alarmUri)
            prepare()
            start()
        }
    }

    companion object {
        private const val notificationChannelId = "wakeproof_alarm_channel"
        private const val notificationId = 1107

        fun start(context: Context, trigger: TriggerPayload) {
            val intent = Intent(context, AlarmPlaybackService::class.java).apply {
                putExtra("alarmId", trigger.alarmId)
                putExtra("label", trigger.label)
                putExtra("scheduledAt", trigger.scheduledAt)
                putExtra("triggeredAt", trigger.triggeredAt)
            }
            context.startForegroundService(intent)
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, AlarmPlaybackService::class.java))
        }
    }
}

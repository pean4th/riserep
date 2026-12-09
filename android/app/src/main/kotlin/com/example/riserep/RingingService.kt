package com.example.riserep

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.PowerManager
import android.util.Log
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import org.json.JSONObject

internal class RingingService : Service() {
    private var player: MediaPlayer? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Stored state is authoritative, including redelivery after process death.
        val alarm = AlarmStorage(this).active()
        if (alarm == null) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        val id = alarm.getLong("id")
        startForeground(NOTIFICATION_ID, notification(id, alarm))
        if (player == null) {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                ?: android.provider.Settings.System.DEFAULT_ALARM_ALERT_URI
            val next = MediaPlayer()
            player = next
            try {
                next.setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build())
                next.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
                next.isLooping = true
                next.setDataSource(this, uri)
                next.setOnPreparedListener { if (player === it) it.start() }
                next.setOnErrorListener { failed, what, extra ->
                    Log.e("RiseRep", "Alarm audio failed: $what/$extra")
                    if (player === failed) player = null
                    failed.release()
                    true
                }
                next.prepareAsync()
            } catch (error: Exception) {
                next.release()
                player = null
                Log.e("RiseRep", "Unable to play alarm audio", error)
            }
        }
        return START_REDELIVER_INTENT
    }

    override fun onDestroy() {
        player?.release()
        player = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun notification(id: Long, alarm: JSONObject): Notification {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "RiseRep alarms",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Ringing alarms and movement reminders"
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    enableVibration(true)
                }
            )
        }
        val openApp = PendingIntent.getActivity(
            this,
            id.hashCode(),
            Intent(this, MainActivity::class.java).apply {
                data = android.net.Uri.parse("riserep://alarm/" + id)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(alarm.optString("label", "RiseRep alarm"))
            .setContentText("Time to rise. Tap to start your movement.")
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setContentIntent(openApp)
            .setFullScreenIntent(openApp, true)
            .build()
    }

    companion object {
        private const val NOTIFICATION_ID = 1401
        const val CHANNEL_ID = "riserep_alarms"
        const val EXTRA_ALARM = "alarm"
    }
}

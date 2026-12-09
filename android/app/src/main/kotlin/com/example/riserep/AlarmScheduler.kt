package com.example.riserep

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.net.Uri
import android.util.Log
import org.json.JSONObject
import java.util.Calendar

internal object AlarmScheduler {
    fun save(context: Context, alarm: JSONObject) {
        if (alarm.optBoolean("enabled")) {
            alarm.put("nextAt", nextOccurrence(alarm, System.currentTimeMillis()))
        }
        val storage = AlarmStorage(context)
        val previous = storage.alarm(alarm.getLong("id"))
        schedule(context, alarm)
        try {
            storage.saveAlarm(alarm)
        } catch (error: Exception) {
            if (previous == null) cancel(context, alarm.getLong("id"))
            else schedule(context, previous)
            throw error
        }
    }

    fun delete(context: Context, id: Number) {
        val alarmId = id.toLong()
        AlarmStorage(context).deleteAlarm(alarmId)
        cancel(context, alarmId)
    }

    fun finish(context: Context, id: Long, count: Int, emergency: Boolean) {
        val next = AlarmStorage(context).finish(id, count, emergency)
        if (next == null) {
            context.stopService(Intent(context, RingingService::class.java))
        } else {
            val intent = Intent(context, RingingService::class.java)
                .putExtra(EXTRA_ALARM_ID, next.getLong("id"))
                .putExtra(RingingService.EXTRA_ALARM, next.toString())
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
            else context.startService(intent)
        }
    }

    fun rescheduleAll(context: Context, refreshLocalTime: Boolean) {
        val storage = AlarmStorage(context)
        val alarms = storage.load().optJSONArray("alarms") ?: return
        val now = System.currentTimeMillis()
        for (index in 0 until alarms.length()) {
            val alarm = alarms.getJSONObject(index)
            if (alarm.optBoolean("enabled")) {
                if ((alarm.optJSONArray("days")?.length() ?: 0) > 0) {
                    alarm.put("nextAt", nextOccurrence(alarm, now))
                } else if (refreshLocalTime) {
                    alarm.put("nextAt", nextOccurrence(alarm, now))
                } else if (alarm.optLong("nextAt") <= now) {
                    alarm.put("enabled", false)
                }
                storage.saveAlarm(alarm)
            }
            schedule(context, alarm)
        }
    }

    fun onAlarmFired(context: Context, id: Long, expectedAt: Long): JSONObject? {
        val storage = AlarmStorage(context)
        val alarm = storage.alarm(id) ?: return null
        if (!alarm.optBoolean("enabled")) return null
        val scheduledAt = alarm.optLong("nextAt")
        // Accept due broadcasts created by the previous app version, which did
        // not include a timestamp. Updated schedules still reject stale events.
        if (expectedAt >= 0 && scheduledAt != expectedAt) return null
        if (expectedAt < 0 && scheduledAt > System.currentTimeMillis()) return null
        val ringing = storage.enqueue(JSONObject(alarm.toString()))
        if ((alarm.optJSONArray("days")?.length() ?: 0) > 0) {
            alarm.put("nextAt", nextOccurrence(alarm, System.currentTimeMillis()))
        } else {
            alarm.put("enabled", false)
        }
        storage.saveAlarm(alarm)
        try {
            schedule(context, alarm)
        } catch (error: Exception) {
            // Failure to schedule tomorrow must not suppress today's alarm.
            Log.e("RiseRep", "Unable to schedule the next alarm", error)
        }
        return ringing
    }

    private fun schedule(context: Context, alarm: JSONObject) {
        val id = alarm.optLong("id")
        if (!alarm.optBoolean("enabled")) {
            cancel(context, id)
            return
        }
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        check(Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms()) {
            "Allow exact alarms in Android settings before enabling this alarm"
        }
        val triggerAt = alarm.optLong("nextAt")
        check(triggerAt > System.currentTimeMillis()) { "Alarm time must be in the future" }
        val operation = alarmPendingIntent(context, id, triggerAt)
        val show = PendingIntent.getActivity(
            context,
            id.hashCode(),
            Intent(context, MainActivity::class.java).apply {
                data = Uri.parse("riserep://alarm/" + id)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        manager.setAlarmClock(AlarmManager.AlarmClockInfo(triggerAt, show), operation)
    }

    private fun cancel(context: Context, id: Long) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        manager.cancel(alarmPendingIntent(context, id))
    }

    private fun alarmPendingIntent(context: Context, id: Long, triggerAt: Long = -1L): PendingIntent =
        PendingIntent.getBroadcast(
            context,
            id.hashCode(),
            Intent(context, AlarmReceiver::class.java)
                .setData(Uri.parse("riserep://alarm/" + id))
                .putExtra(EXTRA_ALARM_ID, id)
                .putExtra(EXTRA_TRIGGER_AT, triggerAt),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    private fun nextOccurrence(alarm: JSONObject, now: Long): Long {
        val days = alarm.optJSONArray("days")
        val hour = alarm.optInt("hour")
        val minute = alarm.optInt("minute")
        for (offset in 0..7) {
            val candidate = Calendar.getInstance().apply {
                timeInMillis = now
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
            }
            val isoWeekday = (candidate.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
            val selected = days == null || days.length() == 0 ||
                (0 until days.length()).any { days.optInt(it) == isoWeekday }
            if (selected && candidate.timeInMillis > now) return candidate.timeInMillis
        }
        error("No next alarm time")
    }

    const val EXTRA_TRIGGER_AT = "trigger_at"
    const val EXTRA_ALARM_ID = "alarm_id"
}

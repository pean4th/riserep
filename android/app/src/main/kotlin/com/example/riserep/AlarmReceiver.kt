package com.example.riserep

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

internal class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getLongExtra(AlarmScheduler.EXTRA_ALARM_ID, -1L)
        val alarm = AlarmScheduler.onAlarmFired(context, id, intent.getLongExtra(AlarmScheduler.EXTRA_TRIGGER_AT, -1L)) ?: return
        val service = Intent(context, RingingService::class.java)
            .putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarm.getLong("id"))
            .putExtra(RingingService.EXTRA_ALARM, alarm.toString())
        if (android.os.Build.VERSION.SDK_INT >= 26) {
            context.startForegroundService(service)
        } else {
            context.startService(service)
        }
    }

}

internal class AlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_TIME_CHANGED ||
            intent.action == Intent.ACTION_TIMEZONE_CHANGED
        ) {
            AlarmScheduler.rescheduleAll(
                context,
                intent.action == Intent.ACTION_TIME_CHANGED ||
                    intent.action == Intent.ACTION_TIMEZONE_CHANGED
            )
        }
    }
}

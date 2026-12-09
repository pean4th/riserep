package com.example.riserep

import android.app.Activity
import android.app.ActivityManager
import android.app.KeyguardManager
import android.content.Context
import android.os.Bundle
import android.util.Log
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

/** Alarm-only screen pinning; Android retains its user-controlled unpin escape. */
class AlarmFocusController(private val activity: Activity) {
    private var requestedAlarmId: Long? = null
    private var startedHere = false
    private var immersive = false
    private var originalBarsBehavior: Int? = null

    fun restore(state: Bundle?) {
        if (state?.containsKey(REQUESTED_ID) == true) {
            requestedAlarmId = state.getLong(REQUESTED_ID)
        }
        startedHere = state?.getBoolean(STARTED_HERE) ?: false
    }

    fun save(state: Bundle) {
        requestedAlarmId?.let { state.putLong(REQUESTED_ID, it) }
        state.putBoolean(STARTED_HERE, startedHere)
    }

    fun update(requestAgain: Boolean = false): String {
        val alarm = AlarmStorage(activity).active()
        if (alarm == null) {
            release()
            return "inactive"
        }
        if (!activity.hasWindowFocus()) return "waiting"
        val keyguard = activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (keyguard.isKeyguardLocked) return "unlockRequired"

        val bars = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
        if (!immersive) originalBarsBehavior = bars.systemBarsBehavior
        bars.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        bars.hide(WindowInsetsCompat.Type.systemBars())
        immersive = true

        val manager = activity.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        if (manager.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE) {
            return if (manager.lockTaskModeState == ActivityManager.LOCK_TASK_MODE_PINNED)
                "pinned" else "managed"
        }
        val id = alarm.getLong("id")
        if (!requestAgain && requestedAlarmId == id) return "available"
        // Mark before launching the system confirmation; focus callbacks must
        // not repeatedly prompt after cancellation or Android's unpin gesture.
        requestedAlarmId = id
        return try {
            activity.startLockTask()
            startedHere = true
            "requested"
        } catch (error: RuntimeException) {
            Log.w("RiseRep", "Screen pinning unavailable", error)
            "unavailable"
        }
    }

    private fun release() {
        val manager = activity.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        if (startedHere && manager.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE) {
            try {
                activity.stopLockTask()
                startedHere = false
            } catch (error: RuntimeException) {
                Log.w("RiseRep", "Unable to stop screen pinning", error)
            }
        } else {
            startedHere = false
        }
        requestedAlarmId = null
        if (immersive) {
            val bars = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
            originalBarsBehavior?.let { bars.systemBarsBehavior = it }
            bars.show(WindowInsetsCompat.Type.systemBars())
            immersive = false
            originalBarsBehavior = null
        }
    }

    companion object {
        private const val REQUESTED_ID = "riserep.focus.requestedAlarmId"
        private const val STARTED_HERE = "riserep.focus.startedHere"
    }
}

package com.example.riserep

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

internal class AlarmStorage(context: Context) {
    private val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)

    fun load(): JSONObject = preferences.getString(STATE_KEY, null)?.let(::JSONObject)
        ?: JSONObject().put("alarms", JSONArray()).put("history", JSONArray())

    fun active(): JSONObject? = preferences.getString(ACTIVE_KEY, null)?.let(::JSONObject)

    private fun pending(): JSONArray =
        preferences.getString(PENDING_KEY, null)?.let(::JSONArray) ?: JSONArray()

    fun isRinging(id: Long): Boolean = active()?.optLong("id") == id ||
        pending().let { queue -> (0 until queue.length()).any {
            queue.getJSONObject(it).optLong("id") == id
        } }

    // Keep the current verification session; later alarms wait in firing order.
    fun enqueue(alarm: JSONObject): JSONObject {
        val current = active()
        if (isRinging(alarm.getLong("id"))) return current!!
        val queue = pending()
        val editor = preferences.edit()
        if (current == null) {
            editor.putString(ACTIVE_KEY, alarm.toString())
        } else {
            queue.put(alarm)
            editor.putString(PENDING_KEY, queue.toString())
        }
        check(editor.commit()) { "Unable to save ringing alarm" }
        return current ?: alarm
    }

    // History, dismissal and promotion of the next alarm are committed together.
    // A retry cannot record the same dismissal twice or dismiss another alarm.
    fun finish(id: Long, count: Int, emergency: Boolean): JSONObject? {
        val current = active() ?: error("This alarm is no longer active")
        check(current.getLong("id") == id) { "Another alarm is active" }
        val target = current.getInt("target")
        check(count >= 0 && (emergency || count >= target)) {
            "Complete the exercise target before dismissing the alarm"
        }
        val record = JSONObject()
            .put("id", UUID.randomUUID().toString())
            .put("exercise", current.getString("exercise"))
            .put("count", count)
            .put("target", target)
            .put("at", System.currentTimeMillis())
            .put("outcome", if (emergency) "emergency" else "completed")
        val state = load()
        prependHistory(state, record)
        val queue = pending()
        val next = if (queue.length() > 0) queue.getJSONObject(0) else null
        val remaining = JSONArray()
        for (index in 1 until queue.length()) remaining.put(queue.getJSONObject(index))
        val editor = preferences.edit()
            .putString(STATE_KEY, state.toString())
            .putString(PENDING_KEY, remaining.toString())
        if (next == null) editor.remove(ACTIVE_KEY)
        else editor.putString(ACTIVE_KEY, next.toString())
        check(editor.commit()) { "Unable to save alarm completion" }
        return next
    }

    fun saveAlarm(alarm: JSONObject) {
        val state = load()
        val alarms = state.optJSONArray("alarms") ?: JSONArray()
        val updated = JSONArray()
        for (index in 0 until alarms.length()) {
            val current = alarms.getJSONObject(index)
            if (current.optLong("id") != alarm.optLong("id")) updated.put(current)
        }
        updated.put(alarm)
        state.put("alarms", updated)
        save(state)
    }

    fun alarm(id: Long): JSONObject? {
        val alarms = load().optJSONArray("alarms") ?: return null
        for (index in 0 until alarms.length()) {
            val alarm = alarms.getJSONObject(index)
            if (alarm.optLong("id") == id) return alarm
        }
        return null
    }

    fun deleteAlarm(id: Long) {
        check(!isRinging(id)) { "Dismiss this ringing alarm before deleting it" }
        val state = load()
        val alarms = state.optJSONArray("alarms") ?: JSONArray()
        val updated = JSONArray()
        for (index in 0 until alarms.length()) {
            val alarm = alarms.getJSONObject(index)
            if (alarm.optLong("id") != id) updated.put(alarm)
        }
        state.put("alarms", updated)
        save(state)
    }

    fun addPractice(record: JSONObject) {
        val state = load()
        prependHistory(state, record)
        save(state)
    }

    private fun prependHistory(state: JSONObject, record: JSONObject) {
        val history = JSONArray().put(record)
        val existing = state.optJSONArray("history") ?: JSONArray()
        for (index in 0 until existing.length()) {
            if (history.length() >= 200) break
            val previous = existing.getJSONObject(index)
            if (previous.optString("id") != record.optString("id")) history.put(previous)
        }
        state.put("history", history)
    }

    private fun save(state: JSONObject) {
        check(preferences.edit().putString(STATE_KEY, state.toString()).commit()) {
            "Unable to save alarm state"
        }
    }

    companion object {
        const val PREFERENCES = "riserep"
        const val STATE_KEY = "state"
        const val ACTIVE_KEY = "active_alarm"
        const val PENDING_KEY = "pending_alarms"
    }
}

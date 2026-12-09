package com.example.riserep

import android.content.Context
import org.json.JSONObject

private fun alarm(id: Long, target: Int = 5) = JSONObject()
    .put("id", id).put("exercise", "push_ups").put("target", target)
    .put("enabled", true).put("nextAt", 9999999999999L)

private fun mustFail(action: () -> Unit) {
    var failed = false
    try { action() } catch (_: IllegalStateException) { failed = true }
    check(failed) { "Expected rejection" }
}

fun main() {
    var passed = 0
    fun test(name: String, action: () -> Unit) {
        action()
        passed++
        println("PASS: " + name)
    }
    test("overlapping alarms retain first active session and promote in order") {
        val storage = AlarmStorage(Context())
        storage.enqueue(alarm(1))
        check(storage.enqueue(alarm(2)).getLong("id") == 1L)
        storage.enqueue(alarm(3))
        check(storage.finish(1, 5, false)?.getLong("id") == 2L)
        check(storage.finish(2, 5, false)?.getLong("id") == 3L)
        check(storage.finish(3, 5, false) == null)
        check(storage.active() == null)
    }
    test("wrong ID cannot dismiss current alarm or write history") {
        val storage = AlarmStorage(Context())
        storage.enqueue(alarm(1))
        mustFail { storage.finish(2, 5, false) }
        check(storage.active()!!.getLong("id") == 1L)
        check(storage.load().getJSONArray("history").length() == 0)
    }
    test("below-target completion is rejected") {
        val storage = AlarmStorage(Context())
        storage.enqueue(alarm(1))
        mustFail { storage.finish(1, 4, false) }
        check(storage.active() != null)
    }
    test("emergency dismissal records partial progress and target") {
        val storage = AlarmStorage(Context())
        storage.enqueue(alarm(1, 8))
        storage.finish(1, 2, true)
        val record = storage.load().getJSONArray("history").getJSONObject(0)
        check(record.getString("outcome") == "emergency")
        check(record.getInt("count") == 2 && record.getInt("target") == 8)
        check(record.getString("exercise") == "push_ups")
    }
    test("completion records outcome and a second dismissal cannot duplicate it") {
        val storage = AlarmStorage(Context())
        storage.enqueue(alarm(1))
        storage.finish(1, 5, false)
        mustFail { storage.finish(1, 5, false) }
        val history = storage.load().getJSONArray("history")
        check(history.length() == 1)
        check(history.getJSONObject(0).getString("outcome") == "completed")
    }
    test("duplicate firing does not duplicate queue entries") {
        val storage = AlarmStorage(Context())
        storage.enqueue(alarm(1))
        storage.enqueue(alarm(2))
        storage.enqueue(alarm(2))
        storage.enqueue(alarm(1))
        storage.finish(1, 5, false)
        check(storage.finish(2, 5, false) == null)
    }
    test("queue survives new storage instances") {
        val context = Context()
        AlarmStorage(context).enqueue(alarm(1))
        AlarmStorage(context).enqueue(alarm(2))
        check(AlarmStorage(context).finish(1, 5, false)?.getLong("id") == 2L)
    }
    test("active or queued alarm cannot be deleted") {
        val storage = AlarmStorage(Context())
        storage.saveAlarm(alarm(1))
        storage.saveAlarm(alarm(2))
        storage.enqueue(alarm(1))
        storage.enqueue(alarm(2))
        mustFail { storage.deleteAlarm(1) }
        mustFail { storage.deleteAlarm(2) }
        check(storage.alarm(1) != null && storage.alarm(2) != null)
    }
    test("failed persistence retains active alarm, queue and history") {
        val context = Context()
        val storage = AlarmStorage(context)
        storage.enqueue(alarm(1))
        storage.enqueue(alarm(2))
        context.preferences.failCommit = true
        mustFail { storage.finish(1, 5, false) }
        check(storage.active()!!.getLong("id") == 1L)
        check(storage.load().getJSONArray("history").length() == 0)
        context.preferences.failCommit = false
        check(storage.finish(1, 5, false)?.getLong("id") == 2L)
    }
    test("retrying a saved practice session does not duplicate history") {
        val storage = AlarmStorage(Context())
        val record = JSONObject().put("id", "practice-1")
        storage.addPractice(record)
        storage.addPractice(record)
        check(storage.load().getJSONArray("history").length() == 1)
    }
    test("history remains bounded and newest first") {
        val storage = AlarmStorage(Context())
        repeat(205) { storage.addPractice(JSONObject().put("id", it)) }
        val history = storage.load().getJSONArray("history")
        check(history.length() == 200)
        check(history.getJSONObject(0).getInt("id") == 204)
    }
    println("All " + passed + " native storage checks passed.")
}

package com.example.riserep

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val alarmFocus by lazy { AlarmFocusController(this) }
    private var permissionResult: MethodChannel.Result? = null
    private var originalScreenBrightness: Float? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        alarmFocus.restore(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
    }

    private fun syncAlarmFocus(requestAgain: Boolean = false): String = try {
        alarmFocus.update(requestAgain)
    } catch (error: RuntimeException) {
        // A device-specific pinning failure must not undo a saved completion.
        Log.w("RiseRep", "Unable to update alarm focus", error)
        "unavailable"
    }

    override fun onResume() {
        super.onResume()
        window.decorView.post { syncAlarmFocus() }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) window.decorView.post { syncAlarmFocus() }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        alarmFocus.save(outState)
        super.onSaveInstanceState(outState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "permissions" -> result.success(permissionState())
                        "requestPermission" -> requestPermission(call.arguments as String, result)
                        "loadState" -> result.success(AlarmStorage(this).load().toString())
                        "saveAlarm" -> {
                            val alarm = JSONObject(call.arguments as Map<*, *>)
                            AlarmScheduler.save(this, alarm)
                            result.success(null)
                        }
                        "deleteAlarm" -> {
                            AlarmScheduler.delete(this, call.arguments as Number)
                            result.success(null)
                        }
                        "activeAlarm" -> {
                            syncAlarmFocus()
                            result.success(AlarmStorage(this).active()?.toMap())
                        }
                        "pinActiveAlarm" -> result.success(syncAlarmFocus(requestAgain = true))
                        "finishAlarm" -> {
                            val arguments = call.arguments as Map<*, *>
                            AlarmScheduler.finish(
                                this,
                                (arguments["id"] as Number).toLong(),
                                (arguments["count"] as Number).toInt(),
                                arguments["emergency"] as Boolean
                            )
                            syncAlarmFocus()
                            result.success(null)
                        }
                        "addPractice" -> {
                            AlarmStorage(this).addPractice(JSONObject(call.arguments as Map<*, *>))
                            result.success(null)
                        }
                        "verificationDisplay" -> {
                            if (call.arguments as Boolean) {
                                if (originalScreenBrightness == null) {
                                    originalScreenBrightness =
                                        window.attributes.screenBrightness
                                }
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                window.attributes = window.attributes.apply {
                                    screenBrightness = 1f
                                }
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                originalScreenBrightness?.let { brightness ->
                                    window.attributes = window.attributes.apply {
                                        screenBrightness = brightness
                                    }
                                }
                                originalScreenBrightness = null
                            }
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("ALARM_ERROR", error.message ?: "Unable to update alarms", null)
                }
            }
    }

    private fun permissionState(): Map<String, Boolean> {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val notificationsAllowed =
            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                .areNotificationsEnabled() && (Build.VERSION.SDK_INT < 33 ||
                ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED)
        val cameraAllowed =
            ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) ==
                PackageManager.PERMISSION_GRANTED
        val fullScreenAllowed =
            Build.VERSION.SDK_INT < 34 ||
                (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .canUseFullScreenIntent()
        return mapOf(
            "exact" to (Build.VERSION.SDK_INT < 31 || alarmManager.canScheduleExactAlarms()),
            "notifications" to notificationsAllowed,
            "camera" to cameraAllowed,
            "fullScreen" to fullScreenAllowed
        )
    }

    private fun requestPermission(permission: String, result: MethodChannel.Result) {
        when (permission) {
            "runtime" -> {
                val requested = mutableListOf<String>()
                if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) !=
                    PackageManager.PERMISSION_GRANTED
                ) {
                    requested.add(Manifest.permission.CAMERA)
                }
                if (Build.VERSION.SDK_INT >= 33 &&
                    ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.POST_NOTIFICATIONS
                    ) != PackageManager.PERMISSION_GRANTED
                ) {
                    requested.add(Manifest.permission.POST_NOTIFICATIONS)
                }
                requestRuntimePermissions(requested.toTypedArray(), result)
            }
            "exact" -> {
                if (Build.VERSION.SDK_INT >= 31) {
                    startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                        data = android.net.Uri.parse("package:$packageName")
                    })
                }
                result.success(null)
            }
            "notifications" -> requestRuntimePermission(
                Manifest.permission.POST_NOTIFICATIONS,
                if (Build.VERSION.SDK_INT >= 33) 33 else Int.MAX_VALUE,
                result
            )
            "camera" -> requestRuntimePermission(Manifest.permission.CAMERA, 23, result)
            "fullScreen" -> {
                if (Build.VERSION.SDK_INT >= 34 &&
                    !(getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).canUseFullScreenIntent()
                ) {
                    startActivity(Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                        data = android.net.Uri.parse("package:$packageName")
                    })
                }
                result.success(null)
            }
            else -> result.error("INVALID_PERMISSION", "Unknown alarm permission: $permission", null)
        }
    }

    private fun requestRuntimePermission(
        permission: String,
        requiredSdk: Int,
        result: MethodChannel.Result
    ) {
        if (Build.VERSION.SDK_INT < requiredSdk ||
            ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(null)
            return
        }
        requestRuntimePermissions(arrayOf(permission), result)
    }

    private fun requestRuntimePermissions(
        requested: Array<String>,
        result: MethodChannel.Result
    ) {
        if (requested.isEmpty()) {
            result.success(null)
        } else if (permissionResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "A permission request is already active", null)
        } else {
            permissionResult = result
            requestPermissions(requested, NOTIFICATION_REQUEST)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_REQUEST) {
            permissionResult?.success(permissionState())
            permissionResult = null
        }
    }

    private fun JSONObject.toMap(): Map<String, Any?> =
        keys().asSequence().associateWith { key -> get(key).toPlatformValue() }

    private fun Any?.toPlatformValue(): Any? = when (this) {
        is JSONObject -> toMap()
        is JSONArray -> (0 until length()).map { get(it).toPlatformValue() }
        JSONObject.NULL -> null
        else -> this
    }

    companion object {
        private const val CHANNEL = "riserep/alarms"
        private const val NOTIFICATION_REQUEST = 4102
    }
}

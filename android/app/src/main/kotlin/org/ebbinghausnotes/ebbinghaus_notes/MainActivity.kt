package org.ebbinghausnotes.ebbinghaus_notes

import android.Manifest
import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val appLock by lazy { AppLock(this) }

    override fun onStart() {
        super.onStart()
        appLock.foreground()
    }

    override fun onStop() {
        appLock.background()
        super.onStop()
    }

    private lateinit var widgets: WidgetBridge
    private lateinit var exchange: ExchangeBridge
    private lateinit var reminders: MethodChannel
    private var listening = false
    private var permissionReply: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        widgets = WidgetBridge(this, messenger)
        AiVault.register(this, messenger)
        appLock.register(messenger)
        MethodChannel(messenger, "ebbinghaus/version").setMethodCallHandler { call, reply ->
            if (call.method == "installed") reply.success(packageManager.getPackageInfo(packageName, 0).versionName)
            else reply.notImplemented()
        }
        exchange = ExchangeBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        exchange.accept(intent)
        FocusClock.register(this, flutterEngine.dartExecutor.binaryMessenger)
        reminders = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ebbinghaus/reminders")
        reminders.setMethodCallHandler { call, reply ->
            when (call.method) {
                "permission" -> reply.success(allowed())
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT < 33 || allowed()) reply.success(allowed())
                    else if (permissionReply != null) reply.success(false)
                    else {
                        permissionReply = reply
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 607)
                    }
                }
                "replace" -> try {
                    ReminderSchedule(this).replace(JSONObject(call.arguments as Map<*, *>))
                    reply.success(null)
                } catch (e: Exception) {
                    reply.error("reminder_schedule", e.javaClass.simpleName, null)
                }
                "listen" -> {
                    listening = true
                    reply.success(takeTap(intent))
                }
                else -> reply.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (::exchange.isInitialized && exchange.result(requestCode, resultCode, data)) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        appLock.close()
        if (::exchange.isInitialized) exchange.close()
        super.onDestroy()
    }

    private fun allowed() = getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    override fun onRequestPermissionsResult(code: Int, permissions: Array<String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 607) {
            permissionReply?.success(allowed())
            permissionReply = null
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (::widgets.isInitialized) widgets.accept(intent)
        if (::exchange.isInitialized) exchange.accept(intent)
        if (listening) takeTap(intent)?.let { reminders.invokeMethod("tap", it) }
    }

    private fun takeTap(intent: Intent?): Map<String, String>? {
        if (intent?.action != ReminderSchedule.OPEN || intent.getStringExtra("kind") !in
            setOf("due", "daily", "overdue", "archive", "focus", "task")) return null
        intent.action = null
        return listOf("kind", "vaultId", "taskId").mapNotNull { key ->
            intent.getStringExtra(key)?.let { key to it }
        }.toMap()
    }
}


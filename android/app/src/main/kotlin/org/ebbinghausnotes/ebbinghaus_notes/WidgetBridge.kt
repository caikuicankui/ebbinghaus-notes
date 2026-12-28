package org.ebbinghausnotes.ebbinghaus_notes

import android.app.Activity
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private const val OPEN = "org.ebbinghausnotes.OPEN_WIDGET"
private fun prefs(context: Context) = context.getSharedPreferences("study_widgets", Context.MODE_PRIVATE)
private fun component(context: Context, review: Boolean) =
    ComponentName(context, if (review) ReviewWidget::class.java else ProgressWidget::class.java)

private fun update(context: Context, review: Boolean) {
    val manager = AppWidgetManager.getInstance(context)
    val ids = manager.getAppWidgetIds(component(context, review))
    if (ids.isEmpty()) return
    val cache = prefs(context).getString("days", null)
    val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
    var remaining = 0L
    var dueToday = 0L
    var completed = 0L
    val valid = runCatching {
        val days = JSONArray(requireNotNull(cache))
        for (i in 0 until days.length()) {
            val row = days.getJSONObject(i)
            val day = row.getString("day")
            if (day > today) break
            remaining += row.getLong("pending")
            if (day == today) {
                dueToday = row.getLong("pending")
                completed = row.getLong("done")
            }
        }
    }.isSuccess
    val view = RemoteViews(context.packageName, R.layout.study_widget)
    view.setTextViewText(R.id.widget_title, context.getString(if (review) R.string.widget_review else R.string.widget_progress))
    view.setTextViewText(R.id.widget_value, if (!valid) context.getString(R.string.widget_refresh)
        else if (review) remaining.toString() else "$completed / ${completed + dueToday}")
    val launch = Intent(context, MainActivity::class.java).setAction(OPEN)
        .putExtra("target", if (review) "review" else "home")
        .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
    view.setOnClickPendingIntent(R.id.widget_root, PendingIntent.getActivity(context, if (review) 810 else 811,
        launch, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
    manager.updateAppWidget(ids, view)
}

open class StudyWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        update(context, this is ReviewWidget)
    }
}
class ReviewWidget : StudyWidget()
class ProgressWidget : StudyWidget()

class WidgetBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "ebbinghaus/widgets")
    private var listening = false

    init {
        channel.setMethodCallHandler { call, reply ->
            try {
                when (call.method) {
                    "sync" -> {
                        val rows = call.arguments as List<*>
                        prefs(activity).edit().putString("days", JSONArray(rows).toString()).apply()
                        update(activity, true)
                        update(activity, false)
                        reply.success(null)
                    }
                    "listen" -> {
                        listening = true
                        reply.success(take(activity.intent))
                    }
                    "pin" -> {
                        val manager = AppWidgetManager.getInstance(activity)
                        reply.success(Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported &&
                            manager.requestPinAppWidget(component(activity, call.arguments == "review"), Bundle(), null))
                    }
                    else -> reply.notImplemented()
                }
            } catch (error: Exception) {
                reply.error("widget", error.javaClass.simpleName, null)
            }
        }
    }
    private fun take(intent: Intent?): String? {
        if (intent?.action != OPEN) return null
        intent.action = null
        return intent.getStringExtra("target")?.takeIf { it == "review" || it == "home" }
    }
    fun accept(intent: Intent) {
        if (listening) take(intent)?.let { channel.invokeMethod("tap", it) }
    }
}

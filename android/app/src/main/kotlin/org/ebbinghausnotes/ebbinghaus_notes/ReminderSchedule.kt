package org.ebbinghausnotes.ebbinghaus_notes

import android.app.*
import android.content.*
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val schedule = ReminderSchedule(context)
        if (intent.action == ReminderSchedule.FIRE) schedule.fire() else schedule.restore()
    }
}

internal class ReminderSchedule(private val ctx: Context) {
    companion object {
        const val OPEN = "org.ebbinghausnotes.REMINDER_OPEN"
        const val FIRE = "org.ebbinghausnotes.REMINDER_FIRE"
    }
    private val prefs = ctx.getSharedPreferences("local_reminders", Context.MODE_PRIVATE)
    private val manager = ctx.getSystemService(NotificationManager::class.java)
    private val alarms = ctx.getSystemService(AlarmManager::class.java)
    private val tick = PendingIntent.getBroadcast(ctx, 0,
        Intent(ctx, ReminderReceiver::class.java).setAction(FIRE),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    private fun load() = JSONObject(prefs.getString("config", "{}")!!)
    private fun rows(config: JSONObject): List<JSONObject> {
        val array = config.optJSONArray("alarms") ?: JSONArray()
        return (0 until array.length()).map { array.getJSONObject(it) }
    }

    fun replace(config: JSONObject) {
        val old = rows(load()).associateBy { it.getString("id") }
        val current = rows(config)
        val ids = current.map { it.getString("id") }.toSet()
        (old.keys - ids).forEach { manager.cancel(it, 1) }
        for (row in current) {
            val previous = old[row.getString("id")] ?: continue
            if (previous.has("delivered")) row.put("delivered", previous.getString("delivered"))
        }
        rebuild(config)
    }

    fun restore() = rebuild(load())

    private fun wall(row: JSONObject): Calendar {
        val w = row.getJSONArray("wall")
        return Calendar.getInstance().apply {
            clear()
            set(w.getInt(0), w.getInt(1)-1, w.getInt(2), w.getInt(3), w.getInt(4), w.getInt(5))
        }
    }

    private fun occurrence(row: JSONObject, cal: Calendar): String =
        if (row.getString("kind") == "focus") row.getLong("instant").toString()
        else listOf(Calendar.YEAR, Calendar.DAY_OF_YEAR, Calendar.HOUR_OF_DAY, Calendar.MINUTE,
            Calendar.SECOND).joinToString("/") { cal.get(it).toString() }

    private fun rebuild(config: JSONObject) {
        val now = System.currentTimeMillis()
        val today = Calendar.getInstance().apply { timeInMillis = now }
        var earliest = Long.MAX_VALUE
        for (row in rows(config)) {
            val candidate = wall(row)
            if (row.getString("kind") == "focus") candidate.timeInMillis = row.getLong("instant")
            if (row.optBoolean("daily")) {
                if (candidate.before(today)) {
                    candidate.set(Calendar.YEAR, today.get(Calendar.YEAR))
                    candidate.set(Calendar.DAY_OF_YEAR, today.get(Calendar.DAY_OF_YEAR))
                }
                if (candidate.timeInMillis <= now || row.optString("delivered") == occurrence(row,candidate))
                    candidate.add(Calendar.DATE, 1)
            }
            row.remove("next")
            if (candidate.timeInMillis > now && occurrence(row,candidate) != row.optString("delivered")) {
                row.put("next",candidate.timeInMillis)
                earliest = minOf(earliest,candidate.timeInMillis)
            }
        }
        prefs.edit().putString("config",config.toString()).apply()
        if (earliest == Long.MAX_VALUE) alarms.cancel(tick)
        else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, earliest, tick)
    }

    fun fire() {
        val config = load()
        val now = Calendar.getInstance()
        val minute = now.get(Calendar.HOUR_OF_DAY)*60 + now.get(Calendar.MINUTE)
        val start = config.optInt("quietStart",-1)
        val end = config.optInt("quietEnd",-1)
        val quiet = start >= 0 && end >= 0 && (if (start <= end) minute in start until end
            else minute >= start || minute < end)
        for (row in rows(config)) {
            val next = row.optLong("next",Long.MAX_VALUE)
            if (next > now.timeInMillis) continue
            val due = Calendar.getInstance().apply { timeInMillis = next }
            row.put("delivered",occurrence(row,due))
            if (!quiet && manager.areNotificationsEnabled()) post(row,config)
        }
        rebuild(config)
    }

    @Suppress("DEPRECATION")
    private fun post(row: JSONObject, config: JSONObject) {
        val sound = config.optBoolean("sound",true)
        val vibrate = config.optBoolean("vibrate",true)
        val channelId = "study_s" + (if(sound) 1 else 0) + "v" + (if(vibrate) 1 else 0)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            val channel = NotificationChannel(channelId, ctx.getString(R.string.reminder_channel),
                NotificationManager.IMPORTANCE_DEFAULT)
            channel.enableVibration(vibrate)
            channel.setSound(if(sound) Settings.System.DEFAULT_NOTIFICATION_URI else null,
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build())
            channel.lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            manager.createNotificationChannel(channel)
            Notification.Builder(ctx, channelId)
        } else Notification.Builder(ctx).setDefaults(
            (if(sound) Notification.DEFAULT_SOUND else 0) or (if(vibrate) Notification.DEFAULT_VIBRATE else 0))
        val id = row.getString("id")
        val open = Intent(ctx, MainActivity::class.java).setAction(OPEN)
            .setData(Uri.Builder().scheme("reminder").authority("local").appendPath(id).build())
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        for (key in listOf("kind","vaultId","taskId")) if (!row.isNull(key)) open.putExtra(key,row.getString(key))
        val notification = builder.setSmallIcon(R.drawable.ic_reminder)
            .setContentTitle(row.getString("title")).setContentText(row.getString("body"))
            .setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(PendingIntent.getActivity(ctx,0,open,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)).build()
        try { manager.notify(id,1,notification) } catch (_: SecurityException) {
            // 授权可能在检查和投递之间撤回，复习队列仍由数据库保存。
        }
    }
}

package io.github.ghostkrampus.gecko_bible

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject
import java.util.Calendar

/**
 * The optional daily reminder. Nothing is scheduled until the reader turns it
 * on. It says what the widgets would: the plan's next reading, or else the
 * verse of the day.
 */
object Reminder {
    private const val STORE = "gecko_reminder"
    private const val KEY = "minutes"
    private const val CHANNEL = "reading"
    private const val DUE = "io.github.ghostkrampus.gecko_bible.REMINDER_DUE"

    /** [minutes] after midnight, or null to turn it off. */
    fun set(context: Context, minutes: Int?) {
        val edit = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
        if (minutes == null) edit.remove(KEY) else edit.putInt(KEY, minutes)
        edit.apply()
        schedule(context)
    }

    private fun saved(context: Context): Int =
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE).getInt(KEY, -1)

    /** Sets, moves or cancels the alarm to match what is saved. */
    fun schedule(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val operation = PendingIntent.getBroadcast(
            context,
            1,
            Intent(context, ReminderReceiver::class.java).setAction(DUE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val minutes = saved(context)
        if (minutes < 0) {
            alarms.cancel(operation)
            return
        }
        val next = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }
        // Not to the exact minute, which would need a further permission.
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, operation)
    }

    fun onBroadcast(context: Context, intent: Intent) {
        if (intent.action == DUE && saved(context) >= 0) show(context)
        // Restarts, app updates and clock changes drop or misplace the alarm.
        schedule(context)
    }

    private fun show(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    context.getString(R.string.reminder_name),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            )
        }

        val content = Widgets.content(context)
        val plan = content?.optJSONObject("plan")?.takeIf { it.has("book") }
        val verses = content?.optJSONArray("verses")
        val verse: JSONObject? = if (verses == null || verses.length() == 0) {
            null
        } else {
            verses.optJSONObject((Widgets.today() % verses.length()).toInt())
        }
        val title: String
        val text: String
        val target = plan ?: verse
        if (plan != null) {
            title = context.getString(R.string.reminder_reading, plan.optString("readings"))
            text = "${plan.optString("title")}  ·  ${plan.optString("detail")}"
        } else if (verse != null) {
            title = context.getString(R.string.reminder_verse, verse.optString("ref"))
            text = verse.optString("text")
        } else {
            title = context.getString(R.string.reminder_name)
            text = context.getString(R.string.reminder_open)
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder
            .setSmallIcon(R.drawable.ic_reminder)
            .setColor(0xFF2B4A9B.toInt())
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setContentIntent(Widgets.appIntent(context, 10, if (target == null) "today" else "passage", target))
            .setAutoCancel(true)
        manager.notify(1, builder.build())
    }
}

/** Hears the alarm, and the events that call for setting it again. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Reminder.onBroadcast(context, intent)
}

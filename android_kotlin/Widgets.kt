package io.github.ghostkrampus.gecko_bible

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone

/** Shared by the three home screen widgets. */
abstract class GeckoWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Widgets.REFRESH, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED ->
                Widgets.refresh(context)
            else -> super.onReceive(context, intent)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        Widgets.refresh(context)

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = Widgets.refresh(context)
}

class VerseWidget : GeckoWidget()

class ContinueWidget : GeckoWidget()

class PlanWidget : GeckoWidget()

/**
 * The widgets only show what the app last handed over (see
 * lib/home_widgets/home_widgets.dart); they never read the Bible database.
 * Their layouts and colours are written by tool/make_widgets.py.
 */
object Widgets {
    const val EXTRA_OPEN = "gecko.open"
    const val EXTRA_BOOK = "gecko.book"
    const val EXTRA_CHAPTER = "gecko.chapter"
    const val EXTRA_VERSE = "gecko.verse"
    const val REFRESH = "io.github.ghostkrampus.gecko_bible.REFRESH_WIDGETS"

    private const val STORE = "gecko_widgets"
    private const val KEY = "content"

    private enum class Kind(val provider: Class<out GeckoWidget>) {
        VERSE(VerseWidget::class.java),
        RESUME(ContinueWidget::class.java),
        PLAN(PlanWidget::class.java),
    }

    fun save(context: Context, content: String) {
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit().putString(KEY, content).apply()
        refresh(context)
    }

    /** What the app last handed over, or null before it ever has. */
    fun content(context: Context): JSONObject? {
        val stored = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).getString(KEY, null)
        return stored?.let { runCatching { JSONObject(it) }.getOrNull() }
    }

    fun refresh(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        val content = content(context)
        for (kind in Kind.values()) {
            val ids = manager.getAppWidgetIds(ComponentName(context, kind.provider))
            for (id in ids) {
                // The height in portrait, in dp; zero until the launcher says.
                val height = manager.getAppWidgetOptions(id)
                    .getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
                manager.updateAppWidget(id, draw(context, kind, content, if (height > 0) height else 150))
            }
            if (kind == Kind.VERSE && ids.isNotEmpty()) refreshAtMidnight(context)
        }
    }

    private fun draw(context: Context, kind: Kind, content: JSONObject?, height: Int): RemoteViews {
        val theme = content?.optString("theme") ?: "dark"
        val views = RemoteViews(context.packageName, layout(kind, theme))
        val scale = context.resources.configuration.fontScale

        // How many lines fit under [taken] dp of other things.
        fun lines(taken: Int, line: Int) = ((height - taken * scale) / (line * scale)).toInt()

        var open = "today"
        var target: JSONObject? = null
        when (kind) {
            Kind.VERSE -> {
                val list = content?.optJSONArray("verses")
                val verse = if (list == null || list.length() == 0) {
                    null
                } else {
                    list.optJSONObject((today() % list.length()).toInt())
                }
                if (verse != null) {
                    val text = verse.optString("text")
                    val long = text.length > 140
                    views.setTextViewText(R.id.gw_text, text)
                    views.setTextViewTextSize(R.id.gw_text, TypedValue.COMPLEX_UNIT_SP, if (long) 14f else 16f)
                    views.setInt(R.id.gw_text, "setMaxLines", lines(66, if (long) 21 else 24).coerceIn(1, 14))
                    views.setTextViewText(R.id.gw_ref, verse.optString("ref"))
                    open = "passage"
                    target = verse
                }
            }
            Kind.RESUME -> {
                open = "resume"
                val resume = content?.optJSONObject("resume")
                if (resume != null) {
                    views.setTextViewText(R.id.gw_title, resume.optString("title"))
                    views.setTextViewText(R.id.gw_detail, resume.optString("detail"))
                    views.setTextViewText(R.id.gw_number, resume.optString("number"))
                    views.setTextViewText(R.id.gw_text, resume.optString("text"))
                    val room = lines(112, 21).coerceIn(0, 8)
                    views.setViewVisibility(R.id.gw_text, if (room > 0) View.VISIBLE else View.INVISIBLE)
                    if (room > 0) views.setInt(R.id.gw_text, "setMaxLines", room)
                    views.setProgressBar(R.id.gw_bar, 100, resume.optInt("percent"), false)
                }
            }
            Kind.PLAN -> {
                val plan = content?.optJSONObject("plan")
                if (plan != null) {
                    views.setTextViewText(R.id.gw_title, plan.optString("title"))
                    views.setTextViewText(R.id.gw_detail, plan.optString("detail"))
                    // On the smallest size the reading matters more than the day.
                    val short = height < 140
                    views.setViewVisibility(R.id.gw_detail, if (short) View.GONE else View.VISIBLE)
                    views.setTextViewText(R.id.gw_readings, plan.optString("readings"))
                    views.setInt(R.id.gw_readings, "setMaxLines", lines(92, 29).coerceIn(1, 6))
                    views.setProgressBar(R.id.gw_bar, 100, plan.optInt("percent"), false)
                    if (plan.has("book")) {
                        open = "passage"
                        target = plan
                    }
                } else if (content != null) {
                    views.setViewVisibility(R.id.gw_detail, View.VISIBLE)
                    views.setTextViewText(R.id.gw_title, context.getString(R.string.gw_no_plan))
                    views.setTextViewText(R.id.gw_detail, context.getString(R.string.gw_no_plan_detail))
                    views.setTextViewText(R.id.gw_readings, "")
                    views.setProgressBar(R.id.gw_bar, 100, 0, false)
                }
            }
        }
        // One request code per widget, so that their targets stay separate.
        views.setOnClickPendingIntent(android.R.id.background, appIntent(context, kind.ordinal, open, target))
        return views
    }

    /** Each widget has one layout for each of the app's appearances. */
    private fun layout(kind: Kind, theme: String) = when (kind) {
        Kind.VERSE -> when (theme) {
            "light" -> R.layout.gw_verse_light
            "sepia" -> R.layout.gw_verse_sepia
            "system" -> R.layout.gw_verse_system
            else -> R.layout.gw_verse_dark
        }
        Kind.RESUME -> when (theme) {
            "light" -> R.layout.gw_continue_light
            "sepia" -> R.layout.gw_continue_sepia
            "system" -> R.layout.gw_continue_system
            else -> R.layout.gw_continue_dark
        }
        Kind.PLAN -> when (theme) {
            "light" -> R.layout.gw_plan_light
            "sepia" -> R.layout.gw_plan_sepia
            "system" -> R.layout.gw_plan_system
            else -> R.layout.gw_plan_dark
        }
    }

    /** A tap that starts the app, or returns to it, at [target]. */
    fun appIntent(context: Context, code: Int, open: String, target: JSONObject?): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            .putExtra(EXTRA_OPEN, open)
        if (target != null) {
            intent.putExtra(EXTRA_BOOK, target.optInt("book"))
            intent.putExtra(EXTRA_CHAPTER, target.optInt("chapter"))
            intent.putExtra(EXTRA_VERSE, target.optInt("verse"))
        }
        return PendingIntent.getActivity(
            context,
            code,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** Days since 1970 by the phone's own clock. */
    fun today(): Long {
        val now = System.currentTimeMillis()
        return (now + TimeZone.getDefault().getOffset(now)) / 86_400_000L
    }

    private fun refreshAtMidnight(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val midnight = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 5)
            set(Calendar.MILLISECOND, 0)
        }
        val intent = Intent(context, VerseWidget::class.java).setAction(REFRESH)
        val operation = PendingIntent.getBroadcast(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        // Does not wake the phone; it runs when the phone is next awake.
        alarms.set(AlarmManager.RTC, midnight.timeInMillis, operation)
    }
}

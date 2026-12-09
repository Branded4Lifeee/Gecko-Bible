package io.github.ghostkrampus.gecko_bible

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone

/** Shared by the four home screen widgets. */
abstract class GeckoWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Widgets.REFRESH, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED ->
                Widgets.refresh(context)
            Widgets.ANOTHER -> Widgets.another(context)
            Widgets.ANOTHER_MEMORY -> Widgets.anotherMemory(context)
            Widgets.MARK -> Widgets.mark(
                context,
                intent.getStringExtra(Widgets.EXTRA_PLAN),
                intent.getIntExtra(Widgets.EXTRA_DAY, -1),
            )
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

class MemoryWidget : GeckoWidget()

/** The next unread day of the plan, counting days ticked on the widget. */
class PlanNow(
    val key: String,
    val title: String,
    /** Null once every day handed over has been ticked. */
    val entry: JSONObject?,
    val done: Int,
    val total: Int,
) {
    /** There are further days, but only the app knows them. */
    val more: Boolean get() = entry == null && done < total
    val percent: Int get() = if (total > 0) done * 100 / total else 0
}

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
    const val EXTRA_PLAN = "gecko.plan"
    const val EXTRA_DAY = "gecko.day"
    const val REFRESH = "io.github.ghostkrampus.gecko_bible.REFRESH_WIDGETS"
    const val ANOTHER = "io.github.ghostkrampus.gecko_bible.ANOTHER_VERSE"
    const val MARK = "io.github.ghostkrampus.gecko_bible.MARK_READ"
    const val ANOTHER_MEMORY = "io.github.ghostkrampus.gecko_bible.ANOTHER_MEMORY"

    private const val STORE = "gecko_widgets"
    private const val KEY = "content"

    /** Days ticked on a widget that the app has not yet taken in. */
    private const val TICKS = "ticks"

    private enum class Kind(val id: String, val provider: Class<out GeckoWidget>) {
        VERSE("verse", VerseWidget::class.java),
        RESUME("continue", ContinueWidget::class.java),
        PLAN("plan", PlanWidget::class.java),
        MEMORY("memory", MemoryWidget::class.java),
    }

    /** A widget's size in portrait, in dp. */
    private class Size(val width: Int, val height: Int)

    private fun store(context: Context) = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)

    fun save(context: Context, content: String) {
        store(context).edit().putString(KEY, content).apply()
        refresh(context)
    }

    /** What the app last handed over, or null before it ever has. */
    fun content(context: Context): JSONObject? {
        val stored = store(context).getString(KEY, null)
        return stored?.let { runCatching { JSONObject(it) }.getOrNull() }
    }

    fun refresh(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        val content = content(context)
        for (kind in Kind.values()) {
            val ids = manager.getAppWidgetIds(ComponentName(context, kind.provider))
            for (id in ids) {
                // Zero until the launcher says.
                val options = manager.getAppWidgetOptions(id)
                val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
                val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
                val size = Size(if (width > 0) width else 320, if (height > 0) height else 170)
                manager.updateAppWidget(id, draw(context, kind, content, size))
            }
            // A new day brings a new verse, and verses to practise.
            if ((kind == Kind.VERSE || kind == Kind.MEMORY) && ids.isNotEmpty()) {
                refreshAtMidnight(context)
            }
        }
    }

    /** Asks the home screen to take a new widget; false if it cannot. */
    fun pin(context: Context, kind: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(context) ?: return false
        val provider = Kind.values().firstOrNull { it.id == kind }?.provider ?: return false
        if (!manager.isRequestPinAppWidgetSupported) return false
        return manager.requestPinAppWidget(ComponentName(context, provider), null, null)
    }

    // The verse

    /** How far "another verse" has stepped on from today's own. */
    private fun shift(context: Context): Int {
        val stored = store(context)
        return if (stored.getLong("shiftDay", -1) == today()) stored.getInt("shift", 0) else 0
    }

    fun another(context: Context) {
        val next = shift(context) + 1
        store(context).edit().putLong("shiftDay", today()).putInt("shift", next).apply()
        refresh(context)
    }

    /** Today's verse, or the one [shift] further on. */
    fun verse(content: JSONObject?, shift: Int = 0): JSONObject? {
        val list = content?.optJSONArray("verses") ?: return null
        if (list.length() == 0) return null
        return list.optJSONObject(((today() + shift) % list.length()).toInt())
    }

    // The verse to learn

    /** How far "another verse" has stepped on among the verses to learn. */
    private fun memoryShift(context: Context): Int {
        val stored = store(context)
        return if (stored.getLong("memoryDay", -1) == today()) stored.getInt("memoryShift", 0) else 0
    }

    fun anotherMemory(context: Context) {
        val next = memoryShift(context) + 1
        store(context).edit().putLong("memoryDay", today()).putInt("memoryShift", next).apply()
        refresh(context)
    }

    /** The verses to practise today, or all of those being learned when none is due. */
    private fun memoryPool(content: JSONObject?): List<JSONObject> {
        val list = content?.optJSONArray("memory") ?: return emptyList()
        val all = (0 until list.length()).mapNotNull { list.optJSONObject(it) }
        val due = all.filter { it.optLong("due") <= today() }
        return due.ifEmpty { all }
    }

    private fun drawMemory(
        context: Context,
        views: RemoteViews,
        look: String,
        content: JSONObject?,
        size: Size,
    ) {
        val pool = memoryPool(content)
        if (pool.isEmpty()) {
            // Nothing is being learned yet: say how to start, with no verse buttons.
            val invitation = JSONObject()
                .put("text", "Choose a verse to learn by heart, and it will wait here for you.")
                .put("ref", "Learn by heart")
            drawVerse(context, views, look, invitation, size)
            views.setViewVisibility(R.id.gw_share, View.GONE)
            views.setViewVisibility(R.id.gw_another, View.GONE)
            return
        }
        val dueCount = (content?.optJSONArray("memory")?.let { list ->
            (0 until list.length()).count { (list.optJSONObject(it)?.optLong("due") ?: Long.MAX_VALUE) <= today() }
        }) ?: 0
        val card = pool[(memoryShift(context) % pool.size)]
        val caption = if (dueCount > 0) "$dueCount due today" else "learning"
        drawVerse(context, views, look, card, size, caption)
        if (pool.size > 1) {
            views.setOnClickPendingIntent(
                R.id.gw_another,
                broadcast(context, 23, MemoryWidget::class.java, ANOTHER_MEMORY),
            )
        } else {
            views.setViewVisibility(R.id.gw_another, View.GONE)
        }
    }

    // The plan

    private fun ticks(context: Context): JSONArray {
        val stored = store(context).getString(TICKS, null)
        return stored?.let { runCatching { JSONArray(it) }.getOrNull() } ?: JSONArray()
    }

    fun mark(context: Context, plan: String?, day: Int) {
        if (plan == null || day < 0) return
        val ticks = ticks(context)
        for (i in 0 until ticks.length()) {
            val tick = ticks.optJSONObject(i) ?: continue
            // A second tap before the widget has redrawn.
            if (tick.optString("plan") == plan && tick.optInt("day") == day) return
        }
        ticks.put(JSONObject().put("plan", plan).put("day", day))
        store(context).edit().putString(TICKS, ticks.toString()).apply()
        refresh(context)
    }

    /** Hands the ticks to the app, which records them, and forgets them here. */
    fun takeTicks(context: Context): List<Map<String, Any>> {
        val ticks = ticks(context)
        val taken = (0 until ticks.length()).mapNotNull { i ->
            val tick = ticks.optJSONObject(i) ?: return@mapNotNull null
            mapOf<String, Any>("plan" to tick.optString("plan"), "day" to tick.optInt("day"))
        }
        store(context).edit().remove(TICKS).apply()
        return taken
    }

    fun planNow(context: Context): PlanNow? {
        val plan = content(context)?.optJSONObject("plan") ?: return null
        val key = plan.optString("key")
        val ticks = ticks(context)
        val ticked = (0 until ticks.length())
            .mapNotNull { ticks.optJSONObject(it) }
            .filter { it.optString("plan") == key }
            .map { it.optInt("day") }
            .toSet()
        val upcoming = plan.optJSONArray("upcoming") ?: JSONArray()
        var entry: JSONObject? = null
        var done = plan.optInt("done")
        for (i in 0 until upcoming.length()) {
            val each = upcoming.optJSONObject(i) ?: continue
            if (each.optInt("day") in ticked) {
                done++
            } else if (entry == null) {
                entry = each
            }
        }
        return PlanNow(key, plan.optString("title"), entry, done, plan.optInt("total"))
    }

    // Drawing

    private fun draw(context: Context, kind: Kind, content: JSONObject?, size: Size): RemoteViews {
        val theme = content?.optString("theme") ?: "dark"
        val look = content?.optJSONObject("looks")?.optString(kind.id)?.ifEmpty { null } ?: "art"
        val views = RemoteViews(context.packageName, widgetLayout(kind.id, look, theme))

        var open = "today"
        var target: JSONObject? = null
        when (kind) {
            Kind.MEMORY -> {
                // A tap goes to practising, not to the verse.
                open = "memory"
                drawMemory(context, views, look, content, size)
            }
            Kind.VERSE -> {
                val verse = verse(content, shift(context))
                if (verse != null) {
                    drawVerse(context, views, look, verse, size)
                    open = "passage"
                    target = verse
                }
            }
            Kind.RESUME -> {
                open = "resume"
                val resume = content?.optJSONObject("resume")
                if (resume != null) drawResume(context, views, look, resume, size)
            }
            // Until the app has been opened after an update, what an older
            // version handed over holds no plan days: leave "open the app".
            Kind.PLAN -> if (content != null && content.has("looks")) {
                val plan = planNow(context)
                drawPlan(context, views, look, plan, size)
                val entry = plan?.entry
                if (entry != null && entry.has("book")) {
                    open = "passage"
                    target = entry
                }
            }
        }
        // One request code per widget, so that their targets stay separate.
        views.setOnClickPendingIntent(android.R.id.background, appIntent(context, kind.ordinal, open, target))
        return views
    }

    private fun px(context: Context, dp: Int) = (dp * context.resources.displayMetrics.density).toInt()

    /** How many lines of [line] dp fit in what [taken] dp of other things leave. */
    private fun lines(context: Context, size: Size, taken: Int, line: Int): Int {
        val scale = context.resources.configuration.fontScale
        return ((size.height - taken * scale) / (line * scale)).toInt()
    }

    private fun show(views: RemoteViews, id: Int, shown: Boolean) =
        views.setViewVisibility(id, if (shown) View.VISIBLE else View.GONE)

    private fun sp(views: RemoteViews, id: Int, size: Float) =
        views.setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, size)

    private fun drawVerse(
        context: Context,
        views: RemoteViews,
        look: String,
        verse: JSONObject,
        size: Size,
        /** A few words after the reference, such as how many verses are due. */
        caption: String = "",
    ) {
        val text = verse.optString("text")
        val long = text.length > 140
        val ref = verse.optString("ref")
        val original = verse.optString("original")
        // A decorated first letter needs room beside it.
        val initial = if (size.width >= 240) verse.optString("initial") else ""
        // The original words lead one look and follow in the others.
        val words = look == "words"
        // A narrow widget has no room for a picture beside the words.
        val picture = size.width >= 240
        val originalShown = original.isNotEmpty() && size.height >= (if (words) 140 else 170) &&
            // A narrow engraving widget gives its room to the verse.
            (picture || look != "engraving")

        if (look == "page") {
            show(views, R.id.gw_initial, initial.isNotEmpty())
            views.setTextViewText(R.id.gw_initial, initial)
            views.setTextViewText(R.id.gw_text, if (initial.isNotEmpty()) verse.optString("rest") else text)
        } else {
            views.setTextViewText(R.id.gw_text, text)
        }
        views.setTextViewText(
            R.id.gw_ref,
            if (look == "page") "❦  $ref  ❦" else if (caption.isEmpty()) ref else "$ref  ·  $caption",
        )
        views.setTextViewText(R.id.gw_original, original)
        show(views, R.id.gw_original, originalShown)
        show(views, R.id.gw_rule, originalShown)

        val big = if (words) 15f else 16f
        sp(views, R.id.gw_text, if (long) big - 2 else big)
        val originalLines = if (size.height >= 170) 2 else 1
        if (words) views.setInt(R.id.gw_original, "setMaxLines", originalLines)
        val taken = when (look) {
            "words" -> 58 + if (originalShown) originalLines * 28 + 8 else 0
            "page" -> 74 + if (originalShown) 36 else 0
            // Without the picture the buttons need a strip of their own.
            "engraving" -> if (!picture) 88 else if (originalShown) 88 else 50
            else -> 66 + if (originalShown) 38 else 0
        }
        val line = if (words) {
            if (long) 20 else 23
        } else {
            if (long) 21 else 24
        }
        val room = lines(context, size, taken, line)
        views.setInt(R.id.gw_text, "setMaxLines", room.coerceIn(1, 14))

        if (look == "art") {
            // The words start where the picture has faded.
            show(views, R.id.gw_art, picture)
            val left = if (picture) {
                (size.height * 0.64f).toInt().coerceIn(84, size.width * 45 / 100)
            } else {
                16
            }
            views.setViewPadding(R.id.gw_content, px(context, left), px(context, 14), px(context, 14), px(context, 12))
        }
        if (look == "engraving") besideEngraving(context, views, size, if (picture) 12 else 50)

        views.setViewVisibility(R.id.gw_share, View.VISIBLE)
        views.setViewVisibility(R.id.gw_another, View.VISIBLE)
        views.setOnClickPendingIntent(R.id.gw_share, shareIntent(context, "$text\n— $ref"))
        views.setOnClickPendingIntent(R.id.gw_another, broadcast(context, 21, VerseWidget::class.java, ANOTHER))
    }

    /** Keeps the words of the engraving look clear of its picture's bright side. */
    private fun besideEngraving(context: Context, views: RemoteViews, size: Size, bottom: Int = 12) {
        val picture = size.width >= 240
        show(views, R.id.gw_art, picture)
        // Wide enough for the buttons that lie on the picture.
        val right = if (picture) {
            (size.height * 0.62f).toInt().coerceIn(96, size.width * 42 / 100)
        } else {
            18
        }
        views.setViewPadding(R.id.gw_content, px(context, 18), px(context, 12), px(context, right), px(context, bottom))
    }

    private fun drawResume(context: Context, views: RemoteViews, look: String, resume: JSONObject, size: Size) {
        views.setProgressBar(R.id.gw_bar, 100, resume.optInt("percent"), false)
        // Long book names and narrow widgets call for smaller letters.
        val narrow = size.width < 260
        if (look == "words") {
            val original = resume.optString("original")
            val originalShown = original.isNotEmpty() && size.height >= 130
            views.setTextViewText(R.id.gw_original, original)
            show(views, R.id.gw_original, originalShown)
            views.setTextViewText(R.id.gw_text, resume.optString("text"))
            val room = lines(context, size, if (originalShown) 108 else 72, 18)
            views.setViewVisibility(R.id.gw_text, if (room > 0) View.VISIBLE else View.INVISIBLE)
            if (room > 0) views.setInt(R.id.gw_text, "setMaxLines", room.coerceAtMost(4))
            val short = resume.optString("short")
            views.setTextViewText(R.id.gw_title, short)
            sp(views, R.id.gw_title, if (narrow || short.length > 12) 18f else 22f)
            views.setTextViewText(R.id.gw_detail, resume.optString("of"))
            show(views, R.id.gw_detail, !narrow)
            return
        }
        if (look == "engraving") {
            val short = resume.optString("short")
            views.setTextViewText(R.id.gw_title, short)
            sp(views, R.id.gw_title, if (narrow || short.length > 12) 20f else 28f)
            views.setTextViewText(R.id.gw_detail, resume.optString("detail"))
            show(views, R.id.gw_hint, size.height >= 145)
            besideEngraving(context, views, size)
            return
        }
        val title = resume.optString("title")
        views.setTextViewText(R.id.gw_title, title)
        sp(
            views,
            R.id.gw_title,
            when {
                narrow -> 17f
                title.length > 9 && size.width < 380 -> 20f
                else -> 28f
            },
        )
        if (look == "page") {
            show(views, R.id.gw_hint, size.height >= 130)
            val left = if (narrow) 18 else 28
            val right = if (narrow) 70 else 86
            views.setViewPadding(R.id.gw_content, px(context, left), px(context, 16), px(context, right), px(context, 16))
        }
        if (look == "art") sp(views, R.id.gw_number, if (narrow) 34f else 50f)
        views.setTextViewText(R.id.gw_detail, resume.optString("detail"))
        views.setTextViewText(R.id.gw_number, resume.optString("number"))
        // On a low widget the words lie over the picture, so it steps back.
        if (look == "art") views.setInt(R.id.gw_art, "setImageAlpha", if (size.height < 150) 110 else 255)
    }

    private fun drawPlan(context: Context, views: RemoteViews, look: String, plan: PlanNow?, size: Size) {
        val entry = plan?.entry
        val title: String
        val readings: String
        val detail: String
        if (plan == null) {
            title = context.getString(R.string.gw_no_plan)
            readings = ""
            detail = context.getString(R.string.gw_no_plan_detail)
        } else {
            title = plan.title
            readings = entry?.optString("readings")
                ?: context.getString(if (plan.more) R.string.gw_more else R.string.gw_finished)
            detail = entry?.optString("detail")
                ?: if (plan.more) "" else context.getString(R.string.gw_finished_detail)
        }
        val low = size.height < 150
        // Two readings side by side are smaller, and wrap where there is room.
        val long = readings.length > 14
        val wrap = long && size.height >= if (look == "page") 200 else 175
        views.setInt(R.id.gw_readings, "setMaxLines", if (wrap) 2 else 1)
        sp(
            views,
            R.id.gw_readings,
            when {
                low || long -> 19f
                look == "words" -> 24f
                else -> 26f
            },
        )

        views.setTextViewText(R.id.gw_title, title)
        // The words look has no separate line for the day, which its ring shows.
        views.setTextViewText(R.id.gw_readings, if (look == "words" && plan == null) detail else readings)
        views.setTextViewText(R.id.gw_detail, detail)
        views.setProgressBar(R.id.gw_bar, 100, plan?.percent ?: 0, false)
        show(views, R.id.gw_mark, entry != null)
        if (plan != null && entry != null) {
            views.setOnClickPendingIntent(R.id.gw_mark, markIntent(context, plan.key, entry.optInt("day")))
        }

        when (look) {
            "art" -> {
                // On the smallest size the reading matters more than the day.
                show(views, R.id.gw_detail, !low || plan == null)
                show(views, R.id.gw_bar, size.height >= 130)
                val picture = size.width >= 240
                show(views, R.id.gw_art, picture)
                val right = if (picture) {
                    (size.height * 0.5f).toInt().coerceIn(56, size.width * 34 / 100)
                } else {
                    16
                }
                views.setViewPadding(R.id.gw_content, px(context, 18), px(context, 12), px(context, right), px(context, 12))
            }
            "page" -> {
                val seals = entry?.optString("seals") ?: ""
                show(views, R.id.gw_seals, seals.length == SEALS.size && !low)
                SEALS.forEachIndexed { i, id ->
                    val state = seals.getOrNull(i) ?: 'x'
                    show(views, id, state != 'x')
                    views.setImageViewResource(
                        id,
                        when (state) {
                            'd' -> R.drawable.gw_seal_done
                            't' -> R.drawable.gw_seal_today
                            else -> R.drawable.gw_seal_todo
                        },
                    )
                }
                show(views, R.id.gw_detail, size.width >= 260 || entry == null)
            }
            "engraving" -> {
                show(views, R.id.gw_detail, !low || plan == null)
                show(views, R.id.gw_bar, !low)
                besideEngraving(context, views, size)
            }
            else -> {
                show(views, R.id.gw_ring_box, plan != null && size.width >= 250)
                views.setProgressBar(R.id.gw_ring, 100, plan?.percent ?: 0, false)
                val day = if (entry == null) "✓" else "${entry.optInt("day") + 1}"
                views.setTextViewText(R.id.gw_number, day)
                views.setTextViewText(R.id.gw_total, "of ${plan?.total ?: 0}")
            }
        }
    }

    private val SEALS = intArrayOf(
        R.id.gw_seal1,
        R.id.gw_seal2,
        R.id.gw_seal3,
        R.id.gw_seal4,
        R.id.gw_seal5,
        R.id.gw_seal6,
        R.id.gw_seal7,
    )

    // Taps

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
        return PendingIntent.getActivity(context, code, intent, FLAGS)
    }

    private fun shareIntent(context: Context, text: String): PendingIntent {
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, text)
        val chooser = Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return PendingIntent.getActivity(context, 20, chooser, FLAGS)
    }

    private fun markIntent(context: Context, plan: String, day: Int): PendingIntent {
        val intent = Intent(context, PlanWidget::class.java)
            .setAction(MARK)
            .putExtra(EXTRA_PLAN, plan)
            .putExtra(EXTRA_DAY, day)
        return PendingIntent.getBroadcast(context, 22, intent, FLAGS)
    }

    private fun broadcast(
        context: Context,
        code: Int,
        to: Class<out GeckoWidget>,
        action: String,
    ): PendingIntent =
        PendingIntent.getBroadcast(context, code, Intent(context, to).setAction(action), FLAGS)

    private const val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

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
        // Does not wake the phone; it runs when the phone is next awake.
        alarms.set(AlarmManager.RTC, midnight.timeInMillis, broadcast(context, 0, VerseWidget::class.java, REFRESH))
    }
}

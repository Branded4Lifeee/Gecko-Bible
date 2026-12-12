package io.github.ghostkrampus.gecko_bible

import android.content.Context
import android.media.MediaDescription
import android.media.browse.MediaBrowser
import android.os.Bundle
import android.service.media.MediaBrowserService
import org.json.JSONArray
import org.json.JSONObject

/**
 * What the car shows: Continue reading, Today's reading and kept radio
 * stations. The app sends the list whenever it changes, and it is kept here so
 * that the car can show it before the app is opened again.
 */
object Car {
    private const val STORE = "gecko_car"
    private const val ITEMS = "items"
    private const val CLOSED = "closed"

    /** The browsing service, while a car or another player is connected. */
    var service: CarService? = null

    fun save(context: Context, items: String, closed: String) {
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
            .putString(ITEMS, items)
            .putString(CLOSED, closed)
            .apply()
        service?.notifyChildrenChanged(CarService.ROOT)
    }

    /** What to say when something is chosen while the app is closed. */
    fun closed(context: Context): String =
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
            .getString(CLOSED, null) ?: "Open Branded 4 Life on your phone first."

    fun items(context: Context): MutableList<MediaBrowser.MediaItem> {
        val kept = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
            .getString(ITEMS, null)
        val list = try {
            JSONArray(kept ?: "[]")
        } catch (error: Exception) {
            JSONArray()
        }
        val items = mutableListOf<MediaBrowser.MediaItem>()
        for (i in 0 until list.length()) {
            val each = list.optJSONObject(i) ?: continue
            items.add(item(each))
        }
        return items
    }

    private fun item(each: JSONObject): MediaBrowser.MediaItem =
        MediaBrowser.MediaItem(
            MediaDescription.Builder()
                .setMediaId(each.optString("id"))
                .setTitle(each.optString("title"))
                .setSubtitle(each.optString("subtitle"))
                .build(),
            MediaBrowser.MediaItem.FLAG_PLAYABLE,
        )
}

/** Lets Android Auto list what can be played and show the controls. */
class CarService : MediaBrowserService() {
    override fun onCreate() {
        super.onCreate()
        sessionToken = Playback.token(this)
        Car.service = this
    }

    override fun onDestroy() {
        if (Car.service === this) Car.service = null
        super.onDestroy()
    }

    override fun onGetRoot(clientPackageName: String, clientUid: Int, rootHints: Bundle?) =
        BrowserRoot(ROOT, null)

    override fun onLoadChildren(
        parentId: String,
        result: Result<MutableList<MediaBrowser.MediaItem>>,
    ) {
        result.sendResult(if (parentId == ROOT) Car.items(this) else mutableListOf())
    }

    companion object {
        const val ROOT = "root"
    }
}

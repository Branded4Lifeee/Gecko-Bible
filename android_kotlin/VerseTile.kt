package io.github.ghostkrampus.gecko_bible

import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/**
 * A quick settings tile for today's verse: it names the verse and opens it in
 * the app. The verse is the one the verse widget shows, from what the app last
 * handed over (Widgets.kt); before the app has been opened it opens Today.
 */
class VerseTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        val tile = qsTile ?: return
        val verse = Widgets.verse(Widgets.content(applicationContext))
        tile.label = getString(R.string.tile_label)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = verse?.optString("ref")?.takeIf { it.isNotEmpty() }
        }
        tile.state = Tile.STATE_INACTIVE
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        val verse = Widgets.verse(Widgets.content(applicationContext))
        val open = if (verse != null) "passage" else "today"
        val pending = Widgets.appIntent(applicationContext, 30, open, verse)
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(pending)
        } else {
            val intent = Intent(applicationContext, MainActivity::class.java)
                .setFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
                .putExtra(Widgets.EXTRA_OPEN, open)
            if (verse != null) {
                intent.putExtra(Widgets.EXTRA_BOOK, verse.optInt("book"))
                intent.putExtra(Widgets.EXTRA_CHAPTER, verse.optInt("chapter"))
                intent.putExtra(Widgets.EXTRA_VERSE, verse.optInt("verse"))
            }
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}

package com.lekhanpro.cyclecare.system

import android.annotation.SuppressLint
import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Context
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import com.lekhanpro.cyclecare.R
import com.lekhanpro.cyclecare.widget.HomeWidgetRenderer
import com.lekhanpro.cyclecare.widget.HomeWidgetStore

/**
 * "Log today" in quick settings, which can be pulled down over a locked phone.
 *
 * It then shows only the name on the app's icon, and so it does whenever the app
 * is kept private. A tap asks for the phone's own lock first, and the app lock
 * covers the log after that.
 */
class LogTileService : TileService() {
    override fun onStartListening() {
        val tile = qsTile ?: return
        val look = LauncherLooks.current(this)
        val plain = isLocked || HomeWidgetStore.read(this).private
        val label = getString(if (plain) look.label else R.string.widget_action_log)
        tile.label = label
        tile.contentDescription = label
        tile.icon = Icon.createWithResource(
            this,
            if (plain) plainIcon(look) else R.drawable.ic_tile_log,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) tile.subtitle = ""
        // A button, not a switch: it is never "on".
        tile.state = Tile.STATE_INACTIVE
        tile.updateTile()
    }

    private fun plainIcon(look: Look): Int = when (look) {
        Look.Calendar -> R.drawable.ic_stat_calendar
        Look.Notes -> R.drawable.ic_stat_notes
        Look.Weather -> R.drawable.ic_stat_weather
        Look.Moon -> R.drawable.ic_stat_moon
        else -> R.drawable.ic_stat_cyclecare
    }

    override fun onClick() {
        if (isLocked) unlockAndRun { openLog() } else openLog()
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun openLog() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(HomeWidgetRenderer.openRoute(this, "log"))
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(HomeWidgetRenderer.routeIntent(this, "log"))
        }
    }

    companion object {
        fun refresh(context: Context) {
            try {
                requestListeningState(context, ComponentName(context, LogTileService::class.java))
            } catch (e: Exception) {
                // Not placed, or not this user's phone.
            }
        }

        /** Android 13 and later can ask to place the tile. */
        fun offer(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
            val bar = context.getSystemService(StatusBarManager::class.java) ?: return false
            bar.requestAddTileService(
                ComponentName(context, LogTileService::class.java),
                context.getString(R.string.widget_action_log),
                Icon.createWithResource(context, R.drawable.ic_tile_log),
                context.mainExecutor,
            ) {}
            return true
        }
    }
}

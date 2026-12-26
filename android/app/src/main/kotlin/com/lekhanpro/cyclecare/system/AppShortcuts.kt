package com.lekhanpro.cyclecare.system

import android.content.Context
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import com.lekhanpro.cyclecare.R
import com.lekhanpro.cyclecare.widget.HomeWidgetRenderer

/**
 * What a long press on the icon offers.
 *
 * Under the name CycleCare these are the static ones in res/xml/shortcuts.xml,
 * which work before the app was ever opened. Static words cannot change, so
 * under another name the manifest has none and the app publishes plain ones.
 */
object AppShortcuts {
    fun publish(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        try {
            val manager = context.getSystemService(ShortcutManager::class.java) ?: return
            val look = LauncherLooks.current(context)
            if (!look.discreet) {
                manager.removeAllDynamicShortcuts()
                return
            }
            val plain = listOf(
                Triple("log", R.string.shortcut_plain_log, R.drawable.ic_shortcut_log),
                Triple("period-start", R.string.shortcut_plain_period, R.drawable.ic_shortcut_flag),
                Triple("partner", R.string.shortcut_plain_partner, R.drawable.ic_shortcut_partner),
                Triple("breathe", R.string.shortcut_plain_breathe, R.drawable.ic_shortcut_breathe),
            )
            manager.dynamicShortcuts = plain.mapIndexed { rank, (route, label, icon) ->
                ShortcutInfo.Builder(context, "plain_$route")
                    .setActivity(look.component(context))
                    .setShortLabel(context.getString(label))
                    .setLongLabel(context.getString(label))
                    .setIcon(Icon.createWithResource(context, icon))
                    .setIntent(HomeWidgetRenderer.routeIntent(context, route))
                    .setRank(rank)
                    .build()
            }
        } catch (e: Exception) {
            // Too many changes in a short time, or a locked profile. The next
            // start publishes them.
        }
    }
}

package com.lekhanpro.cyclecare.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle

/**
 * Shared by every widget: an update, a new size, or a change of date, time, time
 * zone or language redraws all CycleCare widgets from the stored snapshot.
 *
 * The class names are what a home screen remembers a placed widget by. Never
 * rename one.
 */
abstract class CycleCareWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        HomeWidgetRenderer.refreshAll(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) {
        HomeWidgetRenderer.refreshAll(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (HomeWidgetRenderer.isRefreshAction(intent.action)) {
            HomeWidgetRenderer.refreshAll(context)
        }
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        // Cancels the midnight alarm once no CycleCare widget is left.
        HomeWidgetRenderer.refreshAll(context)
    }
}

/** Days until the estimated next period. */
class CountdownWidgetProvider : CycleCareWidgetProvider()

/** The ring, the countdown and the week together, with a button to log today. */
class OverviewWidgetProvider : CycleCareWidgetProvider()

/** The cycle day in its ring. */
class RingWidgetProvider : CycleCareWidgetProvider()

/** Seven days with their marks. */
class WeekWidgetProvider : CycleCareWidgetProvider()

/** Moods and symptoms that are recorded with one tap. */
class QuickLogWidgetProvider : CycleCareWidgetProvider()

/** The companion, and a line. */
class CompanionWidgetProvider : CycleCareWidgetProvider()

/** [id] is the name the Dart side uses. */
enum class WidgetKind(val id: String, val provider: Class<out CycleCareWidgetProvider>) {
    Countdown("countdown", CountdownWidgetProvider::class.java),
    Overview("overview", OverviewWidgetProvider::class.java),
    Ring("ring", RingWidgetProvider::class.java),
    Week("week", WeekWidgetProvider::class.java),
    QuickLog("quickLog", QuickLogWidgetProvider::class.java),
    Companion("companion", CompanionWidgetProvider::class.java),
}

package com.lekhanpro.cyclecare.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent

/**
 * Shared behaviour of both widget sizes: every update, date, time, timezone or
 * locale change redraws all CycleCare widgets from the stored snapshot.
 */
abstract class CycleCareWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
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

/** 2x2: days until the estimated next period. */
class CountdownWidgetProvider : CycleCareWidgetProvider()

/** 4x2: countdown, cycle day and phase, with a "Log today" button. */
class OverviewWidgetProvider : CycleCareWidgetProvider()

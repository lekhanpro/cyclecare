package com.lekhanpro.cyclecare.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.lekhanpro.cyclecare.MainActivity
import com.lekhanpro.cyclecare.R
import java.util.Calendar

/**
 * Draws both CycleCare widgets from the stored snapshot.
 *
 * The entry is chosen by today's local date, so the widget moves to the next
 * day without the app running: a refresh is scheduled just after local
 * midnight, and time, timezone and locale changes redraw immediately. The
 * 30-minute updatePeriodMillis is the backstop.
 */
object HomeWidgetRenderer {
    /** Explicit intents into MainActivity carrying a cyclecare:// URI. */
    const val ACTION_OPEN_ROUTE = "com.lekhanpro.cyclecare.action.OPEN_ROUTE"

    /** Internal redraw broadcast (midnight alarm). */
    const val ACTION_REFRESH = "com.lekhanpro.cyclecare.widget.REFRESH"

    private const val REQUEST_HOME = 7001
    private const val REQUEST_LOG = 7002
    private const val REQUEST_MIDNIGHT = 7101

    fun isRefreshAction(action: String?): Boolean = when (action) {
        ACTION_REFRESH,
        Intent.ACTION_DATE_CHANGED,
        Intent.ACTION_TIME_CHANGED,
        Intent.ACTION_TIMEZONE_CHANGED,
        Intent.ACTION_LOCALE_CHANGED -> true
        else -> false
    }

    /** Redraws every placed CycleCare widget and keeps the midnight alarm. */
    fun refreshAll(context: Context) {
        val app = context.applicationContext
        try {
            val manager = AppWidgetManager.getInstance(app) ?: return
            val small = manager.getAppWidgetIds(ComponentName(app, CountdownWidgetProvider::class.java))
            val medium = manager.getAppWidgetIds(ComponentName(app, OverviewWidgetProvider::class.java))
            if (small.isEmpty() && medium.isEmpty()) {
                cancelMidnightRefresh(app)
                return
            }
            val state = HomeWidgetStore.read(app)
            if (small.isNotEmpty()) manager.updateAppWidget(small, build(app, state, overview = false))
            if (medium.isNotEmpty()) manager.updateAppWidget(medium, build(app, state, overview = true))
            scheduleMidnightRefresh(app)
        } catch (e: Exception) {
            // A widget host that is gone or refusing updates must never take
            // the app (or the broadcast) down with it.
        }
    }

    private fun build(context: Context, state: WidgetState, overview: Boolean): RemoteViews {
        val layout = if (overview) R.layout.cyclecare_widget_overview else R.layout.cyclecare_widget_countdown
        val views = RemoteViews(context.packageName, layout)
        val entry = state.entry

        val title = entry?.title?.ifBlank { null } ?: context.getString(R.string.widget_brand)
        val big = entry?.big.orEmpty()
        val subtitle = entry?.subtitle?.ifBlank { null }
            ?: context.getString(R.string.widget_fallback_subtitle)
        val detail = if (overview) entry?.detail.orEmpty() else ""

        views.setTextViewText(R.id.widget_title, title)
        views.setTextViewText(R.id.widget_big, big)
        views.setViewVisibility(R.id.widget_big, if (big.isEmpty()) View.GONE else View.VISIBLE)
        views.setTextViewText(R.id.widget_subtitle, subtitle)
        views.setInt(R.id.widget_phase_dot, "setColorFilter", phaseColor(context, entry?.phase))

        if (overview) {
            views.setTextViewText(R.id.widget_detail, detail)
            views.setViewVisibility(R.id.widget_detail, if (detail.isEmpty()) View.GONE else View.VISIBLE)
            val action = state.actionLabel ?: context.getString(R.string.widget_action_log)
            views.setTextViewText(R.id.widget_action, action)
            views.setContentDescription(R.id.widget_action, action)
            views.setOnClickPendingIntent(R.id.widget_action, openRoute(context, "cyclecare://log", REQUEST_LOG))
        }

        // One spoken sentence for the whole card, in reading order.
        val spoken = listOf(title, big, subtitle, detail).filter { it.isNotBlank() }.joinToString(" ")
        views.setContentDescription(android.R.id.background, spoken)
        views.setOnClickPendingIntent(android.R.id.background, openRoute(context, "cyclecare://home", REQUEST_HOME))
        return views
    }

    private fun phaseColor(context: Context, phase: String?): Int = context.getColor(
        when (phase) {
            "menstrual" -> R.color.widget_phase_menstrual
            "follicular" -> R.color.widget_phase_follicular
            "ovulation" -> R.color.widget_phase_ovulation
            "luteal" -> R.color.widget_phase_luteal
            else -> R.color.widget_phase_neutral
        },
    )

    /** An explicit, immutable intent into MainActivity. Never exported VIEW. */
    fun openRoute(context: Context, uri: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN_ROUTE
            data = Uri.parse(uri)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun midnightIntent(context: Context): PendingIntent {
        val intent = Intent(context, CountdownWidgetProvider::class.java).setAction(ACTION_REFRESH)
        return PendingIntent.getBroadcast(
            context,
            REQUEST_MIDNIGHT,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** Inexact, non-waking: no exact-alarm permission, no battery cost. */
    private fun scheduleMidnightRefresh(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val next = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 30)
            set(Calendar.MILLISECOND, 0)
        }
        alarms.set(AlarmManager.RTC, next.timeInMillis, midnightIntent(context))
    }

    private fun cancelMidnightRefresh(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        alarms.cancel(midnightIntent(context))
    }
}

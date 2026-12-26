package com.lekhanpro.cyclecare.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.widget.RemoteViews
import com.lekhanpro.cyclecare.AppActivity
import java.util.Calendar

/**
 * Keeps every placed widget in step with the stored snapshot.
 *
 * The entry is chosen by today's local date, so a widget moves to the next day
 * without the app running: a refresh is set for local midnight, and time, time
 * zone and language changes redraw at once. The 30 minute updatePeriodMillis is
 * the backstop. What is drawn is in [WidgetFaces].
 */
object HomeWidgetRenderer {
    /** Explicit intents into the app carrying a cyclecare:// URI. */
    const val ACTION_OPEN_ROUTE = "com.lekhanpro.cyclecare.action.OPEN_ROUTE"

    /** Internal redraw broadcast (midnight alarm). */
    const val ACTION_REFRESH = "com.lekhanpro.cyclecare.widget.REFRESH"

    private const val REQUEST_MIDNIGHT = 7101
    private const val TEN_MINUTES = 10 * 60 * 1000L

    fun isRefreshAction(action: String?): Boolean = when (action) {
        ACTION_REFRESH,
        Intent.ACTION_DATE_CHANGED,
        Intent.ACTION_TIME_CHANGED,
        Intent.ACTION_TIMEZONE_CHANGED,
        Intent.ACTION_LOCALE_CHANGED -> true
        else -> false
    }

    /** Redraws every placed widget and keeps the midnight alarm. */
    fun refreshAll(context: Context) {
        val app = context.applicationContext
        try {
            val manager = AppWidgetManager.getInstance(app) ?: return
            val placed = WidgetKind.entries.associateWith {
                manager.getAppWidgetIds(ComponentName(app, it.provider))
            }
            if (placed.values.all { it.isEmpty() }) {
                cancelMidnightRefresh(app)
                return
            }
            scheduleMidnightRefresh(app)
            val faces = WidgetFaces(app, HomeWidgetStore.read(app))
            for ((kind, ids) in placed) {
                for (id in ids) {
                    // One launcher refusing a widget must not stop the others.
                    try {
                        manager.updateAppWidget(id, build(app, faces, kind, manager.getAppWidgetOptions(id)))
                    } catch (e: Exception) {
                        continue
                    }
                }
            }
        } catch (e: Exception) {
            // A widget host that is gone or refusing updates must never take
            // the app (or the broadcast) down with it.
        }
    }

    /**
     * Android 12 and later say every size the widget is shown at, and pick the
     * matching drawing themselves when the phone turns. Earlier ones say the
     * narrowest and the tallest, which is how it looks held upright.
     */
    private fun build(context: Context, faces: WidgetFaces, kind: WidgetKind, options: Bundle): RemoteViews {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            @Suppress("DEPRECATION")
            val sizes = options.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
            if (!sizes.isNullOrEmpty()) {
                return RemoteViews(sizes.distinct().take(4).associateWith {
                    faces.draw(kind, it.width.toInt(), it.height.toInt())
                })
            }
        }
        val upright = context.resources.configuration.orientation != Configuration.ORIENTATION_LANDSCAPE
        val width = options.getInt(
            if (upright) AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH,
        )
        val height = options.getInt(
            if (upright) AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,
        )
        // Some launchers say nothing until the widget is resized.
        return faces.draw(kind, if (width > 0) width else 160, if (height > 0) height else 110)
    }

    /** An explicit, immutable intent into the app. Never exported VIEW. */
    fun openRoute(context: Context, key: String): PendingIntent = PendingIntent.getActivity(
        context,
        key.hashCode(),
        routeIntent(context, key),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** [key] is one of Dart's kLaunchRoutes, which it is checked against. */
    fun routeIntent(context: Context, key: String): Intent =
        Intent(context, AppActivity::class.java).apply {
            action = ACTION_OPEN_ROUTE
            data = Uri.parse("cyclecare://$key")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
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

    /**
     * Never wakes the phone: a sleeping one gets it when it is next picked up.
     * A plain inexact alarm may come hours late when it is set hours ahead, so
     * this one is exact where that is allowed and has a short window otherwise.
     */
    private fun scheduleMidnightRefresh(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val next = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 1)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        if (exact) {
            alarms.setExact(AlarmManager.RTC, next, midnightIntent(context))
        } else {
            alarms.setWindow(AlarmManager.RTC, next, TEN_MINUTES, midnightIntent(context))
        }
    }

    private fun cancelMidnightRefresh(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        alarms.cancel(midnightIntent(context))
    }
}

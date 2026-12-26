package com.lekhanpro.cyclecare.system

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import com.lekhanpro.cyclecare.widget.HomeWidgetRenderer
import com.lekhanpro.cyclecare.widget.QuickLogStore
import com.lekhanpro.cyclecare.widget.WidgetKind
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** The Dart side is lib/features/system/data/system_bridge.dart. */
class SystemChannel(private val activity: Activity, messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "com.lekhanpro.cyclecare/system").setMethodCallHandler { call, result ->
            when (call.method) {
                "looks" -> result.success(
                    mapOf(
                        "shown" to LauncherLooks.shown(activity).map { it.id },
                        "chosen" to LauncherLooks.chosen(activity)?.id,
                    ),
                )
                "setLook" -> {
                    val look = Look.of(call.argument("id"))
                    result.success(
                        look != null && LauncherLooks.set(activity, look, call.argument<Boolean>("on") == true),
                    )
                }
                "lookChanged" -> {
                    LauncherLooks.dress(activity)
                    LauncherLooks.follow(activity)
                    result.success(true)
                }
                "tileOffered" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
                "offerTile" -> result.success(LogTileService.offer(activity))
                "canPin" -> result.success(canPin())
                "pinWidget" -> result.success(pin(call.arguments as? String))
                "waitingLogs" -> result.success(QuickLogStore.waiting(activity))
                "logsFiled" -> {
                    val done = QuickLogStore.filed(
                        activity,
                        call.argument<String>("day").orEmpty(),
                        call.argument<List<String>>("ids").orEmpty(),
                    )
                    HomeWidgetRenderer.refreshAll(activity)
                    result.success(done)
                }
                "setMarks" -> {
                    val done = QuickLogStore.setMarks(
                        activity,
                        call.argument<String>("day").orEmpty(),
                        call.argument<List<String>>("ids").orEmpty(),
                    )
                    HomeWidgetRenderer.refreshAll(activity)
                    result.success(done)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun canPin(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            activity.getSystemService(AppWidgetManager::class.java)?.isRequestPinAppWidgetSupported == true

    /** True means the launcher is asking, not that the widget was placed. */
    private fun pin(id: String?): Boolean {
        val kind = WidgetKind.entries.firstOrNull { it.id == id } ?: return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !canPin()) return false
        return try {
            activity.getSystemService(AppWidgetManager::class.java)
                .requestPinAppWidget(ComponentName(activity, kind.provider), null, null)
        } catch (e: Exception) {
            false
        }
    }
}

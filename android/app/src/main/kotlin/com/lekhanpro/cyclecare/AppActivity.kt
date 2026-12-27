package com.lekhanpro.cyclecare

import android.app.ActivityManager
import android.app.UiModeManager
import android.content.Intent
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import com.lekhanpro.cyclecare.system.AppShortcuts
import com.lekhanpro.cyclecare.system.LauncherLooks
import com.lekhanpro.cyclecare.system.SystemChannel
import com.lekhanpro.cyclecare.health.HealthConnectBridge
import com.lekhanpro.cyclecare.widget.HomeWidgetRenderer
import com.lekhanpro.cyclecare.widget.HomeWidgetStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts Flutter and its small platform channels. It is opened through one of
 * the activity-aliases in the manifest; see [LauncherLooks].
 *
 *  - home_widget: stores the widget snapshot written by Dart and redraws the
 *    home screen widgets.
 *  - system: the app's icon and name, pinning widgets, and what was tapped on
 *    them ([SystemChannel]).
 *  - launch: hands the route of a widget or shortcut tap to Dart. Dart checks
 *    it against an allow-list and opens it only after the app lock.
 *  - privacy: sets or clears FLAG_SECURE for the app lock and "Hide in recent
 *    apps", and passes on the chosen light or dark appearance.
 *  - health_connect: reads and writes Health Connect, see HealthConnectBridge.
 *  - gestures: keeps the edge back swipe off an area being drawn on, such as
 *    the calendar while period days are edited (Android 10+).
 *
 * Route intents are explicit (component + custom action + cyclecare:// data);
 * there is deliberately no exported VIEW/BROWSABLE filter, and Flutter's own
 * deep-link handling is switched off in the manifest so the raw URI never
 * reaches the router.
 */
// local_auth shows its prompt through a FragmentActivity.
class AppActivity : FlutterFragmentActivity() {
    private var launchChannel: MethodChannel? = null

    /** Null below Android 9, where there is no Health Connect. */
    private var health: HealthConnectBridge? = null

    /** The launch intent's route is handed over at most once. */
    private var initialRouteConsumed = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // A recreated activity already delivered its launch intent.
        if (savedInstanceState != null) initialRouteConsumed = true
        // Before the activity starts: it registers the permission question.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            health = HealthConnectBridge(this)
        }
        super.onCreate(savedInstanceState)
        useFastestRefreshRate()
        LauncherLooks.dress(this)
        AppShortcuts.publish(applicationContext)
    }

    /** Flutter sets this too, with the app's own name. */
    override fun setTaskDescription(description: ActivityManager.TaskDescription?) {
        super.setTaskDescription(LauncherLooks.describe(this, description))
    }

    /**
     * Many phones run an app at 60 Hz until it asks for more. Picks the fastest
     * mode of the resolution in use. A preference only: battery saver and the
     * phone's own display settings still win.
     */
    private fun useFastestRefreshRate() {
        @Suppress("DEPRECATION")
        val screen = (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display
            else windowManager.defaultDisplay) ?: return
        val current = screen.mode
        val fastest = screen.supportedModes
            .filter {
                it.physicalWidth == current.physicalWidth &&
                    it.physicalHeight == current.physicalHeight
            }
            .maxByOrNull { it.refreshRate } ?: return
        if (fastest.refreshRate <= current.refreshRate + 1) return
        window.attributes = window.attributes.apply {
            preferredDisplayModeId = fastest.modeId
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        com.lekhanpro.cyclecare.relax.RelaxChannel.register(messenger, this)
        SystemChannel(this, messenger)

        MethodChannel(messenger, HOME_WIDGET_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val json = call.arguments as? String
                    if (json == null) {
                        result.error("bad_args", "Expected the snapshot as a JSON string", null)
                    } else {
                        HomeWidgetStore.write(applicationContext, json)
                        HomeWidgetRenderer.refreshAll(applicationContext)
                        result.success(true)
                    }
                }
                "isSupported" -> result.success(true)
                else -> result.notImplemented()
            }
        }

        val launch = MethodChannel(messenger, LAUNCH_CHANNEL)
        launch.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialRoute" -> {
                    if (initialRouteConsumed) {
                        result.success(null)
                    } else {
                        initialRouteConsumed = true
                        result.success(routeFrom(intent))
                    }
                }
                else -> result.notImplemented()
            }
        }
        launchChannel = launch

        health?.attach(messenger)

        MethodChannel(messenger, PRIVACY_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecure" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(true)
                }
                "setNightMode" -> {
                    result.success(setNightMode(call.arguments as? String))
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, GESTURES_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "setExclusion" -> result.success(setGestureExclusion(call.arguments))
                else -> result.notImplemented()
            }
        }
    }

    /** [[left, top, right, bottom], ...] in pixels of the window; empty clears. */
    private fun setGestureExclusion(arguments: Any?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val rects = ArrayList<Rect>()
        for (item in (arguments as? List<*>).orEmpty()) {
            val edges = (item as? List<*>)?.mapNotNull { (it as? Number)?.toInt() }
            if (edges != null && edges.size == 4) {
                rects.add(Rect(edges[0], edges[1], edges[2], edges[3]))
            }
        }
        window.decorView.systemGestureExclusionRects = rects
        return true
    }

    /**
     * Tells Android 12+ which appearance was chosen in the app. The system
     * remembers it, so the next launch screen already has the right colours.
     */
    private fun setNightMode(mode: String?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return false
        val manager = getSystemService(UiModeManager::class.java) ?: return false
        manager.setApplicationNightMode(
            when (mode) {
                "light" -> UiModeManager.MODE_NIGHT_NO
                "dark" -> UiModeManager.MODE_NIGHT_YES
                // For a single app this means "follow the phone".
                else -> UiModeManager.MODE_NIGHT_AUTO
            }
        )
        return true
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        launchChannel?.setMethodCallHandler(null)
        launchChannel = null
        health?.detach()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val route = routeFrom(intent) ?: return
        // Delivered live; it must not be replayed as the launch route.
        initialRouteConsumed = true
        launchChannel?.invokeMethod("openRoute", route)
    }

    /** The cyclecare:// URI of an explicit route intent, or null. */
    private fun routeFrom(intent: Intent?): String? {
        if (intent == null) return null
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return null
        if (intent.action != HomeWidgetRenderer.ACTION_OPEN_ROUTE) return null
        val data = intent.data ?: return null
        if (data.scheme != "cyclecare") return null
        return data.toString()
    }

    companion object {
        private const val HOME_WIDGET_CHANNEL = "com.lekhanpro.cyclecare/home_widget"
        private const val LAUNCH_CHANNEL = "com.lekhanpro.cyclecare/launch"
        private const val PRIVACY_CHANNEL = "com.lekhanpro.cyclecare/privacy"
        private const val GESTURES_CHANNEL = "com.lekhanpro.cyclecare/gestures"
    }
}

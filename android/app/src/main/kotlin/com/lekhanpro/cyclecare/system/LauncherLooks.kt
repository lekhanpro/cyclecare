package com.lekhanpro.cyclecare.system

import android.app.Activity
import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import com.lekhanpro.cyclecare.R
import com.lekhanpro.cyclecare.relax.RelaxService
import com.lekhanpro.cyclecare.widget.HomeWidgetRenderer

/**
 * One way the app can appear on the home screen: an activity-alias in the
 * manifest with its own icon and name.
 *
 * [alias] is what a launcher remembers an icon by, so none may ever be renamed
 * or removed: an update without it would leave a phone with no icon at all.
 * "MainActivity" is the name the activity itself had up to version 3.0, kept so
 * that icons placed back then stay where they are.
 */
enum class Look(
    val id: String,
    val alias: String,
    val label: Int,
    val icon: Int,
    val discreet: Boolean = false,
) {
    Classic("classic", "MainActivity", R.string.widget_brand, R.mipmap.ic_launcher),
    RoseGlass("rose_glass", "LookRoseGlass", R.string.widget_brand, R.mipmap.icon_rose_glass),
    NightGarden("night_garden", "LookNightGarden", R.string.widget_brand, R.mipmap.icon_night_garden),
    PlumDrop("plum_drop", "LookPlumDrop", R.string.widget_brand, R.mipmap.icon_plum_drop),
    PaperFlower("paper_flower", "LookPaperFlower", R.string.widget_brand, R.mipmap.icon_paper_flower),
    Calendar("calendar", "LookCalendar", R.string.look_calendar, R.mipmap.icon_calendar, discreet = true),
    Notes("notes", "LookNotes", R.string.look_notes, R.mipmap.icon_notes, discreet = true),
    Weather("weather", "LookWeather", R.string.look_weather, R.mipmap.icon_weather, discreet = true),
    Moon("moon", "LookMoon", R.string.look_moon, R.mipmap.icon_moon, discreet = true);

    fun component(context: Context) =
        ComponentName(context.packageName, "com.lekhanpro.cyclecare.$alias")

    /** In the status bar, where our mark would give the app away. As in app_look.dart. */
    val statusIcon: Int
        get() = when (this) {
            Calendar -> R.drawable.ic_stat_calendar
            Notes -> R.drawable.ic_stat_notes
            Weather -> R.drawable.ic_stat_weather
            Moon -> R.drawable.ic_stat_moon
            else -> R.drawable.ic_stat_cyclecare
        }

    companion object {
        fun of(id: String?): Look? = entries.firstOrNull { it.id == id }
    }
}

/**
 * The package manager is where the choice is kept: it survives updates, and it
 * cannot disagree with the icon somebody sees. The order of a change is worked
 * out in Dart (look_switch.dart); this side only refuses to hide the last icon.
 */
object LauncherLooks {
    private const val PREFS = "cyclecare_look"
    private const val CHOSEN = "chosen"

    fun shown(context: Context): List<Look> = Look.entries.filter {
        when (context.packageManager.getComponentEnabledSetting(it.component(context))) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> it == Look.Classic
            else -> false
        }
    }

    /** The last look that was switched on: with two on, the change was cut short. */
    fun chosen(context: Context): Look? =
        Look.of(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(CHOSEN, null))

    fun current(context: Context): Look {
        val shown = shown(context)
        return chosen(context)?.takeIf { it in shown } ?: shown.firstOrNull() ?: Look.Classic
    }

    /** Returns whether [look] is now as asked. */
    fun set(context: Context, look: Look, on: Boolean): Boolean {
        val shown = shown(context)
        if (!on && shown.none { it != look }) return false
        if (on) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().putString(CHOSEN, look.id).commit()
        }
        if ((look in shown) != on) {
            context.packageManager.setComponentEnabledSetting(
                look.component(context),
                if (on) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
        return (look in shown(context)) == on
    }

    /** Everything outside the app that carries its name or picture. */
    fun follow(context: Context) {
        val app = context.applicationContext
        HomeWidgetRenderer.refreshAll(app)
        AppShortcuts.publish(app)
        LogTileService.refresh(app)
        RelaxService.follow(app)
    }

    /**
     * The first screen Android 12 draws, the frame before Flutter's, and the
     * card in the list of recent apps. Older phones still show our mark for a
     * moment as the app opens.
     */
    fun dress(activity: Activity) {
        val look = current(activity)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            activity.splashScreen.setSplashScreenTheme(
                if (look.discreet) R.style.LaunchThemePlain else R.style.LaunchTheme,
            )
        }
        if (look.discreet) activity.window.setBackgroundDrawableResource(R.color.launch_background)
        activity.setTaskDescription(null)
    }

    fun describe(context: Context, from: ActivityManager.TaskDescription?): ActivityManager.TaskDescription {
        val look = current(context)
        val name = context.getString(look.label)
        val color = (from?.primaryColor ?: 0) or (0xFF shl 24)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ActivityManager.TaskDescription.Builder()
                .setLabel(name)
                .setIcon(look.icon)
                .setPrimaryColor(color)
                .build()
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            @Suppress("DEPRECATION")
            ActivityManager.TaskDescription(name, look.icon, color)
        } else {
            @Suppress("DEPRECATION")
            ActivityManager.TaskDescription(name, null, color)
        }
    }
}

/** After an update: an icon is there, and what follows it is up to date. */
class AppUpdatedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        if (LauncherLooks.shown(context).isEmpty()) LauncherLooks.set(context, Look.Classic, on = true)
        LauncherLooks.follow(context)
    }
}

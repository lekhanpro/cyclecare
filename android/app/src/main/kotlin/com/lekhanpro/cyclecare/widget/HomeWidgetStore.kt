package com.lekhanpro.cyclecare.widget

import android.content.Context
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** One pre-rendered day, written by Dart's HomeWidgetSnapshotBuilder. */
data class WidgetEntry(
    val title: String,
    val big: String,
    val subtitle: String,
    val detail: String,
    val phase: String,
)

/** What the widgets draw now. A null [entry] means "show the neutral face". */
data class WidgetState(
    val entry: WidgetEntry?,
    val actionLabel: String?,
)

/**
 * The snapshot lives in its own private SharedPreferences file. It holds only
 * the text Dart decided to show: in discreet mode that is "CycleCare · Tap to
 * open" for every day, so no cycle words are stored here.
 */
object HomeWidgetStore {
    private const val PREFS = "cyclecare_home_widget"
    private const val KEY_SNAPSHOT = "snapshot_json"
    private const val SUPPORTED_VERSION = 1

    fun write(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT, json)
            .apply()
    }

    /** Today's local date, formatted exactly as Dart's homeWidgetDateKey. */
    fun todayKey(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    /**
     * The entry for [dateKey]. A missing, unreadable, newer-schema or stale
     * snapshot yields a null entry, which renders as "Open CycleCare".
     */
    fun read(context: Context, dateKey: String = todayKey()): WidgetState {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_SNAPSHOT, null)
            ?: return WidgetState(null, null)
        return try {
            val root = JSONObject(raw)
            if (root.optInt("version", 0) != SUPPORTED_VERSION) {
                return WidgetState(null, null)
            }
            val action = root.optString("actionLabel", "").ifBlank { null }
            val entries = root.optJSONArray("entries")
            var found: WidgetEntry? = null
            if (entries != null) {
                for (i in 0 until entries.length()) {
                    val item = entries.optJSONObject(i) ?: continue
                    if (item.optString("date", "") != dateKey) continue
                    found = WidgetEntry(
                        title = item.optString("title", ""),
                        big = item.optString("big", ""),
                        subtitle = item.optString("subtitle", ""),
                        detail = item.optString("detail", ""),
                        phase = item.optString("phase", "neutral"),
                    )
                    break
                }
            }
            WidgetState(found, action)
        } catch (e: Exception) {
            WidgetState(null, null)
        }
    }
}

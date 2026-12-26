package com.lekhanpro.cyclecare.widget

import android.content.Context
import com.lekhanpro.cyclecare.system.LauncherLooks
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** Cycle days, 1-based, for the ring. 0 means "not shown". */
data class WidgetRing(
    val day: Int,
    val length: Int,
    val period: Int,
    val fertileFrom: Int,
    val fertileTo: Int,
    val ovulation: Int,
)

/** One pre-rendered day, written by Dart's HomeWidgetSnapshotBuilder. */
data class WidgetEntry(
    val title: String,
    val big: String,
    val subtitle: String,
    val detail: String,
    val phase: String,
    val ring: WidgetRing?,
    /** 13 marks, six days either side of this one. */
    val week: String,
    /** The companion's line. */
    val line: String,
)

data class QuickItem(val id: String, val label: String, val symbol: String)

/** What the widgets draw now. */
data class WidgetState(
    /** Null means there is nothing true to show: draw the plain face. */
    val entry: WidgetEntry? = null,
    val actionLabel: String? = null,
    /**
     * The app lock, the discreet choice or a discreet app icon. True until a
     * snapshot says otherwise, so a failure hides rather than shows.
     */
    val private: Boolean = true,
    /** As in java.util.Calendar. */
    val weekStart: Int = Calendar.MONDAY,
    val quick: List<QuickItem> = emptyList(),
    /** File name of the chosen companion, or null when hidden. */
    val companion: String? = null,
    val companionName: String = "",
)

/**
 * The snapshot lives in its own private SharedPreferences file. It holds only
 * what Dart decided to show: in discreet mode that is a name and "Tap to open"
 * for every day, so no cycle words are stored here.
 */
object HomeWidgetStore {
    private const val PREFS = "cyclecare_home_widget"
    private const val KEY_SNAPSHOT = "snapshot_json"

    /** Version 1 has the words and nothing else. */
    private val SUPPORTED_VERSIONS = 1..2

    fun write(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_SNAPSHOT, json)
            .apply()
    }

    /** Today's local date, formatted exactly as Dart's homeWidgetDateKey. */
    fun todayKey(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    /**
     * The state on [dateKey]. A missing, unreadable, newer or stale snapshot
     * has no entry, which every widget draws as its plain face.
     */
    fun read(context: Context, dateKey: String = todayKey()): WidgetState {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_SNAPSHOT, null)
            ?: return WidgetState()
        return try {
            val root = JSONObject(raw)
            if (root.optInt("version", 0) !in SUPPORTED_VERSIONS) return WidgetState()
            val hidden = root.optBoolean("discreet", true) || LauncherLooks.current(context).discreet
            val pet = root.optJSONObject("companion")
            WidgetState(
                entry = entryFor(root, dateKey),
                actionLabel = root.optString("actionLabel").ifBlank { null },
                private = hidden,
                weekStart = root.optInt("weekStart", Calendar.MONDAY),
                quick = if (hidden) emptyList() else quickItems(root),
                companion = pet?.optString("asset")?.ifBlank { null },
                companionName = pet?.optString("name").orEmpty(),
            )
        } catch (e: Exception) {
            WidgetState()
        }
    }

    private fun entryFor(root: JSONObject, dateKey: String): WidgetEntry? {
        val entries = root.optJSONArray("entries") ?: return null
        for (i in 0 until entries.length()) {
            val item = entries.optJSONObject(i) ?: continue
            if (item.optString("date") != dateKey) continue
            val ring = item.optJSONObject("ring")
            return WidgetEntry(
                title = item.optString("title"),
                big = item.optString("big"),
                subtitle = item.optString("subtitle"),
                detail = item.optString("detail"),
                phase = item.optString("phase", "neutral"),
                ring = ring?.let {
                    WidgetRing(
                        day = it.optInt("day"),
                        length = it.optInt("length"),
                        period = it.optInt("period"),
                        fertileFrom = it.optInt("fertileFrom"),
                        fertileTo = it.optInt("fertileTo"),
                        ovulation = it.optInt("ovulation"),
                    )
                }?.takeIf { it.day > 0 && it.length > 0 },
                week = item.optString("week"),
                line = item.optString("line"),
            )
        }
        return null
    }

    private fun quickItems(root: JSONObject): List<QuickItem> {
        val items = root.optJSONArray("quick") ?: return emptyList()
        return (0 until items.length()).mapNotNull { i ->
            val item = items.optJSONObject(i) ?: return@mapNotNull null
            QuickItem(item.optString("id"), item.optString("label"), item.optString("symbol"))
                .takeIf { it.id.isNotBlank() && it.label.isNotBlank() }
        }
    }
}

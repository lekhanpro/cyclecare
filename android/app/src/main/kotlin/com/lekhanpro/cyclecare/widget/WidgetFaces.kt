package com.lekhanpro.cyclecare.widget

import android.app.PendingIntent
import android.content.Context
import android.graphics.Bitmap
import android.graphics.drawable.Icon
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import com.lekhanpro.cyclecare.R
import com.lekhanpro.cyclecare.system.LauncherLooks
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

/**
 * What each widget looks like at a size.
 *
 * Layouts use only what a launcher can draw: LinearLayout, FrameLayout,
 * TextView, ImageView. Colours are resources wherever they can be, so the
 * launcher picks light or dark by itself.
 */
class WidgetFaces(private val context: Context, private val state: WidgetState) {
    private val look = LauncherLooks.current(context)
    private val name = context.getString(look.label)
    private val entry = state.entry
    private val ring = entry?.ring

    /** Text grows with the phone's setting, so a line needs more room. */
    private val textScale = max(1f, context.resources.configuration.fontScale)

    fun draw(kind: WidgetKind, width: Int, height: Int): RemoteViews {
        if (state.private || entry == null) return plain(kind)
        return when (kind) {
            WidgetKind.Countdown -> countdown(entry, width, height)
            WidgetKind.Overview -> overview(entry, width, height)
            WidgetKind.Ring -> ring(entry, width, height)
            WidgetKind.Week -> week(entry, width, height)
            WidgetKind.QuickLog -> quickLog(width, height)
            WidgetKind.Companion -> companion(entry, width, height)
        }
    }

    private fun views(layout: Int) = RemoteViews(context.packageName, layout)

    /** The whole card is one button that says everything on it. */
    private fun RemoteViews.card(spoken: String, route: String = "home") = apply {
        setContentDescription(android.R.id.background, spoken)
        open(android.R.id.background, HomeWidgetRenderer.openRoute(context, route))
    }

    private fun RemoteViews.open(id: Int, target: PendingIntent) = setOnClickPendingIntent(id, target)

    private fun RemoteViews.text(id: Int, value: String, size: Float? = null) {
        setTextViewText(id, value)
        setViewVisibility(id, if (value.isEmpty()) View.GONE else View.VISIBLE)
        if (size != null) setTextViewTextSize(id, TypedValue.COMPLEX_UNIT_SP, size)
    }

    private fun RemoteViews.show(id: Int, shown: Boolean) =
        setViewVisibility(id, if (shown) View.VISIBLE else View.GONE)

    /** A colour that follows the launcher's appearance where it can. */
    private fun RemoteViews.paint(id: Int, method: String, color: Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setColor(id, method, color)
        } else {
            setInt(id, method, context.getColor(color))
        }
    }

    /** A picture drawn for both appearances, or for the phone's current one. */
    private fun RemoteViews.picture(id: Int, draw: (Context) -> Bitmap) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setIcon(
                id,
                "setImageIcon",
                Icon.createWithBitmap(draw(WidgetArt.appearance(context, night = false))),
                Icon.createWithBitmap(draw(WidgetArt.appearance(context, night = true))),
            )
        } else {
            setImageViewBitmap(id, draw(context))
        }
    }

    private fun sentence(vararg parts: String) = parts.filter { it.isNotBlank() }.joinToString(" ")

    /** Says nothing but the app's name, which is the one on its icon. */
    private fun plain(kind: WidgetKind) = views(R.layout.widget_plain).apply {
        val action = context.getString(R.string.widget_tap_to_open)
        setImageViewResource(R.id.widget_icon, look.icon)
        text(R.id.widget_title, name)
        text(R.id.widget_subtitle, action)
        card("$name. $action", if (kind == WidgetKind.QuickLog) "log" else "home")
    }

    private fun RemoteViews.words(entry: WidgetEntry, bigSize: Float, detail: Boolean) {
        text(R.id.widget_title, entry.title)
        text(R.id.widget_big, entry.big, bigSize)
        text(R.id.widget_subtitle, entry.subtitle)
        text(R.id.widget_detail, if (detail) entry.detail else "")
        paint(R.id.widget_phase_dot, "setColorFilter", phaseColor(entry.phase))
    }

    private fun countdown(entry: WidgetEntry, width: Int, height: Int): RemoteViews {
        val short = height < 100 * textScale
        val layout = if (short) R.layout.widget_countdown_short else R.layout.cyclecare_widget_countdown
        return views(layout).apply {
            words(
                entry,
                bigSize = if (short) 28f else min(64f, height / textScale / 2.9f),
                detail = !short && height >= 170 * textScale,
            )
            if (!short) {
                val bar = ring != null && height >= 120 * textScale
                show(R.id.widget_bar, bar)
                if (bar) picture(R.id.widget_bar) { WidgetArt.bar(it, ring!!, width - 32) }
            }
            card(sentence(entry.title, entry.big, entry.subtitle, entry.detail))
        }
    }

    private fun ring(entry: WidgetEntry, width: Int, height: Int): RemoteViews {
        val cycle = ring ?: return countdown(entry, width, height)
        val beside = width >= height * 1.55f && width >= 150
        val room = height - 20
        // Beside the words it has two fifths of the width.
        val size = min(room, if (beside) (width - 32) * 2 / 5 else width - 20)
        return views(if (beside) R.layout.widget_ring_beside else R.layout.widget_ring).apply {
            drawRing(cycle, size)
            if (beside) {
                val lines = height / textScale
                words(entry, bigSize = if (lines < 90) 20f else min(40f, lines / 4), detail = lines >= 150)
                show(R.id.widget_title, lines >= 60)
            }
            card(sentence(entry.detail, entry.title, entry.big, entry.subtitle))
        }
    }

    private fun RemoteViews.drawRing(cycle: WidgetRing, size: Int) {
        picture(R.id.widget_ring) { WidgetArt.ring(it, cycle, size) }
        text(R.id.widget_ring_day, cycle.day.toString(), max(13f, size / textScale / 3.4f))
        // Too small for a second line below about this.
        text(R.id.widget_ring_label, if (size >= 84 * textScale) context.getString(R.string.widget_day) else "")
    }

    private fun overview(entry: WidgetEntry, width: Int, height: Int): RemoteViews {
        val lines = height / textScale
        val narrow = width < 220
        val tall = lines >= 200
        val roomy = lines >= 265
        if (lines < 96) {
            return if (ring != null) ring(entry, width, height) else countdown(entry, width, height)
        }
        return views(R.layout.cyclecare_widget_overview).apply {
            words(entry, bigSize = if (narrow) 26f else 32f, detail = !narrow || tall)
            val ringSize = if (tall) 92 else min(92, height - 28)
            show(R.id.widget_ring_frame, ring != null && !narrow)
            if (ring != null && !narrow) drawRing(ring, ringSize)

            show(R.id.widget_days, tall)
            if (tall) days(entry, width - 32)

            // Beside the words when there is room, under everything when tall.
            val action = state.actionLabel ?: context.getString(R.string.widget_action_log)
            show(R.id.widget_action, !roomy && width >= 330)
            show(R.id.widget_action_wide, roomy)
            for (id in intArrayOf(R.id.widget_action, R.id.widget_action_wide)) {
                setTextViewText(id, action)
                open(id, HomeWidgetRenderer.openRoute(context, "log"))
            }
            card(sentence(entry.title, entry.big, entry.subtitle, entry.detail))
        }
    }

    private fun week(entry: WidgetEntry, width: Int, height: Int): RemoteViews =
        views(R.layout.widget_week).apply {
            val lines = height / textScale
            text(R.id.widget_title, if (lines >= 100) weekTitle(entry) else "")
            text(R.id.widget_subtitle, if (lines >= 150) entry.detail else "")
            val spoken = days(entry, width - 20)
            card(sentence(weekTitle(entry), spoken))
        }

    private fun weekTitle(entry: WidgetEntry): String =
        if (entry.big.isEmpty()) context.getString(R.string.widget_this_week)
        else sentence(entry.title, entry.big, entry.subtitle)

    /**
     * Fills the row of days: the whole week, or fewer from today on where seven
     * would be too narrow to read. Returns the marks in words.
     */
    private fun RemoteViews.days(entry: WidgetEntry, width: Int): String {
        removeAllViews(R.id.widget_days)
        val today = Calendar.getInstance()
        val shown = (width / (34 * min(1.4f, textScale))).toInt().coerceIn(3, 7)
        val first = (today.clone() as Calendar).apply {
            if (shown == 7) {
                val since = (get(Calendar.DAY_OF_WEEK) - state.weekStart + 7) % 7
                add(Calendar.DAY_OF_YEAR, -since)
            }
        }
        val letter = SimpleDateFormat("EEEEE", Locale.getDefault())
        val whole = SimpleDateFormat("EEEE d", Locale.getDefault())
        val spoken = mutableListOf<String>()
        val offset = if (shown == 7) (today.get(Calendar.DAY_OF_WEEK) - state.weekStart + 7) % 7 else 0
        for (i in 0 until shown) {
            val day = (first.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, i) }
            // The marks run from six days before today to six days after it.
            val mark = entry.week.getOrNull(6 - offset + i) ?: '.'
            val isToday = i == offset
            val cell = views(R.layout.widget_week_day)
            cell.setTextViewText(R.id.widget_day_letter, letter.format(day.time))
            cell.setTextViewText(R.id.widget_day_number, day.get(Calendar.DAY_OF_MONTH).toString())
            val (shape, words) = when (mark.lowercaseChar()) {
                'p' -> R.drawable.widget_mark_period to R.string.widget_says_period
                'e' -> R.drawable.widget_mark_expected to R.string.widget_says_expected
                's' -> R.drawable.widget_mark_spotting to R.string.widget_says_spotting
                'f' -> R.drawable.widget_mark_fertile to R.string.widget_says_fertile
                'o' -> R.drawable.widget_mark_ovulation to R.string.widget_says_ovulation
                else -> 0 to 0
            }
            cell.setImageViewResource(R.id.widget_day_mark, shape)
            cell.show(R.id.widget_day_mark, shape != 0)
            cell.show(R.id.widget_day_today, isToday)
            cell.paint(
                R.id.widget_day_number,
                "setTextColor",
                if (mark.lowercaseChar() == 'p') R.color.widget_on_period else R.color.widget_text_primary,
            )
            // Upper case: something was recorded that day.
            cell.setViewVisibility(
                R.id.widget_day_logged,
                if (mark.isUpperCase() || mark == '+') View.VISIBLE else View.INVISIBLE,
            )
            addView(R.id.widget_days, cell)
            if (words != 0) spoken += "${whole.format(day.time)}, ${context.getString(words)}."
        }
        return spoken.joinToString(" ")
    }

    private fun quickLog(width: Int, height: Int): RemoteViews {
        if (state.quick.isEmpty()) return plain(WidgetKind.QuickLog)
        return views(R.layout.widget_quick).apply {
            val today = HomeWidgetStore.todayKey()
            val waiting = QuickLogStore.waiting(context)[today].orEmpty()
            val marks = QuickLogStore.marks(context, today)

            val labels = height >= 84 * textScale
            val header = height >= 116 * textScale
            text(
                R.id.widget_title,
                if (!header) "" else context.getString(
                    if (waiting.isEmpty()) R.string.widget_quick_title else R.string.widget_quick_saved,
                ),
            )
            val row = if (labels) 50 + 16 * textScale else 48f
            val rows = ((height - 16 - if (header) 24 * textScale else 0f) / row).toInt().coerceIn(1, 3)
            val across = ((width - 16) / (if (labels) 62 * min(1.3f, textScale) else 50f)).toInt().coerceIn(2, 6)
            removeAllViews(R.id.widget_rows)
            for (items in state.quick.take(rows * across).chunked(across)) {
                val line = views(R.layout.widget_quick_row)
                for (item in items) line.addView(R.id.widget_row, choice(item, labels, item.id in waiting, item.id in marks))
                addView(R.id.widget_rows, line)
            }
            card(context.getString(R.string.widget_quick_title), "log")
        }
    }

    private fun choice(item: QuickItem, label: Boolean, waiting: Boolean, filed: Boolean): RemoteViews {
        val on = waiting || filed
        return views(R.layout.widget_quick_item).apply {
            setImageViewResource(R.id.widget_symbol, symbol(item.symbol))
            text(R.id.widget_label, if (label) item.label else "")
            show(R.id.widget_tick, on)
            setInt(R.id.widget_choice, "setBackgroundResource", if (on) R.drawable.widget_choice_on else R.drawable.widget_choice)
            setContentDescription(
                R.id.widget_choice,
                context.getString(
                    when {
                        filed -> R.string.widget_quick_says_filed
                        waiting -> R.string.widget_quick_says_on
                        else -> R.string.widget_quick_says_off
                    },
                    item.label,
                ),
            )
            // What is in the records already is changed in the app, where a
            // stray tap can be seen and undone.
            open(
                R.id.widget_choice,
                if (filed) HomeWidgetRenderer.openRoute(context, "log") else QuickLogReceiver.tap(context, item.id),
            )
        }
    }

    /** Exported from the app's own symbols by tool/symbols/export_android.py. */
    private fun symbol(name: String): Int =
        context.resources.getIdentifier("symbol_$name", "drawable", context.packageName)
            .takeIf { it != 0 } ?: R.drawable.ic_shortcut_log

    private fun companion(entry: WidgetEntry, width: Int, height: Int): RemoteViews {
        val still = state.companion?.let { WidgetArt.companion(context, it) } ?: return plain(WidgetKind.Companion)
        val beside = width >= height * 1.35f
        val lines = height / textScale
        return views(if (beside) R.layout.widget_companion_beside else R.layout.widget_companion).apply {
            setImageViewBitmap(R.id.widget_still, still)
            val line = entry.line
            text(R.id.widget_title, if (line.isEmpty() || beside && lines >= 110) state.companionName else "")
            text(R.id.widget_subtitle, if (beside || lines >= 130) line else "", if (lines < 70) 13f else 15f)
            setInt(R.id.widget_subtitle, "setMaxLines", if (beside) (lines / 24).toInt().coerceIn(2, 5) else 2)
            card(sentence("${state.companionName}.", line))
        }
    }

    private fun phaseColor(phase: String): Int = when (phase) {
        "menstrual" -> R.color.widget_phase_menstrual
        "follicular" -> R.color.widget_phase_follicular
        "ovulation" -> R.color.widget_phase_ovulation
        "luteal" -> R.color.widget_phase_luteal
        else -> R.color.widget_phase_neutral
    }
}

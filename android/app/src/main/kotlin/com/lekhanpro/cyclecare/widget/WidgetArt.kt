package com.lekhanpro.cyclecare.widget

import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import com.lekhanpro.cyclecare.R
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** The pictures a widget cannot be given as views. */
object WidgetArt {
    /** Enough for a sharp ring, and small enough to hand to a launcher. */
    private const val LARGEST = 360

    /** [context] in one appearance, whatever the phone or the app is set to. */
    fun appearance(context: Context, night: Boolean): Context {
        val config = Configuration(context.resources.configuration)
        config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            (if (night) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO)
        return context.createConfigurationContext(config)
    }

    /**
     * The cycle as a ring from the top, clockwise: recorded or expected period
     * days, the estimated fertile days when they are shown, and today.
     */
    fun ring(context: Context, ring: WidgetRing, dp: Int): Bitmap {
        val size = min(LARGEST, max(48, (dp * context.resources.displayMetrics.density).toInt()))
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val width = size * 0.092f
        val inset = width * 0.85f
        val box = RectF(inset, inset, size - inset, size - inset)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = width
            strokeCap = Paint.Cap.ROUND
        }
        val step = 360f / ring.length
        val radius = box.width() / 2
        // How much of the circle a round end covers.
        val cap = Math.toDegrees((width / 2 / radius).toDouble()).toFloat()

        fun days(from: Int, to: Int, color: Int) {
            if (from <= 0 || to < from) return
            paint.color = context.getColor(color)
            val start = -90 + (from - 1) * step + cap
            val sweep = max(0.1f, (min(to, ring.length) - from + 1) * step - cap * 2)
            canvas.drawArc(box, start, sweep, false, paint)
        }

        paint.color = context.getColor(R.color.widget_ring_track)
        canvas.drawOval(box, paint)
        days(1, ring.period, R.color.widget_mark_period)
        days(ring.fertileFrom, ring.fertileTo, R.color.widget_mark_fertile)
        days(ring.ovulation, ring.ovulation, R.color.widget_mark_ovulation)

        // A line of light along the inner edge, as on the ring in the app.
        paint.strokeWidth = max(1f, size * 0.006f)
        paint.color = context.getColor(R.color.widget_glass_sheen)
        val inner = RectF(box).apply { inset(width * 0.42f, width * 0.42f) }
        canvas.drawArc(inner, 150f, 130f, false, paint)

        val angle = Math.toRadians((-90 + (min(ring.day, ring.length) - 0.5f) * step).toDouble())
        val x = size / 2f + radius * cos(angle).toFloat()
        val y = size / 2f + radius * sin(angle).toFloat()
        paint.style = Paint.Style.FILL
        paint.color = context.getColor(R.color.widget_ring_marker_edge)
        canvas.drawCircle(x, y, width * 0.78f, paint)
        paint.color = context.getColor(R.color.widget_ring_marker)
        canvas.drawCircle(x, y, width * 0.56f, paint)
        return bitmap
    }

    /** The same cycle along a line. */
    fun bar(context: Context, ring: WidgetRing, widthDp: Int): Bitmap {
        val density = min(3f, context.resources.displayMetrics.density)
        val w = max(48, (widthDp * density).toInt())
        val h = (14 * density).toInt()
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val half = 3 * density
        val middle = h / 2f
        val margin = middle
        val step = (w - margin * 2) / ring.length

        fun days(from: Int, to: Int, color: Int) {
            if (from <= 0 || to < from) return
            paint.color = context.getColor(color)
            canvas.drawRoundRect(
                margin + (from - 1) * step, middle - half,
                margin + min(to, ring.length) * step, middle + half, half, half, paint,
            )
        }
        days(1, ring.length, R.color.widget_ring_track)
        days(1, ring.period, R.color.widget_mark_period)
        days(ring.fertileFrom, ring.fertileTo, R.color.widget_mark_fertile)
        days(ring.ovulation, ring.ovulation, R.color.widget_mark_ovulation)
        val x = margin + (min(ring.day, ring.length) - 0.5f) * step
        paint.color = context.getColor(R.color.widget_ring_marker_edge)
        canvas.drawCircle(x, middle, half * 2f, paint)
        paint.color = context.getColor(R.color.widget_ring_marker)
        canvas.drawCircle(x, middle, half * 1.45f, paint)
        return bitmap
    }

    /** The still the app itself shows, from Flutter's assets. */
    fun companion(context: Context, asset: String): Bitmap? = try {
        // The name comes from our own snapshot; still, it may only be a name.
        require(asset.all { it.isLetterOrDigit() })
        context.assets.open("flutter_assets/assets/pets/still/$asset.webp").use {
            BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = 2 })
        }
    } catch (e: Exception) {
        null
    }
}

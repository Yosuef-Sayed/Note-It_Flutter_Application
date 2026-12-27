package com.codejoint.noteit.widgets

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF

/** Small white pictures; the widget gives them their colour. */
internal object Shapes {
    fun ring(context: Context, sizeDp: Int, strokeDp: Float, fraction: Float): Bitmap {
        val d = context.resources.displayMetrics.density
        val size = (sizeDp * d).toInt().coerceIn(1, 420)
        val stroke = strokeDp * d
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        if (fraction <= 0f) return bitmap
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            style = Paint.Style.STROKE
            strokeWidth = stroke
            strokeCap = Paint.Cap.ROUND
        }
        val inset = stroke / 2 + d
        val box = RectF(inset, inset, size - inset, size - inset)
        Canvas(bitmap).drawArc(box, -90f, 360f * fraction.coerceAtMost(1f), false, paint)
        return bitmap
    }

    /** A bar standing on the ground. An empty day is a dot. */
    fun bar(context: Context, fraction: Float): Bitmap {
        val d = context.resources.displayMetrics.density
        val w = (10 * d).toInt().coerceAtLeast(1)
        val h = (42 * d).toInt().coerceAtLeast(1)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
        val top = h - (w + (h - w) * fraction.coerceIn(0f, 1f))
        Canvas(bitmap).drawRoundRect(RectF(0f, top, w.toFloat(), h.toFloat()), w / 2f, w / 2f, paint)
        return bitmap
    }
}

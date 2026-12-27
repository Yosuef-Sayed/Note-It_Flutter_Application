package com.codejoint.noteit.widgets

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import com.codejoint.noteit.MainActivity
import com.codejoint.noteit.R
import com.codejoint.noteit.widgets.WidgetData.Palette
import java.time.LocalDate
import java.time.ZoneId

/** Size of a widget in portrait, in dp. */
class WidgetSize(val width: Int, val height: Int)

abstract class NoteItWidget : AppWidgetProvider() {
    protected abstract fun Painter.paint(size: WidgetSize)

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val data = WidgetData.load(context)
        for (id in ids) manager.updateAppWidget(id, views(context, data, sizeOf(manager.getAppWidgetOptions(id))))
        WidgetClock.schedule(context)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        manager.updateAppWidget(id, views(context, WidgetData.load(context), sizeOf(options)))
    }

    private fun sizeOf(options: Bundle) = WidgetSize(
        options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 160,
        options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 160,
    )

    internal fun views(context: Context, data: WidgetData?, size: WidgetSize): RemoteViews {
        val today = data?.today
        // Nothing written yet, or too long ago to be true.
        if (data == null || today == null) {
            return RemoteViews(context.packageName, R.layout.widget_start).apply {
                setOnClickPendingIntent(R.id.start, open(context, "today"))
            }
        }
        return Painter(context, data, today).also { it.paint(size) }.views
    }

    companion object {
        val all = mapOf(
            "today" to TodayWidget::class.java,
            "upcoming" to UpcomingWidget::class.java,
            "capture" to CaptureWidget::class.java,
            "progress" to ProgressWidget::class.java,
            "day" to DayWidget::class.java,
        )

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            for (type in all.values) {
                val ids = manager.getAppWidgetIds(ComponentName(context, type))
                if (ids.isNotEmpty()) type.getDeclaredConstructor().newInstance().onUpdate(context, manager, ids)
            }
        }

        /** Opens a screen of the app. The data tells one tap from another. */
        fun open(context: Context, link: String): PendingIntent = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java)
                .setAction(MainActivity.ACTION_OPEN)
                .setData(Uri.parse("noteit://open/$link"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}

/** Turns the page at midnight, and when the clock or the language changes. */
class WidgetClock : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        NoteItWidget.updateAll(context)
        schedule(context)
    }

    companion object {
        fun schedule(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            if (NoteItWidget.all.values.all { manager.getAppWidgetIds(ComponentName(context, it)).isEmpty() }) return
            val midnight = LocalDate.now().plusDays(1).atStartOfDay(ZoneId.systemDefault()).toInstant().toEpochMilli()
            val intent = PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, WidgetClock::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            // Doesn't wake the phone: it's in time when the screen comes on.
            context.getSystemService(AlarmManager::class.java).set(AlarmManager.RTC, midnight + 2000, intent)
        }
    }
}

/** Fills a layout with the data, in the colours of both system themes. */
class Painter(val context: Context, val data: WidgetData, val today: WidgetData.Day) {
    lateinit var views: RemoteViews
        private set

    private val isNight =
        context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
    private val direction = if (data.rtl) View.LAYOUT_DIRECTION_RTL else View.LAYOUT_DIRECTION_LTR

    fun layout(id: Int, link: String) {
        views = RemoteViews(context.packageName, id)
        views.setInt(R.id.content, "setLayoutDirection", direction)
        views.tint(R.id.bg) { background }
        views.setOnClickPendingIntent(android.R.id.background, NoteItWidget.open(context, link))
    }

    /** The app's own words follow its language, whatever they begin with. */
    private val mark = if (data.rtl) "\u200F" else "\u200E"

    fun text(id: Int, value: String, color: Palette.() -> Int) = views.text(id, mark + value, color)
    fun tint(id: Int, color: Palette.() -> Int) = views.tint(id, color)

    private fun RemoteViews.text(id: Int, value: String, color: Palette.() -> Int) {
        setTextViewText(id, value)
        if (Build.VERSION.SDK_INT >= 31) {
            setColorInt(id, "setTextColor", data.light.color(), data.dark.color())
        } else {
            setTextColor(id, if (isNight) data.dark.color() else data.light.color())
        }
    }

    /** The drawables are white; this gives them their colour. */
    private fun RemoteViews.tint(id: Int, color: Palette.() -> Int) {
        val light = data.light.color()
        val dark = data.dark.color()
        if (Build.VERSION.SDK_INT >= 31) {
            setColorInt(id, "setColorFilter", light.opaque(), dark.opaque())
        } else {
            setInt(id, "setColorFilter", (if (isNight) dark else light).opaque())
        }
        setInt(id, "setImageAlpha", light ushr 24)
    }

    fun ring(sizeDp: Int, strokeDp: Float) {
        views.setImageViewBitmap(R.id.ring_track, Shapes.ring(context, sizeDp, strokeDp, 1f))
        views.setImageViewBitmap(R.id.ring_arc, Shapes.ring(context, sizeDp, strokeDp, today.progress))
        tint(R.id.ring_track) { line }
        tint(R.id.ring_arc) { accent }
    }

    fun section(title: String) {
        val v = RemoteViews(context.packageName, R.layout.widget_section)
        v.text(R.id.section, mark + title) { accent }
        views.addView(R.id.rows, v)
    }

    /** [brief] leaves the time out, so the name has room. */
    fun row(item: WidgetData.Item, brief: Boolean = false) {
        val v = RemoteViews(context.packageName, R.layout.widget_row)
        v.setImageViewResource(
            R.id.row_mark,
            when {
                item.done -> R.drawable.widget_done
                item.kind == "event" -> R.drawable.widget_event
                item.kind == "routine" -> R.drawable.widget_routine
                else -> R.drawable.widget_open
            },
        )
        v.tint(R.id.row_mark) {
            when {
                item.done -> soft
                item.priority == 3 -> danger
                item.priority == 2 -> warning
                else -> accent
            }
        }
        v.text(R.id.row_title, item.title) { if (item.done) soft else ink }
        if (brief) {
            v.setViewVisibility(R.id.row_when, View.GONE)
        } else {
            v.text(R.id.row_when, mark + item.time.ifEmpty { item.streak }) { if (item.late) danger else soft }
        }
        v.setOnClickPendingIntent(R.id.row, NoteItWidget.open(context, "task/${item.id}"))
        views.addView(R.id.rows, v)
    }

    fun empty(message: String) {
        views.setViewVisibility(R.id.empty, View.VISIBLE)
        text(R.id.empty, message) { soft }
    }

    fun week() {
        val most = data.week.maxOf { it.done }.coerceAtLeast(1)
        data.week.forEachIndexed { i, d ->
            val (bar, label) = bars[i]
            val isToday = i == data.week.lastIndex
            views.setImageViewBitmap(bar, Shapes.bar(context, d.done / most.toFloat()))
            tint(bar) { if (isToday) accent else accent.faded() }
            text(label, d.letter) { if (isToday) ink else soft }
        }
    }

    private fun Int.opaque() = this or (0xFF shl 24)
    private fun Int.faded() = (this and 0xFFFFFF) or ((this ushr 24) * 45 / 100 shl 24)

    private companion object {
        val bars = listOf(
            R.id.bar0 to R.id.bar0_label,
            R.id.bar1 to R.id.bar1_label,
            R.id.bar2 to R.id.bar2_label,
            R.id.bar3 to R.id.bar3_label,
            R.id.bar4 to R.id.bar4_label,
            R.id.bar5 to R.id.bar5_label,
            R.id.bar6 to R.id.bar6_label,
        )
    }
}

private const val HEADING = 66 // Heading and margins of widget_list.
private const val ROW = 34
private const val SECTION = 28
private const val BARS = 64

class TodayWidget : NoteItWidget() {
    override fun Painter.paint(size: WidgetSize) {
        layout(R.layout.widget_list, "today")
        text(R.id.day, "${today.number}") { accent }
        val narrow = size.width < 200
        text(R.id.title, if (narrow) today.short else today.weekday) { ink }
        text(R.id.summary, today.summary) { soft }
        if (narrow) views.setViewVisibility(R.id.ring, View.GONE) else ring(36, 5f)
        val room = (size.height - HEADING) / ROW
        if (today.items.isEmpty()) empty(data.label("free_body")) else today.items.take(room).forEach { row(it, narrow) }
    }
}

class UpcomingWidget : NoteItWidget() {
    override fun Painter.paint(size: WidgetSize) {
        layout(R.layout.widget_list, "calendar")
        views.setViewVisibility(R.id.ring, View.GONE)
        views.setViewVisibility(R.id.day, View.GONE)
        text(R.id.title, data.label("upcoming")) { ink }
        text(R.id.summary, today.title) { soft }
        val room = (size.height - HEADING) / ROW
        if (today.next.isEmpty()) empty(data.label("nothing_next_body")) else today.next.take(room).forEach { row(it) }
    }
}

class CaptureWidget : NoteItWidget() {
    override fun Painter.paint(size: WidgetSize) {
        layout(R.layout.widget_capture, "today")
        for (b in buttons) {
            val main = b.name == "voice"
            tint(b.pill) { if (main) accent else accent.soft() }
            tint(b.icon) { if (main) onAccent else accent }
            text(b.label, data.label(b.name)) { ink }
            views.setViewVisibility(b.label, if (size.height < 84) View.GONE else View.VISIBLE)
            views.setContentDescription(b.button, data.label(b.name))
            views.setOnClickPendingIntent(b.button, open(context, b.link))
        }
    }

    private fun Int.soft() = (this and 0xFFFFFF) or ((this ushr 24) * 16 / 100 shl 24)

    private class Button(val name: String, val link: String, val button: Int, val pill: Int, val icon: Int, val label: Int)

    private companion object {
        val buttons = listOf(
            Button("voice", "capture", R.id.voice, R.id.voice_pill, R.id.voice_icon, R.id.voice_label),
            Button("note", "note", R.id.note, R.id.note_pill, R.id.note_icon, R.id.note_label),
            Button("task", "task", R.id.task, R.id.task_pill, R.id.task_icon, R.id.task_label),
            Button("scan", "scan", R.id.scan, R.id.scan_pill, R.id.scan_icon, R.id.scan_label),
        )
    }
}

class ProgressWidget : NoteItWidget() {
    override fun Painter.paint(size: WidgetSize) {
        layout(R.layout.widget_progress, "today")
        ring(110, 11f)
        text(R.id.day, "${today.total - today.open}/${today.total}") { ink }
        text(R.id.summary, data.label("today")) { soft }
        val wide = size.width >= 220
        views.setViewVisibility(R.id.week, if (wide) View.VISIBLE else View.GONE)
        if (wide) {
            text(R.id.title, data.label("week")) { ink }
            week()
            views.setViewVisibility(R.id.focus, if (today.focus > 0) View.VISIBLE else View.GONE)
            text(R.id.focus, "${data.label("focus")}: ${today.focus} ${data.label("minutes")}") { soft }
        }
    }
}

/** Part of Genius: the whole day in one place. */
class DayWidget : NoteItWidget() {
    override fun Painter.paint(size: WidgetSize) {
        if (!data.pro) {
            layout(R.layout.widget_list, "plans")
            views.setViewVisibility(R.id.ring, View.GONE)
            views.setViewVisibility(R.id.day, View.GONE)
            text(R.id.title, data.label("my_day")) { ink }
            text(R.id.summary, data.label("pro_title")) { accent }
            empty(data.label("pro_body"))
            return
        }
        layout(R.layout.widget_list, "today")
        text(R.id.day, "${today.number}") { accent }
        text(R.id.title, today.weekday) { ink }
        text(R.id.summary, today.summary) { soft }
        ring(36, 5f)
        var room = size.height - HEADING
        if (room >= BARS + 3 * ROW) {
            views.setViewVisibility(R.id.week, View.VISIBLE)
            week()
            room -= BARS
        }
        val (habits, tasks) = today.items.partition { it.kind == "routine" }
        val parts = listOf(
            data.label("today") to tasks,
            data.label("habits") to habits,
            data.label("upcoming") to today.next,
        ).filter { it.second.isNotEmpty() }
        // One row each in turn, until the space or the items run out.
        val counts = IntArray(parts.size)
        do {
            var added = false
            for (i in parts.indices) {
                val cost = if (counts[i] == 0) SECTION + ROW else ROW
                if (counts[i] < parts[i].second.size && cost <= room) {
                    counts[i]++
                    room -= cost
                    added = true
                }
            }
        } while (added)
        parts.forEachIndexed { i, (title, items) ->
            if (counts[i] > 0) section(title)
            items.take(counts[i]).forEach { row(it) }
        }
        if (parts.isEmpty()) empty(data.label("free_body"))
    }
}

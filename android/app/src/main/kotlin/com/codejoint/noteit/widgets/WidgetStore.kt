package com.codejoint.noteit.widgets

import android.content.Context
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.File
import java.time.LocalDate

/**
 * What the app wrote for the widgets (see `widget_data.dart`): the next days,
 * worked out and worded, so a widget is right without the app running.
 */
class WidgetData private constructor(private val json: JSONObject) {
    val rtl = json.optBoolean("rtl")
    val pro = json.optBoolean("pro")
    val light = Palette(json.getJSONObject("light"))
    val dark = Palette(json.getJSONObject("dark"))
    private val labels = json.getJSONObject("labels")
    fun label(key: String): String = labels.optString(key)

    /** Today, or null when the app hasn't been opened for two weeks. */
    val today: Day? by lazy {
        val key = LocalDate.now().toString()
        json.getJSONArray("days").objects().firstOrNull { it.optString("date") == key }?.let(::Day)
    }

    /** The seven days up to today, oldest first. */
    val week: List<Stats> by lazy {
        val today = LocalDate.now().toString()
        (json.getJSONArray("past").objects() + json.getJSONArray("days").objects())
            .map(::Stats)
            .filter { it.date <= today }
            .takeLast(7)
    }

    class Palette(json: JSONObject) {
        val background = json.getLong("background").toInt()
        val ink = json.getLong("ink").toInt()
        val soft = json.getLong("soft").toInt()
        val line = json.getLong("line").toInt()
        val accent = json.getLong("accent").toInt()
        val onAccent = json.getLong("onAccent").toInt()
        val warning = json.getLong("warning").toInt()
        val danger = json.getLong("danger").toInt()
    }

    open class Stats(json: JSONObject) {
        /** yyyy-MM-dd, which also sorts by date. */
        val date: String = json.optString("date")
        val letter: String = json.optString("letter")
        val done = json.optInt("done")
        val focus = json.optInt("focus")
    }

    class Day(json: JSONObject) : Stats(json) {
        val number = json.optInt("day")
        val weekday: String = json.optString("weekday")
        val short: String = json.optString("short")
        val title: String = json.optString("title")
        val summary: String = json.optString("summary")
        val open = json.optInt("open")
        val total = json.optInt("total")
        val items = json.getJSONArray("items").objects().map(::Item)
        val next = json.getJSONArray("next").objects().map(::Item)
        val progress get() = if (total == 0) 0f else (total - open) / total.toFloat()
    }

    class Item(json: JSONObject) {
        val id: String = json.optString("id")
        val title: String = json.optString("title")
        val time: String = json.optString("when")
        val streak: String = json.optString("streak")
        val kind: String = json.optString("kind")
        val priority = json.optInt("priority")
        val done = json.optBoolean("done")
        val late = json.optBoolean("late")
    }

    companion object {
        private const val VERSION = 1
        private fun file(context: Context) = File(context.filesDir, "widgets.json")

        /** Replaces the file in one step: a widget never reads half of it. */
        @Synchronized
        fun save(context: Context, json: String) {
            val part = File(context.filesDir, "widgets.json.part")
            part.writeText(json)
            part.renameTo(file(context))
        }

        fun load(context: Context): WidgetData? = try {
            JSONObject(file(context).readText()).takeIf { it.optInt("version") == VERSION }?.let(::WidgetData)
        } catch (_: java.io.IOException) {
            null // The app hasn't been opened yet.
        } catch (_: JSONException) {
            null
        }
    }
}

private fun JSONArray.objects(): List<JSONObject> = (0 until length()).map(::getJSONObject)

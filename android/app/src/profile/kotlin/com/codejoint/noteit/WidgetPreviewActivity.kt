package com.codejoint.noteit

import android.app.Activity
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import com.codejoint.noteit.widgets.NoteItWidget
import com.codejoint.noteit.widgets.WidgetData
import com.codejoint.noteit.widgets.WidgetSize
import java.io.File

/**
 * Only in test builds: draws the real widgets, and saves a picture of each,
 * from a file with sample data (tool/widget_sample.dart makes one).
 */
class WidgetPreviewActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val folder = getExternalFilesDir(null)!!
        val name = intent.getStringExtra("data") ?: "sample"
        WidgetData.save(this, File(folder, "$name.json").readText())
        val data = WidgetData.load(this)
        val only = intent.getStringExtra("only")
        val light = intent.getBooleanExtra("light", false)
        val night = if (light) Configuration.UI_MODE_NIGHT_NO else Configuration.UI_MODE_NIGHT_YES
        val themed = createConfigurationContext(Configuration(resources.configuration).apply { uiMode = night })
        val look = if (light) "light" else "dark"
        val d = resources.displayMetrics.density
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(0, (40 * d).toInt(), 0, (40 * d).toInt())
            setBackgroundColor(0xFF7C8FA6.toInt())
        }
        for ((kind, w, h) in sizes.filter { only == null || it.first in only.split(',') }) {
            val widget = NoteItWidget.all.getValue(kind).getDeclaredConstructor().newInstance()
            val view = widget.views(themed, data, WidgetSize(w, h)).apply(themed, FrameLayout(themed))
            val params = LinearLayout.LayoutParams((w * d).toInt(), (h * d).toInt())
            params.bottomMargin = (14 * d).toInt()
            column.addView(view, params)
            view.post { save(view, File(folder, "$name-$look-$kind-${w}x$h.png")) }
        }
        setContentView(ScrollView(this).apply { addView(column) })
    }

    private fun save(view: View, file: File) {
        val bitmap = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
        view.draw(Canvas(bitmap))
        file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    private companion object {
        val sizes = listOf(
            Triple("today", 158, 160),
            Triple("today", 260, 240),
            Triple("upcoming", 330, 160),
            Triple("capture", 330, 90),
            Triple("capture", 250, 64),
            Triple("progress", 150, 150),
            Triple("progress", 330, 150),
            Triple("day", 330, 480),
        )
    }
}

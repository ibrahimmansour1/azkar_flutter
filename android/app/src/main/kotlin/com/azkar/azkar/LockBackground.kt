package com.azkar.azkar

import android.content.Context
import android.graphics.*
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.view.View
import android.widget.FrameLayout
import android.widget.ImageView
import java.io.File
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/** خلفية شاشات القفل (الذكر والورد): تدرج + نقش اختياري أو صورة من الجهاز + تعتيم. تُضبط من إعدادات Flutter. */
object LockBackground {
    fun apply(c: Context, root: FrameLayout, gd: Int, gm: Int) {
        val colors = NativeSettings.lockColors(c)
        val g = if (colors.size >= 2) colors else intArrayOf(gd, gm)
        root.background = GradientDrawable(GradientDrawable.Orientation.TR_BL, g)
        val img = NativeSettings.lockImage(c)
        var drewImage = false
        if (NativeSettings.lockBgId(c) == "image" && img.isNotEmpty() && File(img).exists()) {
            try {
                val bmp = BitmapFactory.decodeFile(img)
                if (bmp != null) {
                    val iv = ImageView(c).apply { scaleType = ImageView.ScaleType.CENTER_CROP; setImageBitmap(bmp) }
                    root.addView(iv, FrameLayout.LayoutParams(-1, -1))
                    drewImage = true
                }
            } catch (_: Throwable) {}
        }
        val pat = NativeSettings.lockPattern(c)
        if (!drewImage && pat != "none") {
            val v = View(c); v.background = PatternDrawable(pat, Color.argb(46, 255, 255, 255))
            root.addView(v, FrameLayout.LayoutParams(-1, -1))
        }
        val dim = NativeSettings.lockDim(c)
        if (dim > 0 || drewImage) {
            val v = View(c); v.setBackgroundColor(Color.argb(((if (drewImage) maxOf(dim, 25) else dim) * 255 / 100), 0, 0, 0))
            root.addView(v, FrameLayout.LayoutParams(-1, -1))
        }
    }
}

/** نقوش بسيطة مرسومة بالكود (بدون ملفات صور). */
class PatternDrawable(private val kind: String, private val color: Int) : Drawable() {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = this@PatternDrawable.color }
    override fun draw(cv: Canvas) {
        val w = bounds.width().toFloat(); val h = bounds.height().toFloat()
        when (kind) {
            "stars" -> {
                val r = java.util.Random(7)
                for (i in 0 until 70) {
                    val x = r.nextFloat() * w; val y = r.nextFloat() * h * .8f
                    p.alpha = 60 + r.nextInt(150)
                    cv.drawCircle(x, y, 1.2f + r.nextFloat() * 2.2f, p)
                }
                p.alpha = 255
                cv.drawCircle(w * .8f, h * .12f, 34f, p.apply { alpha = 70 })
            }
            "geo" -> {
                p.style = Paint.Style.STROKE; p.strokeWidth = 2f
                val s = 110f
                var y = 0f
                while (y < h + s) { var x = 0f
                    while (x < w + s) { star(cv, x, y, s * .42f); x += s }
                    y += s }
                p.style = Paint.Style.FILL
            }
            "dunes" -> {
                p.style = Paint.Style.FILL
                for (k in 0 until 4) {
                    val path = Path(); val base = h * (.55f + k * .13f)
                    path.moveTo(0f, h)
                    var x = 0f
                    while (x <= w) { path.lineTo(x, base + (sin((x / w * 2.2f + k) * PI).toFloat()) * 40f); x += 12f }
                    path.lineTo(w, h); path.close()
                    p.alpha = 22 + k * 10; cv.drawPath(path, p)
                }
                p.alpha = 255
            }
            "rays" -> {
                p.style = Paint.Style.FILL
                val cx = w / 2; val cy = h * .28f
                for (i in 0 until 24) {
                    val a1 = i * (2 * PI / 24); val a2 = a1 + PI / 48
                    val path = Path(); path.moveTo(cx, cy)
                    path.lineTo(cx + cos(a1).toFloat() * h * 1.4f, cy + sin(a1).toFloat() * h * 1.4f)
                    path.lineTo(cx + cos(a2).toFloat() * h * 1.4f, cy + sin(a2).toFloat() * h * 1.4f)
                    path.close(); p.alpha = 40; cv.drawPath(path, p)
                }
                p.alpha = 255
            }
        }
    }
    private fun star(cv: Canvas, cx: Float, cy: Float, r: Float) {
        val path = Path()
        for (i in 0 until 16) {
            val rr = if (i % 2 == 0) r else r * .62f
            val a = i * PI / 8
            val x = cx + cos(a).toFloat() * rr; val y = cy + sin(a).toFloat() * rr
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close(); cv.drawPath(path, p)
    }
    override fun setAlpha(a: Int) {}
    override fun setColorFilter(f: ColorFilter?) {}
    @Deprecated("Deprecated in Java") override fun getOpacity() = PixelFormat.TRANSLUCENT
}

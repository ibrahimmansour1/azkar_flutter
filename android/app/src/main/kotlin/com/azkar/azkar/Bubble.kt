package com.azkar.azkar

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.*
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.TextView

/**
 * فقاعة عائمة بدل البوب أب الثابت:
 *  - ضغطة = عدّة (أو فتح الدعاء) • ضغطة مطوّلة = إظهار نص الذكر
 *  - اسحبها لأي مكان؛ اسحبها لعلامة ✕ في الأسفل = تخطي
 *  - الشكل (دائرة / مربع دائري / مربع) والحجم واللون والشفافية من الإعدادات، والموضع يُحفظ.
 */
class FloatingBubble(
    private val ctx: Context,
    private val hint: String,
    private var target: Int,            // 0 = بدون عدّاد (دعاء)
    private val onTap: () -> Unit,
    private val onSkip: () -> Unit,
) {
    private val wm = ctx.getSystemService(WindowManager::class.java)
    private val dm = ctx.resources.displayMetrics
    private val dp = dm.density
    private val sizePx = (NativeSettings.bubbleSize(ctx) * dp).toInt()
    private val h = Handler(Looper.getMainLooper())
    private var count = 0
    private var done = false
    private var trash: View? = null
    private var hintView: View? = null
    private var removed = false
    private val lp = WindowManager.LayoutParams(
        sizePx, sizePx, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
        PixelFormat.TRANSLUCENT,
    ).apply { gravity = Gravity.TOP or Gravity.START }

    val view: View = BubbleView(ctx)

    fun show() {
        val sx = NativeSettings.bubbleX(ctx); val sy = NativeSettings.bubbleY(ctx)
        lp.x = if (sx >= 0) sx.coerceIn(0, dm.widthPixels - sizePx) else dm.widthPixels - sizePx - (10 * dp).toInt()
        lp.y = if (sy >= 0) sy.coerceIn(0, dm.heightPixels - sizePx) else (dm.heightPixels * 0.3f).toInt()
        wm.addView(view, lp)
        h.postDelayed({ if (!removed) onSkip() }, 120_000) // يختفي تلقائيًا بعد دقيقتين
    }

    fun increment() {
        if (done) return
        count++
        if (target > 0 && count >= target) done = true
        view.invalidate()
    }

    val isDone get() = done
    val counted get() = count

    fun dismiss() {
        if (removed) return
        removed = true
        h.removeCallbacksAndMessages(null)
        hideTrash(); hideHint()
        runCatching { wm.removeView(view) }
    }

    // ---------- النص عند الضغط المطوّل ----------
    private fun showHint() {
        hideHint()
        val tv = TextView(ctx).apply {
            text = hint.take(220); setTextColor(Color.WHITE); textSize = 15f; gravity = Gravity.CENTER
            layoutDirection = View.LAYOUT_DIRECTION_RTL; setLineSpacing(0f, 1.2f)
            setPadding((14 * dp).toInt(), (10 * dp).toInt(), (14 * dp).toInt(), (10 * dp).toInt())
            background = GradientDrawable().apply { setColor(Color.parseColor("#EE083D2E")); cornerRadius = 18 * dp }
        }
        val below = lp.y + sizePx + (8 * dp).toInt() + (140 * dp).toInt() < dm.heightPixels
        val l = WindowManager.LayoutParams(
            (dm.widthPixels - 40 * dp).toInt(), WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = if (below) lp.y + sizePx + (8 * dp).toInt() else (lp.y - 130 * dp).toInt().coerceAtLeast(0)
        }
        runCatching { wm.addView(tv, l); hintView = tv }
        h.postDelayed({ hideHint() }, 6000)
    }

    private fun hideHint() { hintView?.let { runCatching { wm.removeView(it) } }; hintView = null }

    // ---------- علامة ✕ ----------
    private val trashR = (34 * dp).toInt()
    private fun showTrash() {
        if (trash != null) return
        val tv = TextView(ctx).apply {
            text = "✕"; setTextColor(Color.WHITE); textSize = 24f; gravity = Gravity.CENTER
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.argb(200, 30, 30, 30)) }
        }
        val l = WindowManager.LayoutParams(
            trashR * 2, trashR * 2, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply { gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL; y = (56 * dp).toInt() }
        runCatching { wm.addView(tv, l); trash = tv }
    }

    private fun hideTrash() { trash?.let { runCatching { wm.removeView(it) } }; trash = null }

    private fun trashCenterX() = dm.widthPixels / 2f
    private fun trashCenterY() = dm.heightPixels - 56 * dp - trashR
    private fun overTrash(rx: Float, ry: Float): Boolean {
        val dx = rx - trashCenterX(); val dy = ry - trashCenterY()
        return dx * dx + dy * dy < (trashR + 38 * dp) * (trashR + 38 * dp)
    }

    private fun highlight(on: Boolean) {
        (trash as? TextView)?.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL; setColor(if (on) Color.argb(240, 200, 40, 40) else Color.argb(200, 30, 30, 30))
        }
        trash?.scaleX = if (on) 1.25f else 1f; trash?.scaleY = if (on) 1.25f else 1f
    }

    // ---------- الرسم واللمس ----------
    private inner class BubbleView(c: Context) : View(c) {
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND }
        private val txt = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; textAlign = Paint.Align.CENTER; typeface = Typeface.DEFAULT_BOLD }
        private val slop = ViewConfiguration.get(c).scaledTouchSlop
        private var dx = 0f; private var dy = 0f; private var sx = 0f; private var sy = 0f
        private var dragging = false; private var long = false
        private val longRun = Runnable { long = true; showHint() }

        override fun onMeasure(w: Int, hh: Int) = setMeasuredDimension(sizePx, sizePx)

        override fun onDraw(cv: Canvas) {
            val s = sizePx.toFloat()
            val col = NativeSettings.bubbleColor(ctx)
            fill.color = if (done) 0xFF2E9E5B.toInt() else col
            fill.alpha = (NativeSettings.bubbleAlpha(ctx) * 255 / 100)
            val inset = 3 * dp
            val r = RectF(inset, inset, s - inset, s - inset)
            when (NativeSettings.bubbleShape(ctx)) {
                "square" -> cv.drawRoundRect(r, s * .12f, s * .12f, fill)
                "rounded" -> cv.drawRoundRect(r, s * .3f, s * .3f, fill)
                else -> cv.drawOval(r, fill)
            }
            if (target > 0) {
                ring.strokeWidth = 4 * dp; ring.color = NativeSettings.cGold(ctx)
                val m = 9 * dp
                val a = RectF(m, m, s - m, s - m)
                ring.alpha = 70; cv.drawArc(a, 0f, 360f, false, ring)
                ring.alpha = 255; cv.drawArc(a, -90f, 360f * (count.coerceAtMost(target)) / target, false, ring)
            }
            val main = when { done -> "✓"; target > 0 -> "$count"; else -> "🤲" }
            txt.textSize = s * if (target > 0 && !done) .30f else .38f
            val cy = if (target > 0 && !done) s / 2f + txt.textSize * .1f - s * .04f else s / 2f + txt.textSize * .35f
            cv.drawText(main, s / 2f, cy, txt)
            if (target > 0 && !done) {
                txt.textSize = s * .15f
                cv.drawText("/ $target", s / 2f, s / 2f + s * .27f, txt)
            }
        }

        override fun onTouchEvent(e: MotionEvent): Boolean {
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    sx = e.rawX; sy = e.rawY; dx = lp.x - e.rawX; dy = lp.y - e.rawY
                    dragging = false; long = false
                    h.postDelayed(longRun, 550)
                }
                MotionEvent.ACTION_MOVE -> {
                    if (!dragging && (Math.abs(e.rawX - sx) > slop || Math.abs(e.rawY - sy) > slop)) {
                        dragging = true; h.removeCallbacks(longRun); hideHint(); showTrash()
                    }
                    if (dragging) {
                        lp.x = (e.rawX + dx).toInt().coerceIn(0, dm.widthPixels - sizePx)
                        lp.y = (e.rawY + dy).toInt().coerceIn(0, dm.heightPixels - sizePx)
                        runCatching { wm.updateViewLayout(this, lp) }
                        highlight(overTrash(e.rawX, e.rawY))
                    }
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    h.removeCallbacks(longRun)
                    if (dragging) {
                        val skip = e.actionMasked == MotionEvent.ACTION_UP && overTrash(e.rawX, e.rawY)
                        hideTrash()
                        if (skip) onSkip() else snapAndSave()
                    } else if (!long && e.actionMasked == MotionEvent.ACTION_UP) {
                        hideHint(); onTap()
                    }
                }
            }
            return true
        }

        private fun snapAndSave() {
            val toX = if (lp.x + sizePx / 2 < dm.widthPixels / 2) (6 * dp).toInt() else dm.widthPixels - sizePx - (6 * dp).toInt()
            ValueAnimator.ofInt(lp.x, toX).apply {
                duration = 160
                addUpdateListener { lp.x = it.animatedValue as Int; if (!removed) runCatching { wm.updateViewLayout(this@BubbleView, lp) } }
                start()
            }
            NativeSettings.saveBubblePos(ctx, toX, lp.y)
        }
    }
}

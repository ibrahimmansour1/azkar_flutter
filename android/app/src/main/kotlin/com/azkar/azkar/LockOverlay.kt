package com.azkar.azkar

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.content.res.ColorStateList
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.ScrollView
import android.widget.TextView

/**
 * شاشة الفتح الإجبارية: نافذة بحجم الشاشة كلها فوق أي تطبيق (TYPE_APPLICATION_OVERLAY).
 * - زر الرجوع مستهلك (لا يغلقها).
 * - زر Home/الأحدث بيروّحك للهوم لكن النافذة تفضل فوق كل حاجة.
 * - تتقفل بشيئين فقط: إنهاء العداد أو زر «تخطي».
 */
class LockOverlay(
    private val ctx: Context,
    private val zikr: String,
    private val fadl: String,
    private val target: Int,
    private val gd: Int,
    private val gm: Int,
    private val gold: Int,
    /** يُستدعى عند الإغلاق بعدد التسبيحات الفعلي (قد يكون 0). */
    private val onFinish: (count: Int) -> Unit,
) {
    private val wm = ctx.getSystemService(WindowManager::class.java)
    private val h = Handler(Looper.getMainLooper())
    private var root: FrameLayout? = null
    private var n = 0
    private var closing = false
    val isShowing get() = root != null

    private fun dp(v: Float) = (v * ctx.resources.displayMetrics.density).toInt()

    fun show() {
        val r = object : FrameLayout(ctx) {
            override fun dispatchKeyEvent(e: KeyEvent): Boolean {
                if (e.keyCode == KeyEvent.KEYCODE_BACK) return true // الرجوع معطّل
                return super.dispatchKeyEvent(e)
            }
        }
        r.layoutDirection = View.LAYOUT_DIRECTION_RTL
        r.isFocusableInTouchMode = true
        LockBackground.apply(ctx, r, gd, gm)

        val col = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24f), dp(48f), dp(24f), dp(32f))
        }
        r.setOnApplyWindowInsetsListener { _, ins ->
            @Suppress("DEPRECATION")
            col.setPadding(dp(24f), ins.systemWindowInsetTop + dp(24f), dp(24f), ins.systemWindowInsetBottom + dp(20f))
            ins
        }
        r.addView(col, FrameLayout.LayoutParams(-1, -1))

        col.addView(TextView(ctx).apply {
            this.text = "رَطِّب لسانك بذكر الله"
            setTextColor(Color.argb(190, 255, 255, 255)); textSize = 14f; gravity = Gravity.CENTER
        })

        // نص الذكر في سكرول (يوسّط لو قصير ويتحرك لو طويل)
        val tv = TextView(ctx).apply {
            this.text = zikr
            setTextColor(Color.WHITE); textSize = 25f; gravity = Gravity.CENTER
            setLineSpacing(0f, 1.35f); setPadding(0, dp(12f), 0, dp(12f))
        }
        val inner = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER
            addView(tv, LinearLayout.LayoutParams(-1, -2))
            if (fadl.isNotEmpty()) addView(TextView(ctx).apply {
                this.text = fadl; setTextColor(gold); textSize = 14f; gravity = Gravity.CENTER
                setPadding(0, dp(4f), 0, dp(4f))
            }, LinearLayout.LayoutParams(-1, -2))
        }
        val sv = ScrollView(ctx).apply { isFillViewport = true; addView(inner, FrameLayout.LayoutParams(-1, -2)) }
        col.addView(sv, LinearLayout.LayoutParams(-1, 0, 1f))

        // دايرة العدّاد
        val circle = TextView(ctx).apply {
            gravity = Gravity.CENTER; setTextColor(Color.WHITE); textSize = 46f; typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.argb(40, 255, 255, 255))
                setStroke(dp(6f), Color.argb(100, 255, 255, 255))
            }
            this.text = "0"
        }
        col.addView(circle, LinearLayout.LayoutParams(dp(190f), dp(190f)).apply { topMargin = dp(8f) })

        val bar = ProgressBar(ctx, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = target; progress = 0
            progressTintList = ColorStateList.valueOf(gold)
            progressBackgroundTintList = ColorStateList.valueOf(Color.argb(60, 255, 255, 255))
        }
        col.addView(bar, LinearLayout.LayoutParams(dp(260f), dp(8f)).apply { topMargin = dp(20f) })

        val label = TextView(ctx).apply {
            setTextColor(Color.argb(190, 255, 255, 255)); textSize = 14f; gravity = Gravity.CENTER
            this.text = "0 من $target"
        }
        col.addView(label, LinearLayout.LayoutParams(-2, -2).apply { topMargin = dp(8f) })

        val skip = TextView(ctx).apply {
            this.text = "تخطي ✕"
            setTextColor(Color.argb(210, 255, 255, 255)); textSize = 16f; gravity = Gravity.CENTER
            setPadding(dp(32f), dp(14f), dp(32f), dp(14f))
            isClickable = true
        }
        // الوضع الصارم: لا زر تخطي، ولا يُفتح الموبايل إلا بإنهاء الأذكار.
        // لكن دائمًا فيه مخرج أمان: «طوارئ» (ضغطة مطوّلة 3 ثوانٍ) + إنهاء تلقائي بعد 15 دقيقة.
        val strict = NativeSettings.strict(ctx)
        if (!strict) col.addView(skip, LinearLayout.LayoutParams(-2, -2).apply { topMargin = dp(14f) })
        else {
            val sos = TextView(ctx).apply {
                this.text = "طوارئ — اضغط مطوّلًا 3 ثوانٍ للخروج"
                setTextColor(Color.argb(150, 255, 255, 255)); textSize = 12f; gravity = Gravity.CENTER
                setPadding(dp(24f), dp(12f), dp(24f), dp(12f))
            }
            val release = Runnable { if (!closing) { closing = true; Guard.log(ctx, "lock_emergency", ""); close(record = false) } }
            sos.setOnTouchListener { _, ev ->
                when (ev.action) {
                    android.view.MotionEvent.ACTION_DOWN -> { h.postDelayed(release, 3000); true }
                    android.view.MotionEvent.ACTION_UP, android.view.MotionEvent.ACTION_CANCEL -> { h.removeCallbacks(release); true }
                    else -> true
                }
            }
            col.addView(sos, LinearLayout.LayoutParams(-2, -2).apply { topMargin = dp(10f) })
            h.postDelayed({ if (!closing) { closing = true; Guard.log(ctx, "lock_timeout", ""); close(record = false) } }, 15 * 60_000L)
        }

        circle.setOnClickListener {
            if (closing) return@setOnClickListener
            n++
            circle.text = if (n >= target) "✓" else "$n"
            bar.progress = n.coerceAtMost(target)
            label.text = if (n >= target) "تقبّل الله" else "$n من $target"
            circle.performHapticFeedback(android.view.HapticFeedbackConstants.KEYBOARD_TAP)
            if (n >= target) {
                closing = true
                circle.performHapticFeedback(android.view.HapticFeedbackConstants.LONG_PRESS)
                h.postDelayed({ close() }, 700)
            }
        }
        skip.setOnClickListener { if (!closing) { closing = true; close() } }

        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, type,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.OPAQUE,
        )
        if (Build.VERSION.SDK_INT >= 28) lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        // أندرويد 11+: النافذة تغطي خلف شريط الحالة والتنقل (بدل ما يظهر التطبيق اللي تحتها في شريط أسفل الشاشة)
        if (Build.VERSION.SDK_INT >= 30) lp.setFitInsetsTypes(0)
        lp.gravity = Gravity.TOP or Gravity.START
        wm.addView(r, lp)
        root = r
        Guard.setLockActive(ctx, true)
        r.requestFocus()
        watchCalls()
    }

    /** لو جاءت مكالمة أثناء القفل نخفي الشاشة مؤقتًا حتى يرد المستخدم، ثم تعود. */
    private fun watchCalls() {
        h.postDelayed(object : Runnable {
            override fun run() {
                val r = root ?: return
                val m = ctx.getSystemService(android.media.AudioManager::class.java).mode
                val inCall = m == android.media.AudioManager.MODE_IN_CALL || m == android.media.AudioManager.MODE_RINGTONE ||
                    m == android.media.AudioManager.MODE_IN_COMMUNICATION
                r.visibility = if (inCall) View.GONE else View.VISIBLE
                Guard.setLockActive(ctx, !inCall)
                h.postDelayed(this, 1000)
            }
        }, 1000)
    }

    fun close(record: Boolean = true) {
        val r = root ?: return
        root = null
        h.removeCallbacksAndMessages(null)
        Guard.setLockActive(ctx, false)
        runCatching { wm.removeView(r) }
        onFinish(if (record) n else 0)
    }

    /** إزالة بدون تسجيل (عند تدمير الخدمة). */
    fun dismissQuiet() {
        val r = root ?: return
        root = null
        h.removeCallbacksAndMessages(null)
        Guard.setLockActive(ctx, false)
        runCatching { wm.removeView(r) }
    }
}

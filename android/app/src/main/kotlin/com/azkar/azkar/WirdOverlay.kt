package com.azkar.azkar

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * شاشة الورد الإجبارية: تعرض صفحات المصحف واحدة واحدة فوق أي تطبيق،
 * ولا تُغلق إلا لما يتحقق ورد اليوم (أو بزر التخطي لو مفعّل، أو بعد حد أقصى للأمان).
 * زر «أتممت الصفحة» يتفعّل بعد النزول لآخر الصفحة.
 */
class WirdOverlay(
    private val ctx: Context,
    private var page: Int,
    private var today: Int,
    private val goal: Int,
    private val gd: Int,
    private val gm: Int,
    private val gold: Int,
    private val allowSkip: Boolean,
    private val record: Boolean,
    /** يُستدعى مع كل صفحة تتم. */
    private val onPage: () -> Unit,
    /** completed=true لو تحقق الورد، false لو تخطّاه أو انتهى حد الأمان. */
    private val onClosed: (completed: Boolean) -> Unit,
) {
    private val wm = ctx.getSystemService(WindowManager::class.java)
    private val h = Handler(Looper.getMainLooper())
    private var root: FrameLayout? = null
    private var closing = false
    val isShowing get() = root != null

    private lateinit var head: TextView
    private lateinit var body: TextView
    private lateinit var sv: ScrollView
    private lateinit var btn: TextView
    private lateinit var prog: TextView

    private fun dp(v: Float) = (v * ctx.resources.displayMetrics.density).toInt()

    fun show() {
        val r = object : FrameLayout(ctx) {
            override fun dispatchKeyEvent(e: KeyEvent): Boolean {
                if (e.keyCode == KeyEvent.KEYCODE_BACK) return true
                return super.dispatchKeyEvent(e)
            }
        }
        r.layoutDirection = View.LAYOUT_DIRECTION_RTL
        r.isFocusableInTouchMode = true
        LockBackground.apply(ctx, r, gd, gm)

        val col = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16f), dp(40f), dp(16f), dp(20f))
        }
        r.setOnApplyWindowInsetsListener { _, ins ->
            @Suppress("DEPRECATION")
            col.setPadding(dp(16f), ins.systemWindowInsetTop + dp(12f), dp(16f), ins.systemWindowInsetBottom + dp(12f))
            ins
        }
        r.addView(col, FrameLayout.LayoutParams(-1, -1))

        head = TextView(ctx).apply {
            setTextColor(gold); textSize = 15f; gravity = Gravity.CENTER; typeface = Typeface.DEFAULT_BOLD
        }
        col.addView(head)
        prog = TextView(ctx).apply {
            setTextColor(Color.argb(200, 255, 255, 255)); textSize = 13f; gravity = Gravity.CENTER
            setPadding(0, dp(2f), 0, dp(8f))
        }
        col.addView(prog)

        body = TextView(ctx).apply {
            setTextColor(Color.WHITE); textSize = 24f; gravity = Gravity.START
            setLineSpacing(0f, 1.55f)
            setPadding(dp(6f), dp(6f), dp(6f), dp(6f))
        }
        sv = ScrollView(ctx).apply {
            addView(body, FrameLayout.LayoutParams(-1, -2))
            background = GradientDrawable().apply { setColor(Color.argb(28, 255, 255, 255)); cornerRadius = dp(14f).toFloat() }
            viewTreeObserver.addOnScrollChangedListener { checkEnd() }
        }
        col.addView(sv, LinearLayout.LayoutParams(-1, 0, 1f))

        btn = TextView(ctx).apply {
            gravity = Gravity.CENTER; setTextColor(Color.BLACK); textSize = 17f; typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(16f), dp(14f), dp(16f), dp(14f))
            background = GradientDrawable().apply { setColor(gold); cornerRadius = dp(14f).toFloat() }
            isClickable = true
        }
        col.addView(btn, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(10f) })
        btn.setOnClickListener { if (btn.isEnabled && !closing) pageDone() }

        if (allowSkip) {
            val skip = TextView(ctx).apply {
                text = "تخطي اليوم ✕"; setTextColor(Color.argb(200, 255, 255, 255)); textSize = 15f; gravity = Gravity.CENTER
                setPadding(dp(16f), dp(10f), dp(16f), dp(2f)); isClickable = true
            }
            skip.setOnClickListener { if (!closing) close(false) }
            col.addView(skip, LinearLayout.LayoutParams(-1, -2))
        }

        render()

        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, type,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.OPAQUE,
        )
        if (Build.VERSION.SDK_INT >= 28) lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        // أندرويد 11+: النافذة تغطي خلف شريط الحالة والتنقل (بدل ما يظهر التطبيق اللي تحتها في شريط أسفل الشاشة)
        if (Build.VERSION.SDK_INT >= 30) lp.setFitInsetsTypes(0)
        lp.gravity = Gravity.TOP or Gravity.START
        wm.addView(r, lp)
        root = r
        r.requestFocus()
        // حد أمان: لا يبقى القفل أكثر من ساعة مهما حصل
        h.postDelayed({ close(false) }, 60 * 60 * 1000L)
    }

    private fun render() {
        head.text = "ورد القرآن • صفحة $page • الجزء ${QData.juz(page)}"
        prog.text = "اليوم: $today من $goal"
        val sb = SpannableStringBuilder()
        var cur = 0
        for ((s, a) in QData.ayahs(page)) {
            if (cur != s && a == 1) {
                val t = "سورة ${QData.NAMES[s - 1]}\n"
                val st = sb.length
                sb.append(t)
                sb.setSpan(ForegroundColorSpan(gold), st, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                sb.setSpan(StyleSpan(Typeface.BOLD), st, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            cur = s
            sb.append(QData.text(s, a)).append(' ')
            val st = sb.length
            sb.append("﴿$a﴾ ")
            sb.setSpan(ForegroundColorSpan(gold), st, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            sb.setSpan(RelativeSizeSpan(.8f), st, sb.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        body.text = sb
        sv.scrollTo(0, 0)
        setBtn(false)
        h.postDelayed({ checkEnd() }, 200)
    }

    private fun setBtn(on: Boolean) {
        btn.isEnabled = on
        btn.alpha = if (on) 1f else .45f
        btn.text = if (on) "أتممت الصفحة ✓" else "اقرأ حتى آخر الصفحة ⬇"
    }

    private fun checkEnd() {
        if (closing || btn.isEnabled) return
        val c = sv.getChildAt(0) ?: return
        if (sv.height == 0) { h.postDelayed({ checkEnd() }, 150); return }
        if (c.height - (sv.height + sv.scrollY) <= dp(28f)) setBtn(true)
    }

    private fun pageDone() {
        today++
        btn.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
        if (record) onPage()
        if (today >= goal) {
            closing = true
            prog.text = "اليوم: $today من $goal"
            btn.text = "تقبّل الله ✓"
            btn.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
            h.postDelayed({ close(true) }, 900)
        } else {
            page = if (page >= 604) 1 else page + 1
            render()
        }
    }

    fun close(completed: Boolean) {
        val r = root ?: return
        root = null
        h.removeCallbacksAndMessages(null)
        runCatching { wm.removeView(r) }
        onClosed(completed)
    }

    fun dismissQuiet() {
        val r = root ?: return
        root = null
        h.removeCallbacksAndMessages(null)
        runCatching { wm.removeView(r) }
    }
}

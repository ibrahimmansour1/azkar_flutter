package com.azkar.azkar

import android.app.*
import android.content.*
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.*
import org.json.JSONArray
import org.json.JSONObject

class ListenerService : Service() {
    private var popup: View? = null
    private var bubble: FloatingBubble? = null
    private var lockOv: LockOverlay? = null
    private var wirdOv: WirdOverlay? = null

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            if (i.action == Intent.ACTION_USER_PRESENT) {
                if (WirdState.due(c)) showWird(test = false)
                else if (NativeSettings.unlock(c)) showLock(test = false)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        Channels.ensure(this)
        val n = Notification.Builder(this, Channels.SERVICE)
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle("أذكاري تعمل")
            .setOngoing(true).build()
        if (Build.VERSION.SDK_INT >= 29) startForeground(1, n, 0x40000000 /* SPECIAL_USE */) else startForeground(1, n)
        val f = IntentFilter(Intent.ACTION_USER_PRESENT)
        // USER_PRESENT محمي (النظام فقط يرسله)؛ NOT_EXPORTED كان يمنع وصوله فعليًا
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(receiver, f, Context.RECEIVER_EXPORTED) else registerReceiver(receiver, f)
    }

    private val h = android.os.Handler(android.os.Looper.getMainLooper())
    private val guardTick = object : Runnable {
        override fun run() {
            try {
                val pm = getSystemService(PowerManager::class.java)
                if (pm.isInteractive) Guard.tick(this@ListenerService)
            } catch (_: Exception) {}
            h.postDelayed(this, 2000)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        h.removeCallbacks(guardTick); h.postDelayed(guardTick, 2000)
        when (intent?.action) {
            ACTION_POPUP -> showDhikrPopup()
            ACTION_DUA -> showDuaPopup()
            ACTION_WIRD -> showWird(test = intent?.getBooleanExtra("test", false) == true)
            ACTION_LOCK -> showLock(test = intent?.getBooleanExtra("test", false) == true)
        }
        return START_STICKY
    }

    private fun flutterPrefs() = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

    private fun pickDhikr(): Triple<String, Int, String>? {
        val sp = flutterPrefs()
        val arr = try { JSONArray(sp.getString("flutter.items", "[]")) } catch (_: Exception) { return null }
        val last = sp.getLong("flutter.last", 0)
        val pool = (0 until arr.length()).map { arr.getJSONObject(it) }.filter { it.optBoolean("on", true) }
        if (pool.isEmpty()) return null
        val cand = if (pool.size > 1) pool.filter { it.optLong("id") != last } else pool
        val c = cand.random()
        sp.edit().putLong("flutter.last", c.optLong("id")).apply()
        return Triple(c.getString("text"), c.optInt("target", 33).coerceAtLeast(1), c.optString("virtue", ""))
    }

    /**
     * يختار دعاء للبوب أب من أقسام البوب أب، ومن الأدعية اللي لسه ما اتقرأتش في دورة "ورد الأدعية"
     * (flutter.dwDeck)، ولا يكرر آخر دعاء ولا دعاء اتقرأ ولم يدخل Flutter بعد. يرجع (id, نص).
     */
    private fun pickDua(): Pair<String, String>? {
        return try {
            val txt = assets.open("flutter_assets/assets/duas.json").bufferedReader(Charsets.UTF_8).use { it.readText() }
            val secs = JSONObject(txt).getJSONArray("sections")
            val pool = ArrayList<Pair<String, String>>()
            for (i in 0 until secs.length()) {
                val s = secs.getJSONObject(i)
                if (!s.optBoolean("popup")) continue
                val items = s.getJSONArray("items")
                for (j in 0 until items.length()) {
                    val it = items.getJSONObject(j)
                    val ref = it.optString("ref")
                    val t = it.getString("text") + if (ref.isNotEmpty()) "\n[$ref]" else ""
                    pool.add(it.getString("id") to t)
                }
            }
            if (pool.isEmpty()) return null
            val sp = flutterPrefs()
            // الدورة الحالية (الأدعية المتبقية) ناقص اللي اتقرأ من البوب أب ولم يُسجَّل بعد
            val deck = try {
                val a = JSONArray(sp.getString("flutter.dwDeck", "[]"))
                (0 until a.length()).map { a.getString(it) }.toSet()
            } catch (_: Exception) { emptySet<String>() }
            val pend = try {
                val a = JSONArray(sp.getString("flutter.pending_hist", "[]"))
                (0 until a.length()).map { a.getJSONObject(it).optString("id") }.filter { it.isNotEmpty() }.toSet()
            } catch (_: Exception) { emptySet<String>() }
            var cand = pool.filter { it.first in deck && it.first !in pend }
            if (cand.isEmpty()) cand = pool.filter { it.first !in pend }
            if (cand.isEmpty()) cand = pool
            val last = sp.getString("flutter.last_dua", "")
            if (cand.size > 1) cand = cand.filter { it.first != last }
            val c = cand.random()
            sp.edit().putString("flutter.last_dua", c.first).apply()
            c
        } catch (_: Exception) { null }
    }

    private fun savePending(text: String, count: Int, src: String, id: String? = null) {
        val sp = flutterPrefs()
        val arr = try { JSONArray(sp.getString("flutter.pending_hist", "[]")) } catch (_: Exception) { JSONArray() }
        val o = JSONObject().put("text", text).put("count", count).put("ts", System.currentTimeMillis()).put("src", src)
        if (id != null) o.put("id", id)
        arr.put(o)
        sp.edit().putString("flutter.pending_hist", arr.toString()).apply()
    }

    private fun canShow(): Boolean {
        if (popup != null || lockOv != null || wirdOv != null || !android.provider.Settings.canDrawOverlays(this)) return false
        val pm = getSystemService(PowerManager::class.java)
        val km = getSystemService(KeyguardManager::class.java)
        return pm.isInteractive && !km.isKeyguardLocked // الشاشة شغالة ومفتوحة
    }

    /** شاشة الفتح الإجبارية. تتجاهل المكالمات الجارية (عشان ما تغطيش شاشة الرد). */
    private fun showLock(test: Boolean) {
        if (lockOv?.isShowing == true || wirdOv?.isShowing == true) return
        if (!android.provider.Settings.canDrawOverlays(this)) {
            // بدون صلاحية العرض فوق التطبيقات: نحاول نفتح التطبيق نفسه (أضعف، ممكن يمنعه النظام)
            if (!test) runCatching {
                startActivity(
                    Intent(this, MainActivity::class.java).putExtra("mode", "unlock")
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
                )
            }
            return
        }
        if (!test) {
            val am = getSystemService(android.media.AudioManager::class.java)
            if (am.mode == android.media.AudioManager.MODE_IN_CALL ||
                am.mode == android.media.AudioManager.MODE_RINGTONE ||
                am.mode == android.media.AudioManager.MODE_IN_COMMUNICATION) return
        }
        val (text, target, virtue) = pickDhikr() ?: return
        bubble?.dismiss(); bubble = null
        popup?.let { runCatching { getSystemService(WindowManager::class.java).removeView(it) } }
        popup = null
        val ov = LockOverlay(
            this, text, virtue, target,
            NativeSettings.cGd(this), NativeSettings.cGm(this), NativeSettings.cGold(this),
        ) { n ->
            if (n > 0) savePending(text, n, "unlock")
            lockOv = null
        }
        lockOv = ov
        try { ov.show() } catch (_: Exception) { lockOv = null }
    }

    /** شاشة الورد الإجبارية (تعرض صفحات المصحف حتى يتحقق ورد اليوم). */
    private fun showWird(test: Boolean) {
        if (wirdOv?.isShowing == true) return
        if (!android.provider.Settings.canDrawOverlays(this)) return
        if (!test) {
            if (!WirdState.due(this)) return
            val pm = getSystemService(PowerManager::class.java)
            val km = getSystemService(KeyguardManager::class.java)
            if (!pm.isInteractive || km.isKeyguardLocked) return // يظهر عند أول فتح للقفل
            val am = getSystemService(android.media.AudioManager::class.java)
            if (am.mode == android.media.AudioManager.MODE_IN_CALL ||
                am.mode == android.media.AudioManager.MODE_RINGTONE ||
                am.mode == android.media.AudioManager.MODE_IN_COMMUNICATION) return
        }
        if (!QData.load(this)) return
        lockOv?.dismissQuiet(); lockOv = null
        bubble?.dismiss(); bubble = null
        popup?.let { runCatching { getSystemService(WindowManager::class.java).removeView(it) } }
        popup = null
        val goal = if (test) 1 else WirdState.goal(this)
        val today = if (test) 0 else WirdState.todayPages(this)
        val ov = WirdOverlay(
            this, WirdState.pos(this), today, goal,
            NativeSettings.cGd(this), NativeSettings.cGm(this), NativeSettings.cGold(this),
            allowSkip = NativeSettings.wSkip(this) || test, record = !test,
            onPage = { WirdState.addPages(this, 1) },
            onClosed = { done ->
                wirdOv = null
                if (!done && !test) NativeSettings.setWSkipDay(this, WirdState.dayKey())
            },
        )
        wirdOv = ov
        try { ov.show() } catch (_: Exception) { wirdOv = null }
    }

    /** فقاعة الذكر: ضغطة = عدّة، ضغطة مطوّلة = النص، سحب لـ ✕ = تخطي. */
    private fun showDhikrPopup() {
        if (!canShow()) return
        val (text, target, _) = pickDhikr() ?: return
        lateinit var b: FloatingBubble
        fun finish() {
            if (b.counted > 0) savePending(text, b.counted, "popup")
            b.dismiss(); bubble = null; popup = null
        }
        b = FloatingBubble(this, text, target, onTap = {
            b.increment()
            if (b.isDone) b.view.postDelayed({ finish() }, 900)
        }, onSkip = { finish() })
        bubble = b; popup = b.view
        try { b.show() } catch (_: Exception) { bubble = null; popup = null }
    }

    /** فقاعة الدعاء: الضغط يفتح كارت الدعاء بزر «قرأته»، والسحب لـ ✕ تخطي. */
    private fun showDuaPopup() {
        if (!canShow()) return
        val (duaId, text) = pickDua() ?: return
        lateinit var b: FloatingBubble
        fun skip() { b.dismiss(); bubble = null; popup = null }
        b = FloatingBubble(this, text, 0, onTap = {
            skip()
            var read = false
            card(text, scroll = true) { box, close ->
                val ok = Button(this).apply { this.text = "قرأته ✓" }
                ok.setOnClickListener { read = true; close() }
                val sk = Button(this).apply { this.text = "تخطي ✕" }
                sk.setOnClickListener { close() }
                box.addView(ok); box.addView(sk)
                val fin: () -> Unit = { if (read) savePending(text.lineSequence().first().take(60), 1, "dua", duaId) }
                fin
            }
        }, onSkip = { skip() })
        bubble = b; popup = b.view
        try { b.show() } catch (_: Exception) { bubble = null; popup = null }
    }

    /**
     * يبني كارت فوق الشاشة. [build] يضيف الأزرار ويرجع دالة تُستدعى عند الإغلاق (لحفظ التسجيل).
     */
    private fun card(text: String, scroll: Boolean, build: (LinearLayout, () -> Unit) -> (() -> Unit)) {
        val wm = getSystemService(WindowManager::class.java)
        val dp = resources.displayMetrics.density
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            setPadding((16 * dp).toInt(), (14 * dp).toInt(), (16 * dp).toInt(), (14 * dp).toInt())
            background = GradientDrawable().apply { setColor(Color.parseColor("#F2083D2E")); cornerRadius = 22 * dp }
        }
        val tv = TextView(this).apply {
            this.text = text; setTextColor(Color.WHITE); textSize = if (scroll) 17f else 19f
            gravity = Gravity.CENTER; setLineSpacing(0f, 1.25f)
        }
        if (scroll) {
            val sv = object : ScrollView(this) {
                override fun onMeasure(w: Int, h: Int) {
                    super.onMeasure(w, MeasureSpec.makeMeasureSpec((230 * dp).toInt(), MeasureSpec.AT_MOST))
                }
            }
            sv.addView(tv); box.addView(sv)
        } else box.addView(tv)

        var onClose: (() -> Unit)? = null
        fun close() {
            if (popup == null) return
            popup = null
            runCatching { wm.removeView(box) }
            onClose?.invoke()
        }
        onClose = build(box, { close() })

        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply { gravity = Gravity.TOP; y = (40 * dp).toInt() }
        popup = box
        wm.addView(box, lp)
        box.postDelayed({ close() }, 120_000)
    }

    override fun onDestroy() {
        h.removeCallbacks(guardTick)
        Guard.hide()
        runCatching { unregisterReceiver(receiver) }
        bubble?.dismiss(); bubble = null
        popup?.let { runCatching { getSystemService(WindowManager::class.java).removeView(it) } }
        popup = null
        lockOv?.dismissQuiet(); lockOv = null
        wirdOv?.dismissQuiet(); wirdOv = null
        super.onDestroy()
    }

    override fun onBind(i: Intent?): IBinder? = null

    companion object {
        const val ACTION_POPUP = "com.azkar.azkar.POPUP"
        const val ACTION_DUA = "com.azkar.azkar.DUA"
        const val ACTION_LOCK = "com.azkar.azkar.LOCK"
        const val ACTION_WIRD = "com.azkar.azkar.WIRD"
    }
}

object Channels {
    const val SERVICE = "service"
    const val REMIND = "remind"
    fun ensure(c: Context) {
        val nm = c.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(SERVICE, "الخدمة", NotificationManager.IMPORTANCE_MIN))
        nm.createNotificationChannel(NotificationChannel(REMIND, "تذكير الأذكار", NotificationManager.IMPORTANCE_DEFAULT))
    }
}

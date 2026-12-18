package com.azkar.azkar

import android.accessibilityservice.AccessibilityService
import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * محرّك حجب التطبيقات وحدود الوقت — «أداة المستخدم على نفسه» فقط.
 * القواعد تأتي من Flutter كـ JSON. القرار هنا؛ المُشغِّل إما خدمة إمكانية الوصول (نكهة direct)
 * أو فحص دوري لـ UsageStats من [ListenerService] (يعمل في النكهتين).
 */
object Guard {
    private fun p(c: Context) = c.getSharedPreferences("azkar_guard", Context.MODE_PRIVATE)

    // ---------------- القواعد ----------------
    fun save(c: Context, json: String) { p(c).edit().putString("rules", json).apply() }
    private fun cfg(c: Context): JSONObject = try { JSONObject(p(c).getString("rules", "{}") ?: "{}") } catch (_: Exception) { JSONObject() }

    fun snoozeUsedToday(c: Context): Boolean = p(c).getString("snoozeDate", "") == dateKey()

    fun hasWork(c: Context): Boolean {
        val j = cfg(c)
        return (j.optBoolean("enabled", true) && (j.optJSONArray("rules")?.length() ?: 0) > 0) || (j.optJSONArray("limits")?.length() ?: 0) > 0
    }

    // ---------------- الاستثناءات (قائمة مقفولة) ----------------
    private val fixedExempt = setOf(
        "com.android.settings", "com.android.systemui", "com.google.android.permissioncontroller", "com.android.permissioncontroller",
        "com.android.packageinstaller", "com.google.android.packageinstaller", "com.android.vending", "com.android.contacts",
        "com.google.android.contacts", "com.android.phone", "com.android.server.telecom", "com.google.android.dialer", "com.android.dialer",
        "com.android.mms", "com.google.android.apps.messaging", "com.samsung.android.messaging", "com.android.emergency",
        "com.google.android.deskclock", "com.android.deskclock", "com.android.camera", "com.android.camera2", "com.google.android.GoogleCamera",
        "com.android.incallui", "com.google.android.apps.safetyhub",
    )

    fun isSystemUi(c: Context, pkg: String): Boolean = pkg == "com.android.systemui" || pkg == "android"

    /** الشاشة الرئيسية (اللانشر): لا تُحسب كوقت استخدام (لكنها تُزيل شاشة الحجب عند الرجوع لها). */
    fun isHome(c: Context, pkg: String): Boolean = pkg == homePackage(c)

    private fun homePackage(c: Context): String? = try {
        c.packageManager.resolveActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)?.activityInfo?.packageName
    } catch (_: Exception) { null }

    private fun userExempt(c: Context): Set<String> {
        val a = cfg(c).optJSONArray("exempt") ?: return emptySet()
        return (0 until a.length()).map { a.getString(it) }.toSet()
    }

    private fun defaultOf(c: Context): Set<String> {
        val s = HashSet<String>()
        try {
            val pm = c.packageManager
            pm.resolveActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)?.activityInfo?.packageName?.let { s.add(it) }
            c.getSystemService(android.telecom.TelecomManager::class.java)?.defaultDialerPackage?.let { s.add(it) }
            android.provider.Telephony.Sms.getDefaultSmsPackage(c)?.let { s.add(it) }
            pm.resolveActivity(Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE), 0)?.activityInfo?.packageName?.let { s.add(it) }
            pm.resolveActivity(Intent(android.provider.AlarmClock.ACTION_SHOW_ALARMS), 0)?.activityInfo?.packageName?.let { s.add(it) }
        } catch (_: Exception) {}
        return s
    }

    /** الاستثناءات الصلبة: لا تُحجب أبدًا ولا يملك المستخدم إزالتها (هاتف، رسائل، إعدادات، بنوك، طوارئ...). */
    fun isCoreExempt(c: Context, pkg: String): Boolean {
        if (pkg == c.packageName || pkg in fixedExempt || pkg in defaultOf(c)) return true
        val l = pkg.lowercase()
        return listOf("bank", "health", "medical", "pharma", "hospital", "clinic", "doctor", "emergency").any { l.contains(it) }
    }

    /**
     * تطبيق نظام (مثبّت من المصنع ولم يُحدَّث) من فئة «غير ملهية» (حاسبة، ملفات...): لا يدخل في قواعد التصنيف/«الكل».
     * لكن YouTube مثلًا مثبّت كتطبيق نظام في أجهزة كثيرة وهو بالضبط ما يريد المستخدم حجبه، لذلك الفئات الملهية تُحجب،
     * وأي قاعدة صريحة بتطبيق بعينه (pkg:) تسري دائمًا.
     */
    fun isSoftSystem(c: Context, pkg: String): Boolean = try {
        val f = c.packageManager.getApplicationInfo(pkg, 0).flags
        (f and ApplicationInfo.FLAG_SYSTEM) != 0 && (f and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0 && Usage.category(c, pkg) == "other"
    } catch (_: Exception) { false }

    /** هل يُستثنى [pkg] من قاعدة هدفها [target]؟ */
    fun exemptFor(c: Context, pkg: String, target: String): Boolean =
        isCoreExempt(c, pkg) || pkg in userExempt(c) || (isSoftSystem(c, pkg) && !target.startsWith("pkg:"))

    /** للعرض في القوائم: هل هو مستثنى بصفة عامة؟ */
    fun isExempt(c: Context, pkg: String) = isCoreExempt(c, pkg) || pkg in userExempt(c) || isSoftSystem(c, pkg)

    // ---------------- حالة القفل الإجباري ----------------
    fun setLockActive(c: Context, on: Boolean) { p(c).edit().putLong("lockSince", if (on) System.currentTimeMillis() else 0L).apply() }
    fun lockActive(c: Context): Boolean {
        val t = p(c).getLong("lockSince", 0L)
        // صمام أمان: لا يبقى القفل أكثر من ساعة حتى لو انهارت الخدمة قبل تنظيف الحالة
        return t > 0 && System.currentTimeMillis() - t < 3_600_000L
    }

    /** ما يُسمح به أثناء القفل الإجباري (تطبيقنا، لوحة المفاتيح، شاشة المكالمة). */
    fun lockAllows(c: Context, pkg: String): Boolean {
        if (pkg == c.packageName) return true
        if (pkg in defaultOf(c) && pkg != homePkg(c)) return true // الهاتف/الرسائل
        if (pkg == "com.android.incallui" || pkg == "com.android.server.telecom" || pkg == "com.android.phone") return true
        return try {
            val im = c.getSystemService(android.view.inputmethod.InputMethodManager::class.java)
            im.enabledInputMethodList.any { it.packageName == pkg }
        } catch (_: Exception) { false }
    }

    private fun homePkg(c: Context) = c.packageManager.resolveActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)?.activityInfo?.packageName

    // ---------------- الأحداث (تُسحب من Flutter) ----------------
    fun log(c: Context, event: String, pkg: String, rule: String = "") {
        val a = try { JSONArray(p(c).getString("events", "[]")) } catch (_: Exception) { JSONArray() }
        a.put(JSONObject().put("ts", System.currentTimeMillis()).put("event", event).put("pkg", pkg).put("rule", rule))
        val trimmed = JSONArray()
        for (i in maxOf(0, a.length() - 300) until a.length()) trimmed.put(a.get(i))
        p(c).edit().putString("events", trimmed.toString()).apply()
    }

    fun drainEvents(c: Context): String {
        val s = p(c).getString("events", "[]") ?: "[]"
        p(c).edit().putString("events", "[]").apply()
        return s
    }

    // ---------------- القرار ----------------
    class Verdict(val ruleId: String, val kind: String, val message: String)

    private var usageAt = 0L
    private var usageCache: Map<String, Usage.Stat> = emptyMap()
    private fun usageToday(c: Context): Map<String, Usage.Stat> {
        val now = System.currentTimeMillis()
        if (now - usageAt > 4000) { usageCache = Usage.perApp(c, Usage.dayStart(now), now); usageAt = now }
        return usageCache
    }

    private fun matches(c: Context, target: String, pkg: String): Boolean = when {
        target == "all" -> true
        target.startsWith("pkg:") -> target.substring(4) == pkg
        target.startsWith("cat:") -> target.substring(4) == Usage.category(c, pkg)
        else -> false
    }

    private fun usedMs(c: Context, target: String): Long =
        usageToday(c).filter { (k, _) -> !exemptFor(c, k, target) && matches(c, target, k) }.values.sumOf { it.ms }

    private fun usedOpens(c: Context, target: String): Int =
        usageToday(c).filter { (k, _) -> !exemptFor(c, k, target) && matches(c, target, k) }.values.sumOf { it.opens }

    private fun minutesNow(): Int = Calendar.getInstance().let { it.get(Calendar.HOUR_OF_DAY) * 60 + it.get(Calendar.MINUTE) }
    private fun dow(): Int = Calendar.getInstance().get(Calendar.DAY_OF_WEEK)
    private fun dateKey(): String = Calendar.getInstance().let { "${it.get(Calendar.YEAR)}-${it.get(Calendar.MONTH) + 1}-${it.get(Calendar.DAY_OF_MONTH)}" }

    private fun inWindow(from: Int, to: Int, m: Int) = if (from <= to) m in from until to else (m >= from || m < to)

    private val sessionStart = HashMap<String, Long>()
    private val sessionBlockedUntil = HashMap<String, Long>()
    private var lastFg: String? = null

    fun decide(c: Context, pkg: String): Verdict? {
        val j = cfg(c)
        if (!j.optBoolean("enabled", true)) return null
        if (isCoreExempt(c, pkg) || pkg in userExempt(c)) return null
        val now = System.currentTimeMillis()
        if (j.optLong("pauseUntil", 0L) > now) return null // «استثناء ساعة»/إيقاف مؤقت
        val sp = p(c)
        if (sp.getString("snoozeDate", "") == dateKey() && sp.getLong("snoozeUntil", 0L) > now && sp.getString("snoozePkg", "") == pkg) return null
        val grace = j.optInt("graceDow", -1)
        if (grace > 0 && grace == dow()) {
            if (sp.getString("graceLogged", "") != dateKey()) { sp.edit().putString("graceLogged", dateKey()).apply(); log(c, "excused", "", "grace") }
            return null
        }
        val rules = j.optJSONArray("rules") ?: return null
        for (i in 0 until rules.length()) {
            val r = rules.getJSONObject(i)
            if (!r.optBoolean("on", true)) continue
            val target = r.optString("target")
            if (!matches(c, target, pkg) || exemptFor(c, pkg, target)) continue
            val id = r.optString("id")
            when (r.optString("kind")) {
                "time_limit" -> {
                    val lim = r.optInt("limitMin") * 60_000L
                    if (lim > 0 && usedMs(c, target) >= lim) return Verdict(id, "time_limit", "خلص وقتك النهارده على ده. باقي يومك مع حاجة تانية.")
                }
                "schedule" -> {
                    val days = r.optJSONArray("days")
                    val dayOk = days == null || days.length() == 0 || (0 until days.length()).any { days.getInt(it) == dow() }
                    if (dayOk && inWindow(r.optInt("from"), r.optInt("to"), minutesNow()))
                        return Verdict(id, "schedule", "ده وقت الراحة اللي حددته بنفسك. هنرجع له بعد ${fmt(r.optInt("to"))}.")
                }
                "session" -> {
                    val until = sessionBlockedUntil[pkg] ?: 0L
                    if (until > now) return Verdict(id, "session", "خد استراحة قصيرة. التطبيق هيرجع بعد دقايق.")
                    val s = sessionStart[pkg]
                    if (s != null && now - s >= r.optInt("sessionMin") * 60_000L) {
                        sessionBlockedUntil[pkg] = now + r.optInt("breakMin") * 60_000L
                        sessionStart.remove(pkg)
                        return Verdict(id, "session", "بقالك فترة متواصلة. خد استراحة ${r.optInt("breakMin")} دقايق.")
                    }
                }
                "opens" -> {
                    val mx = r.optInt("maxOpens")
                    if (mx > 0 && usedOpens(c, target) > mx) return Verdict(id, "opens", "وصلت لعدد الفتحات اللي حددته النهارده. بكرة يوم جديد.")
                }
                "category" -> {
                    val from = r.optInt("from", -1)
                    val to = r.optInt("to", -1)
                    if (from < 0 || to < 0 || inWindow(from, to, minutesNow())) return Verdict(id, "category", "التصنيف ده موقوف دلوقتي بقرارك.")
                }
                "timed" -> {
                    if (r.optLong("until") > now) return Verdict(id, "timed", "الحجب المؤقت اللي فعّلته شغال لحد الساعة ${fmtAt(r.optLong("until"))}")
                }
            }
        }
        return null
    }

    private fun fmt(m: Int) = "%d:%02d".format(m / 60, m % 60)
    private fun fmtAt(t: Long) = Calendar.getInstance().apply { timeInMillis = t }.let { fmt(it.get(Calendar.HOUR_OF_DAY) * 60 + it.get(Calendar.MINUTE)) }

    // ---------------- المُشغِّل ----------------
    private var overlay: View? = null
    private var overlayPkg: String? = null
    private var overlayWm: WindowManager? = null

    /** يُستدعى عند ظهور تطبيق في المقدمة (من إمكانية الوصول أو الفحص الدوري). */
    fun onForeground(c: Context, pkg: String, a11y: AccessibilityService? = null) {
        if (pkg != lastFg) {
            lastFg = pkg
            if (!isSystemUi(c, pkg)) sessionStart[pkg] = System.currentTimeMillis()
            usageAt = 0
        }
        if (overlay != null) {
            // الحاجب ظاهر؛ لو خرج المستخدم لتطبيق آخر (مثلًا الرئيسية) نزيله
            if (pkg != overlayPkg && pkg != c.packageName && !isSystemUi(c, pkg)) hide()
            else return
        }
        val v = decide(c, pkg) ?: return
        log(c, "blocked", pkg, v.ruleId)
        show(c, pkg, v, a11y)
    }

    fun hide() {
        val v = overlay ?: return
        overlay = null; overlayPkg = null
        runCatching { overlayWm?.removeView(v) }
    }

    fun goHome(c: Context) {
        c.startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    private val suggestions = listOf("صفحة قرآن؟", "5 دقايق رياضة؟", "مكالمة لوالدك؟", "كوب ماء ونَفَس عميق؟")

    private fun show(c: Context, pkg: String, v: Verdict, a11y: AccessibilityService?) {
        val canApp = Settings.canDrawOverlays(c)
        if (!canApp && a11y == null) { goHome(c); return }
        val dp = c.resources.displayMetrics.density
        val ctx: Context = a11y ?: c
        val wm = ctx.getSystemService(WindowManager::class.java)
        val root = FrameLayout(ctx)
        root.layoutDirection = View.LAYOUT_DIRECTION_RTL
        LockBackground.apply(ctx, root, NativeSettings.cGd(c), NativeSettings.cGm(c))
        val col = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER
            setPadding((28 * dp).toInt(), (48 * dp).toInt(), (28 * dp).toInt(), (32 * dp).toInt())
        }
        root.addView(col, FrameLayout.LayoutParams(-1, -1))
        fun tv(t: String, sz: Float, col0: Int, bold: Boolean = false) = TextView(ctx).apply {
            text = t; textSize = sz; setTextColor(col0); gravity = Gravity.CENTER
            if (bold) typeface = Typeface.DEFAULT_BOLD
            setLineSpacing(0f, 1.3f)
        }
        col.addView(tv(Usage.label(c, pkg), 15f, Color.argb(190, 255, 255, 255)))
        col.addView(tv(v.message, 22f, Color.WHITE, true), LinearLayout.LayoutParams(-1, -2).apply { topMargin = (20 * dp).toInt() })
        col.addView(tv("اقتراح صغير: " + suggestions[(System.currentTimeMillis() / 60000 % suggestions.size).toInt()], 15f, NativeSettings.cGold(c)),
            LinearLayout.LayoutParams(-1, -2).apply { topMargin = (18 * dp).toInt() })

        fun btn(t: String, filled: Boolean, onClick: () -> Unit) = Button(ctx).apply {
            text = t; isAllCaps = false; textSize = 16f
            setTextColor(if (filled) Color.parseColor("#083D2E") else Color.WHITE)
            background = GradientDrawable().apply {
                cornerRadius = 28 * dp
                if (filled) setColor(Color.WHITE) else { setColor(Color.TRANSPARENT); setStroke((1.5f * dp).toInt(), Color.argb(150, 255, 255, 255)) }
            }
            setOnClickListener { onClick() }
        }
        val lp = { LinearLayout.LayoutParams(-1, (50 * dp).toInt()).apply { topMargin = (12 * dp).toInt() } }
        col.addView(btn("تمام", true) { hide(); goHome(c) }, lp().apply { topMargin = (28 * dp).toInt() })
        val snoozeUsed = p(c).getString("snoozeDate", "") == dateKey()
        if (!snoozeUsed) col.addView(btn("استثناء 5 دقايق (مرة في اليوم)", false) {
            p(c).edit().putString("snoozeDate", dateKey()).putLong("snoozeUntil", System.currentTimeMillis() + 5 * 60_000L).putString("snoozePkg", pkg).apply()
            log(c, "snoozed", pkg, v.ruleId); hide()
        }, lp())
        col.addView(btn("أوقف الحجب", false) { askStop(c, ctx, col, dp) }, lp())

        val type = if (canApp) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else 2032 /* TYPE_ACCESSIBILITY_OVERLAY */
        val params = WindowManager.LayoutParams(
            -1, -1, type,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.OPAQUE,
        )
        if (android.os.Build.VERSION.SDK_INT >= 30) params.setFitInsetsTypes(0)
        try {
            wm.addView(root, params)
            overlay = root; overlayPkg = pkg; overlayWm = wm
        } catch (e: Exception) {
            android.util.Log.w("AzkarGuard", "overlay failed (canApp=$canApp, a11y=${a11y != null}): $e")
            goHome(c)
        }
    }

    /** سؤال حسابي صغير قبل الإيقاف (يمنع الضغطة اللاإرادية). */
    private fun askStop(c: Context, ctx: Context, col: LinearLayout, dp: Float) {
        val a = (2..9).random(); val b = (2..9).random()
        val q = TextView(ctx).apply { text = "للتأكيد: $a + $b = ؟"; textSize = 18f; setTextColor(Color.WHITE); gravity = Gravity.CENTER }
        val row = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER }
        val opts = listOf(a + b, a + b + 1, a + b - 1, a + b + 2).shuffled()
        for (o in opts) row.addView(Button(ctx).apply {
            text = "$o"
            setOnClickListener {
                if (o == a + b) {
                    val j = cfg(c).put("enabled", false)
                    save(c, j.toString()); log(c, "disabled", overlayPkg ?: "", "user")
                    hide()
                } else { text = "✕"; isEnabled = false }
            }
        })
        col.addView(q, LinearLayout.LayoutParams(-1, -2).apply { topMargin = (16 * dp).toInt() })
        col.addView(row)
    }

    // ---------------- الفحص الدوري + تنبيهات الحدود ----------------
    private var lastAlertCheck = 0L

    /** يُستدعى كل ~2 ثانية من ListenerService (شبكة أمان بجانب إمكانية الوصول). */
    private var lastLoggedFg: String? = null

    fun tick(c: Context) {
        if (!hasWork(c) || !Usage.granted(c)) return
        val fg = Usage.foregroundNow(c)
        if (fg != lastLoggedFg) { lastLoggedFg = fg; android.util.Log.d("AzkarGuard", "foreground=$fg") }
        if (fg != null) onForeground(c, fg)
        val now = System.currentTimeMillis()
        if (now - lastAlertCheck > 30_000) { lastAlertCheck = now; alerts(c) }
    }

    private fun alerts(c: Context) {
        val j = cfg(c)
        val lim = j.optJSONArray("limits") ?: return
        val sp = p(c)
        val day = dateKey()
        for (i in 0 until lim.length()) {
            val l = lim.getJSONObject(i)
            val target = l.optString("target")
            val limit = l.optInt("limitMin") * 60_000L
            if (limit <= 0) continue
            val used = usedMs(c, target)
            for (th in intArrayOf(50, 80, 100)) {
                if (used * 100 < limit * th) continue
                val key = "alert_${day}_${l.optString("id")}_$th"
                if (sp.getBoolean(key, false)) continue
                sp.edit().putBoolean(key, true).apply()
                notify(c, l.optString("id").hashCode() + th, "وقتك", l.optString("name") + ": وصلت $th٪ من الحد اللي حددته." + if (th == 100) " بكرة يوم جديد." else "")
            }
        }
    }

    private fun notify(c: Context, id: Int, title: String, text: String) {
        try {
            val nm = c.getSystemService(NotificationManager::class.java)
            val ch = "time_alerts"
            nm.createNotificationChannel(android.app.NotificationChannel(ch, "تنبيهات الوقت", NotificationManager.IMPORTANCE_LOW))
            nm.notify(id, Notification.Builder(c, ch).setSmallIcon(android.R.drawable.ic_popup_reminder).setContentTitle(title).setContentText(text).setAutoCancel(true).build())
        } catch (_: Exception) {}
    }

    // ---------------- حالة الأذونات للواجهة ----------------
    fun a11yAvailable(): Boolean = try { Class.forName("com.azkar.azkar.GuardAccessibility"); true } catch (_: Throwable) { false }

    fun a11yEnabled(c: Context): Boolean {
        if (!a11yAvailable()) return false
        val s = Settings.Secure.getString(c.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
        return s.split(':').any { it.equals("${c.packageName}/com.azkar.azkar.GuardAccessibility", true) || it.endsWith("/com.azkar.azkar.GuardAccessibility") }
    }
}

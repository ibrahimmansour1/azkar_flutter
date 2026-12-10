package com.azkar.azkar

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * ويدجتس الشاشة الرئيسية. Flutter يدفع لقطة بيانات (azkar_native/wd) عند كل تغيير،
 * والويدجتس تقرأها وتعرضها. الورد والعدّاد السريع يشتغلان حتى لو التطبيق مقفول (يكتبان في pending_*).
 */
object WidgetData {
    private fun p(c: Context) = c.getSharedPreferences("azkar_native", Context.MODE_PRIVATE)
    fun save(c: Context, json: String) { p(c).edit().putString("wd", json).apply() }

    /** لقطة اليوم فقط؛ لو قديمة (يوم آخر) تُعاد أصفارًا. */
    fun snap(c: Context): JSONObject {
        val o = try { JSONObject(p(c).getString("wd", "{}")) } catch (_: Exception) { JSONObject() }
        if (o.optString("date") != WirdState.dayKey()) {
            return JSONObject().put("date", WirdState.dayKey()).put("stale", true)
                .put("pomoMode", o.optString("pomoMode", "f"))
        }
        return o
    }

    fun native(c: Context) = p(c)

    fun tint(c: Context, v: RemoteViews) {
        if (Build.VERSION.SDK_INT >= 31) {
            try { v.setColorStateList(R.id.root, "setBackgroundTintList", ColorStateList.valueOf(NativeSettings.cGd(c))) } catch (_: Exception) {}
        }
    }

    fun open(c: Context, mode: String?, code: Int): PendingIntent {
        val i = Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        if (mode != null) i.putExtra("mode", mode)
        return PendingIntent.getActivity(c, code, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }

    fun act(c: Context, cls: Class<*>, action: String, code: Int): PendingIntent =
        PendingIntent.getBroadcast(c, code, Intent(c, cls).setAction(action), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

    fun updateAll(c: Context) {
        val m = AppWidgetManager.getInstance(c)
        for (cls in listOf(DhikrWidget::class.java, ProgressWidget::class.java, TasksWidget::class.java, WirdWidget::class.java, PomodoroWidget::class.java, TasbeehWidget::class.java)) {
            val ids = m.getAppWidgetIds(ComponentName(c, cls))
            if (ids.isNotEmpty()) (cls.getDeclaredConstructor().newInstance() as AppWidgetProvider).onUpdate(c, m, ids)
        }
    }

    /** ذكر أو دعاء عشوائي: (النص، الشرح). */
    fun randomText(c: Context): Pair<String, String> {
        val sp = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val pool = ArrayList<Pair<String, String>>()
        try {
            val arr = JSONArray(sp.getString("flutter.items", "[]"))
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                if (o.optBoolean("on", true)) pool.add(Pair(o.getString("text"), o.optString("virtue", "")))
            }
        } catch (_: Exception) {}
        try {
            val txt = c.assets.open("flutter_assets/assets/duas.json").bufferedReader(Charsets.UTF_8).use { it.readText() }
            val secs = JSONObject(txt).getJSONArray("sections")
            for (i in 0 until secs.length()) {
                val s = secs.getJSONObject(i)
                if (!s.optBoolean("popup")) continue
                val its = s.getJSONArray("items")
                for (j in 0 until its.length()) { val d = its.getJSONObject(j); pool.add(Pair(d.getString("text"), d.optString("ref", ""))) }
            }
        } catch (_: Exception) {}
        return if (pool.isEmpty()) Pair("سُبْحَانَ اللَّهِ وَبِحَمْدِهِ", "") else pool.random()
    }
}

abstract class BaseWidget : AppWidgetProvider() {
    abstract fun build(c: Context): RemoteViews
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        val v = try { build(c) } catch (_: Exception) { return }
        for (id in ids) m.updateAppWidget(id, v)
    }
    open fun handle(c: Context, i: Intent) {}
    override fun onReceive(c: Context, i: Intent) {
        super.onReceive(c, i)
        if (i.action != null && !i.action!!.startsWith("android.appwidget")) {
            handle(c, i)
            WidgetData.updateAll(c)
        }
    }
}

class DhikrWidget : BaseWidget() {
    override fun handle(c: Context, i: Intent) {
        if (i.action == "refresh") {
            val (t, s) = WidgetData.randomText(c)
            WidgetData.native(c).edit().putString("wdText", t).putString("wdSub", s).apply()
        }
    }
    override fun build(c: Context): RemoteViews {
        val sp = WidgetData.native(c)
        var t = sp.getString("wdText", "") ?: ""
        var s = sp.getString("wdSub", "") ?: ""
        if (t.isEmpty()) { val r = WidgetData.randomText(c); t = r.first; s = r.second; sp.edit().putString("wdText", t).putString("wdSub", s).apply() }
        val v = RemoteViews(c.packageName, R.layout.widget_dhikr)
        WidgetData.tint(c, v)
        v.setTextViewText(R.id.w_text, t)
        v.setTextViewText(R.id.w_sub, s)
        v.setOnClickPendingIntent(R.id.w_refresh, WidgetData.act(c, DhikrWidget::class.java, "refresh", 11))
        v.setOnClickPendingIntent(R.id.w_text, WidgetData.open(c, null, 12))
        return v
    }
}

class ProgressWidget : BaseWidget() {
    override fun build(c: Context): RemoteViews {
        val d = WidgetData.snap(c)
        val v = RemoteViews(c.packageName, R.layout.widget_progress)
        WidgetData.tint(c, v)
        fun row(i: Int, label: String, a: Int, b: Int) {
            val pct = if (b <= 0) 0 else (a * 100 / b).coerceIn(0, 100)
            val ids = when (i) { 1 -> intArrayOf(R.id.w_l1, R.id.w_v1, R.id.w_p1); 2 -> intArrayOf(R.id.w_l2, R.id.w_v2, R.id.w_p2); 3 -> intArrayOf(R.id.w_l3, R.id.w_v3, R.id.w_p3); else -> intArrayOf(R.id.w_l4, R.id.w_v4, R.id.w_p4) }
            v.setTextViewText(ids[0], label)
            v.setTextViewText(ids[1], "$a/$b")
            v.setProgressBar(ids[2], 100, pct, false)
        }
        row(1, "🟩 العادات", d.optInt("habitsDone"), d.optInt("habitsTotal"))
        row(2, "📖 الورد", d.optInt("wirdToday", WirdState.todayPages(c)), d.optInt("wirdGoal", WirdState.goal(c)))
        row(3, "🤲 الأدعية", d.optInt("duasToday"), d.optInt("duaGoal", 1))
        row(4, "✅ المهام", d.optInt("tasksDone"), d.optInt("tasksTotal"))
        val st = d.optInt("streak")
        v.setTextViewText(R.id.w_streak, if (st > 0) "🔥 $st" else "")
        v.setOnClickPendingIntent(R.id.root, WidgetData.open(c, null, 21))
        return v
    }
}

class TasksWidget : BaseWidget() {
    override fun build(c: Context): RemoteViews {
        val d = WidgetData.snap(c)
        val v = RemoteViews(c.packageName, R.layout.widget_tasks)
        WidgetData.tint(c, v)
        val arr = d.optJSONArray("tasks") ?: JSONArray()
        val dn = d.optInt("tasksDone"); val tot = d.optInt("tasksTotal")
        v.setTextViewText(R.id.w_title, "✅ مهام اليوم  $dn/$tot")
        val rows = intArrayOf(R.id.w_r1, R.id.w_r2, R.id.w_r3, R.id.w_r4, R.id.w_r5)
        val dots = intArrayOf(R.id.w_d1, R.id.w_d2, R.id.w_d3, R.id.w_d4, R.id.w_d5)
        val ts = intArrayOf(R.id.w_t1, R.id.w_t2, R.id.w_t3, R.id.w_t4, R.id.w_t5)
        val ms = intArrayOf(R.id.w_m1, R.id.w_m2, R.id.w_m3, R.id.w_m4, R.id.w_m5)
        val pc = intArrayOf(Color.TRANSPARENT, 0xFFFF6B5E.toInt(), 0xFFFFA726.toInt(), 0xFF64B5F6.toInt(), 0xFFBDBDBD.toInt())
        for (i in 0 until 5) {
            if (i < arr.length()) {
                val o = arr.getJSONObject(i)
                v.setViewVisibility(rows[i], View.VISIBLE)
                v.setTextColor(dots[i], pc[o.optInt("p", 4).coerceIn(1, 4)])
                v.setTextViewText(ts[i], o.optString("t"))
                v.setTextViewText(ms[i], o.optString("time"))
            } else v.setViewVisibility(rows[i], View.GONE)
        }
        v.setTextViewText(R.id.w_empty, if (d.optBoolean("stale") && arr.length() == 0) "افتح التطبيق للتحديث" else if (arr.length() == 0) "🎉 لا مهام متبقية اليوم" else "")
        v.setViewVisibility(R.id.w_empty, if (arr.length() == 0) View.VISIBLE else View.GONE)
        v.setOnClickPendingIntent(R.id.root, WidgetData.open(c, "tasks", 31))
        v.setOnClickPendingIntent(R.id.w_add, WidgetData.open(c, "addTask", 32))
        return v
    }
}

class WirdWidget : BaseWidget() {
    override fun handle(c: Context, i: Intent) {
        if (i.action == "plus") WirdState.addPages(c, 1)
        if (i.action == "minus" && WirdState.todayPages(c) > 0) WirdState.addPages(c, -1)
    }
    override fun build(c: Context): RemoteViews {
        val t = WirdState.todayPages(c); val g = WirdState.goal(c); val pos = WirdState.pos(c)
        val v = RemoteViews(c.packageName, R.layout.widget_wird)
        WidgetData.tint(c, v)
        v.setTextViewText(R.id.w_main, if (t >= g) "✓ $t / $g" else "$t / $g صفحة")
        v.setTextViewText(R.id.w_sub, if (t >= g) "أتممت ورد اليوم، تقبّل الله" else "دورك: صفحة $pos")
        v.setProgressBar(R.id.w_p, 100, (t * 100 / g).coerceIn(0, 100), false)
        v.setOnClickPendingIntent(R.id.w_plus, WidgetData.act(c, WirdWidget::class.java, "plus", 41))
        v.setOnClickPendingIntent(R.id.w_minus, WidgetData.act(c, WirdWidget::class.java, "minus", 42))
        v.setOnClickPendingIntent(R.id.w_read, WidgetData.open(c, "wird", 43))
        return v
    }
}

class PomodoroWidget : BaseWidget() {
    override fun build(c: Context): RemoteViews {
        val d = WidgetData.snap(c)
        val v = RemoteViews(c.packageName, R.layout.widget_pomo)
        WidgetData.tint(c, v)
        val mode = d.optString("pomoMode", "f")
        val run = d.optBoolean("pomoRun")
        val left = if (run) (d.optLong("pomoEnd") - System.currentTimeMillis()).coerceAtLeast(0) else d.optLong("pomoLeft", 25 * 60_000L)
        v.setTextViewText(R.id.w_mode, "🍅 " + (if (mode == "f") "تركيز" else "استراحة") + if (run) "" else " • متوقف")
        val base = SystemClock.elapsedRealtime() + left
        v.setChronometerCountDown(R.id.w_chrono, true)
        v.setChronometer(R.id.w_chrono, base, null, run)
        v.setTextViewText(R.id.w_task, d.optString("pomoTask", ""))
        v.setOnClickPendingIntent(R.id.root, WidgetData.open(c, "pomodoro", 51))
        return v
    }
}

class TasbeehWidget : BaseWidget() {
    private fun pickNext(c: Context): Triple<String, Int, String>? {
        val sp = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return try {
            val arr = JSONArray(sp.getString("flutter.items", "[]"))
            val pool = (0 until arr.length()).map { arr.getJSONObject(it) }.filter { it.optBoolean("on", true) }
            if (pool.isEmpty()) null else pool.random().let { Triple(it.getString("text"), it.optInt("target", 33).coerceAtLeast(1), it.optString("virtue", "")) }
        } catch (_: Exception) { null }
    }

    override fun handle(c: Context, i: Intent) {
        val p = WidgetData.native(c)
        if (i.action == "tap") {
            var cnt = p.getInt("tsCount", 0) + 1
            val target = p.getInt("tsTarget", 33)
            if (cnt >= target) {
                val sp = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                val a = try { JSONArray(sp.getString("flutter.pending_hist", "[]")) } catch (_: Exception) { JSONArray() }
                a.put(JSONObject().put("text", p.getString("tsText", "")).put("count", target).put("ts", System.currentTimeMillis()).put("src", "widget"))
                sp.edit().putString("flutter.pending_hist", a.toString()).apply()
                cnt = 0
                pickNext(c)?.let { p.edit().putString("tsText", it.first).putInt("tsTarget", it.second).apply() }
            }
            p.edit().putInt("tsCount", cnt).apply()
        } else if (i.action == "reset") p.edit().putInt("tsCount", 0).apply()
    }

    override fun build(c: Context): RemoteViews {
        val p = WidgetData.native(c)
        if ((p.getString("tsText", "") ?: "").isEmpty()) {
            val n = pickNext(c)
            p.edit().putString("tsText", n?.first ?: "سُبْحَانَ اللَّهِ").putInt("tsTarget", n?.second ?: 33).apply()
        }
        val v = RemoteViews(c.packageName, R.layout.widget_tasbeeh)
        WidgetData.tint(c, v)
        v.setTextViewText(R.id.w_text, p.getString("tsText", ""))
        v.setTextViewText(R.id.w_count, "${p.getInt("tsCount", 0)} / ${p.getInt("tsTarget", 33)}")
        v.setOnClickPendingIntent(R.id.w_count, WidgetData.act(c, TasbeehWidget::class.java, "tap", 61))
        v.setOnClickPendingIntent(R.id.w_reset, WidgetData.act(c, TasbeehWidget::class.java, "reset", 62))
        return v
    }
}

package com.azkar.azkar

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

/** إعدادات يقرأها كود Android (الخدمة والمنبّهات) بعيدًا عن Flutter. */
object NativeSettings {
    private fun p(c: Context) = c.getSharedPreferences("azkar_native", Context.MODE_PRIVATE)

    fun unlock(c: Context) = p(c).getBoolean("unlock", true)
    fun lockBgId(c: Context) = p(c).getString("lockBgId", "default") ?: "default"
    fun lockColors(c: Context): IntArray = (p(c).getString("lockColors", "") ?: "").split(",").mapNotNull { it.trim().toLongOrNull()?.toInt() }.toIntArray()
    fun lockPattern(c: Context) = p(c).getString("lockPattern", "none") ?: "none"
    fun lockImage(c: Context) = p(c).getString("lockImage", "") ?: ""
    fun lockDim(c: Context) = p(c).getInt("lockDim", 0).coerceIn(0, 80)
    fun strict(c: Context) = p(c).getBoolean("strict", false)
    fun bubbleSize(c: Context) = p(c).getInt("bubbleSize", 64).coerceIn(40, 160)
    fun bubbleShape(c: Context) = p(c).getString("bubbleShape", "circle") ?: "circle"
    fun bubbleAlpha(c: Context) = p(c).getInt("bubbleAlpha", 95).coerceIn(30, 100)
    /** لون الفقاعة: لو اللون المخصّص 0 يُستخدم لون السمة. */
    fun bubbleColor(c: Context): Int { val v = p(c).getInt("bubbleColor", 0); return if (v == 0) cGm(c) else v }
    fun bubbleX(c: Context) = p(c).getInt("bubbleX", -1)
    fun bubbleY(c: Context) = p(c).getInt("bubbleY", -1)
    fun saveBubblePos(c: Context, x: Int, y: Int) = p(c).edit().putInt("bubbleX", x).putInt("bubbleY", y).apply()
    fun popup(c: Context) = p(c).getBoolean("popup", true)
    fun interval(c: Context) = p(c).getInt("interval", 15).coerceAtLeast(1)
    fun duaPopup(c: Context) = p(c).getBoolean("duaPopup", false)
    fun duaInterval(c: Context) = p(c).getInt("duaInterval", 30).coerceAtLeast(1)
    fun cGd(c: Context) = p(c).getInt("cGd", 0xFF083D2E.toInt())
    fun cGm(c: Context) = p(c).getInt("cGm", 0xFF0B5B43.toInt())
    fun cGold(c: Context) = p(c).getInt("cGold", 0xFFD4AF37.toInt())
    fun wLock(c: Context) = p(c).getBoolean("wLock", false)
    fun wStart(c: Context) = p(c).getInt("wStart", 300)
    fun wDur(c: Context) = p(c).getInt("wDur", 10).coerceAtLeast(1)
    fun wUntil(c: Context) = p(c).getBoolean("wUntil", true)
    fun wSkip(c: Context) = p(c).getBoolean("wSkip", false)
    fun wSkipDay(c: Context) = p(c).getString("wSkipDay", "") ?: ""
    fun setWSkipDay(c: Context, d: String) = p(c).edit().putString("wSkipDay", d).apply()
    fun remEn(c: Context, i: Int) = p(c).getBoolean("remEn$i", true)
    fun remMin(c: Context, i: Int) = p(c).getInt("remMin$i", intArrayOf(360, 1050, 1320)[i])

    fun save(c: Context, m: Map<String, Any?>) {
        val e = p(c).edit()
        (m["unlock"] as? Boolean)?.let { e.putBoolean("unlock", it) }
        (m["strict"] as? Boolean)?.let { e.putBoolean("strict", it) }
        (m["lockBgId"] as? String)?.let { e.putString("lockBgId", it) }
        (m["lockColors"] as? String)?.let { e.putString("lockColors", it) }
        (m["lockPattern"] as? String)?.let { e.putString("lockPattern", it) }
        (m["lockImage"] as? String)?.let { e.putString("lockImage", it) }
        (m["lockDim"] as? Number)?.let { e.putInt("lockDim", it.toInt()) }
        (m["bubbleSize"] as? Number)?.let { e.putInt("bubbleSize", it.toInt()) }
        (m["bubbleShape"] as? String)?.let { e.putString("bubbleShape", it) }
        (m["bubbleAlpha"] as? Number)?.let { e.putInt("bubbleAlpha", it.toInt()) }
        (m["bubbleColor"] as? Number)?.let { e.putInt("bubbleColor", it.toInt()) }
        (m["bubbleX"] as? Number)?.let { e.putInt("bubbleX", it.toInt()) }
        (m["bubbleY"] as? Number)?.let { e.putInt("bubbleY", it.toInt()) }
        (m["popup"] as? Boolean)?.let { e.putBoolean("popup", it) }
        (m["interval"] as? Number)?.let { e.putInt("interval", it.toInt()) }
        (m["duaPopup"] as? Boolean)?.let { e.putBoolean("duaPopup", it) }
        (m["duaInterval"] as? Number)?.let { e.putInt("duaInterval", it.toInt()) }
        (m["wLock"] as? Boolean)?.let { e.putBoolean("wLock", it) }
        (m["wStart"] as? Number)?.let { e.putInt("wStart", it.toInt()) }
        (m["wDur"] as? Number)?.let { e.putInt("wDur", it.toInt()) }
        (m["wUntil"] as? Boolean)?.let { e.putBoolean("wUntil", it) }
        (m["wSkip"] as? Boolean)?.let { e.putBoolean("wSkip", it) }
        (m["cGd"] as? Number)?.let { e.putInt("cGd", it.toInt()) }
        (m["cGm"] as? Number)?.let { e.putInt("cGm", it.toInt()) }
        (m["cGold"] as? Number)?.let { e.putInt("cGold", it.toInt()) }
        (m["remEn"] as? List<*>)?.forEachIndexed { i, v -> e.putBoolean("remEn$i", v == true) }
        (m["remMin"] as? List<*>)?.forEachIndexed { i, v -> e.putInt("remMin$i", (v as Number).toInt()) }
        e.apply()
    }

    fun applyAll(c: Context) {
        try {
            if (unlock(c) || popup(c) || duaPopup(c) || wLock(c) || Guard.hasWork(c)) c.startForegroundService(Intent(c, ListenerService::class.java))
            else c.stopService(Intent(c, ListenerService::class.java))
        } catch (_: Exception) {}
        schedulePopup(c)
        scheduleDua(c)
        scheduleWird(c)
        for (i in 0..2) scheduleCategory(c, i)
        Reminders.scheduleAll(c)
        Prayer.restore(c)
    }

    private fun am(c: Context) = c.getSystemService(AlarmManager::class.java)

    private fun pi(c: Context, kind: String, code: Int): PendingIntent = PendingIntent.getBroadcast(
        c, code, Intent(c, AlarmReceiver::class.java).putExtra("kind", kind),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun set(c: Context, at: Long, pi: PendingIntent) {
        val a = am(c)
        if (Build.VERSION.SDK_INT < 31 || a.canScheduleExactAlarms()) a.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        else a.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
    }

    fun schedulePopup(c: Context) {
        val pi = pi(c, "popup", 1)
        if (!popup(c)) { am(c).cancel(pi); return }
        set(c, System.currentTimeMillis() + interval(c) * 60_000L, pi)
    }

    fun scheduleDua(c: Context) {
        val pi = pi(c, "dua", 2)
        if (!duaPopup(c)) { am(c).cancel(pi); return }
        set(c, System.currentTimeMillis() + duaInterval(c) * 60_000L, pi)
    }

    fun scheduleWird(c: Context) {
        val pi = pi(c, "wird", 3)
        if (!wLock(c)) { am(c).cancel(pi); return }
        val m = wStart(c)
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, m / 60); set(Calendar.MINUTE, m % 60)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }
        set(c, cal.timeInMillis, pi)
    }

    fun scheduleCategory(c: Context, i: Int) {
        val pi = pi(c, "cat:$i", 10 + i)
        if (!remEn(c, i)) { am(c).cancel(pi); return }
        val m = remMin(c, i)
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, m / 60); set(Calendar.MINUTE, m % 60)
            set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
        }
        set(c, cal.timeInMillis, pi)
    }
}

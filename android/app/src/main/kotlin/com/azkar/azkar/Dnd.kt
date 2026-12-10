package com.azkar.azkar

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

/**
 * عدم الإزعاج على مستوى الهاتف كله (اختياري، يحتاج Notification Policy Access).
 * القاعدة: لا نترك الهاتف صامتًا — نخزّن الفلتر السابق، ونجدول منبّهًا دقيقًا لاستعادته،
 * ونستعيده أيضًا عند فتح التطبيق وبعد الإقلاع وعند أي تنبيه.
 */
object Dnd {
    private const val CODE = 6000
    private const val GUARD = 99
    private fun p(c: Context) = c.getSharedPreferences("azkar_native", Context.MODE_PRIVATE)
    private fun nm(c: Context) = c.getSystemService(NotificationManager::class.java)
    private fun am(c: Context) = c.getSystemService(AlarmManager::class.java)

    fun granted(c: Context) = nm(c).isNotificationPolicyAccessGranted
    fun active(c: Context) = p(c).getBoolean("dndActive", false)

    fun status(c: Context): Map<String, Any> = mapOf("granted" to granted(c), "active" to active(c), "end" to p(c).getLong("dndEnd", 0L))

    private fun pi(c: Context, code: Int, action: String, end: Long = 0): PendingIntent = PendingIntent.getBroadcast(
        c, CODE + code, Intent(c, DndReceiver::class.java).setAction(action).putExtra("end", end),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun setAt(c: Context, at: Long, pi: PendingIntent) {
        val a = am(c)
        if (Build.VERSION.SDK_INT < 31 || a.canScheduleExactAlarms()) a.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        else a.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
    }

    /** يجدول بداية ونهاية كل نافذة [[start,end],…]. لو نحن داخل نافذة الآن نبدأ فورًا. */
    fun schedule(c: Context, wins: JSONArray) {
        val n = p(c).getInt("dndCount", 0)
        for (i in 0 until n) { am(c).cancel(pi(c, i * 2, "start")); am(c).cancel(pi(c, i * 2 + 1, "end")) }
        val now = System.currentTimeMillis()
        var k = 0
        if (granted(c)) for (i in 0 until minOf(wins.length(), 30)) {
            val w = wins.getJSONArray(i); val s = w.getLong(0); val e = w.getLong(1)
            if (e <= now) continue
            if (s <= now) start(c, e) else setAt(c, s, pi(c, k * 2, "start", e))
            setAt(c, e, pi(c, k * 2 + 1, "end"))
            k++
        }
        p(c).edit().putInt("dndCount", k).apply()
        // لو الصمت شغّال الآن فلا نفقد منبّه النهاية حتى لو الجدول الجديد لا يحتوي هذه النافذة
        val end = p(c).getLong("dndEnd", 0L)
        if (active(c) && end > now) setAt(c, end, pi(c, GUARD, "end"))
    }

    fun start(c: Context, end: Long) {
        if (!granted(c)) { p(c).edit().putString("dndErr", "no_access").apply(); return }
        try {
            if (!active(c)) {
                val prev = nm(c).currentInterruptionFilter
                if (prev == NotificationManager.INTERRUPTION_FILTER_NONE) return // المستخدم مفعّل الصمت التام أصلًا
                p(c).edit().putInt("dndPrev", prev).putBoolean("dndActive", true).apply()
                nm(c).setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
            }
            p(c).edit().putLong("dndEnd", end).apply()
        } catch (_: Exception) {
            p(c).edit().putBoolean("dndActive", false).putString("dndErr", "set_failed").apply()
        }
    }

    fun restoreNow(c: Context) {
        if (!active(c)) return
        try {
            nm(c).setInterruptionFilter(p(c).getInt("dndPrev", NotificationManager.INTERRUPTION_FILTER_ALL))
            p(c).edit().putBoolean("dndActive", false).apply()
            am(c).cancel(pi(c, GUARD, "end"))
        } catch (_: Exception) {
            p(c).edit().putString("dndErr", "restore_failed").apply()
        }
    }

    fun restoreIfExpired(c: Context) {
        if (active(c) && System.currentTimeMillis() >= p(c).getLong("dndEnd", 0L)) restoreNow(c)
    }
}

class DndReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        when (i.action) {
            "start" -> Dnd.start(c, i.getLongExtra("end", 0L))
            "end" -> Dnd.restoreNow(c)
        }
    }
}

/** تغيّر المنطقة الزمنية: نسجّل علامة ليُعيد التطبيق حساب الأوقات والجدولة عند فتحه. */
class TzReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        c.getSharedPreferences("azkar_native", Context.MODE_PRIVATE).edit().putBoolean("tzChanged", true).apply()
    }
}

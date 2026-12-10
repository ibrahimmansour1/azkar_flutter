package com.azkar.azkar

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * جدولة الأذان والتذكيرات في الخلفية (تبقى بعد إعادة التشغيل).
 * Flutter يحسب الأوقات ويرسل JSON:
 *   {"alarms":[{"key":1000,"at":ms,"json":"{...تنبيه...}"}], "mute":[[start,end],...], "dnd":[[start,end],...]}
 * الصوت يشغّله [SoundPlayer] (يدعم asset: لأذان التطبيق الافتراضي وuri:file لأصوات المؤذنين المنزّلة).
 */
object Prayer {
    private fun p(c: Context) = c.getSharedPreferences("azkar_native", Context.MODE_PRIVATE)

    fun apply(c: Context, json: String) {
        p(c).edit().putString("prayerSched", json).apply()
        restore(c)
    }

    /** يعيد جدولة المنبّهات من المخزّن (عند الفتح/بعد الإقلاع) ويلغي القديمة. */
    fun restore(c: Context) {
        val now = System.currentTimeMillis()
        val old = p(c).getString("prayerKeys", "")!!.split(",").mapNotNull { it.toIntOrNull() }
        for (k in old) Reminders.oneShot(c, k, 0, null)
        val keys = ArrayList<Int>()
        try {
            val o = JSONObject(p(c).getString("prayerSched", "{}")!!)
            val a = o.optJSONArray("alarms") ?: JSONArray()
            for (i in 0 until a.length()) {
                val e = a.getJSONObject(i)
                val at = e.getLong("at")
                if (at > now) { Reminders.oneShot(c, e.getInt("key"), at, e.getString("json")); keys.add(e.getInt("key")) }
            }
            Dnd.schedule(c, o.optJSONArray("dnd") ?: JSONArray())
        } catch (_: Exception) {}
        p(c).edit().putString("prayerKeys", keys.joinToString(",")).apply()
        Dnd.restoreIfExpired(c)
    }

    /** هل الوقت الحالي داخل نافذة صمت التطبيق بعد الأذان؟ */
    fun isMuted(c: Context, now: Long = System.currentTimeMillis()): Boolean = try {
        val a = JSONObject(p(c).getString("prayerSched", "{}")!!).optJSONArray("mute") ?: JSONArray()
        (0 until a.length()).any { val w = a.getJSONArray(it); now >= w.getLong(0) && now < w.getLong(1) }
    } catch (_: Exception) { false }
}

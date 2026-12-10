package com.azkar.azkar

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * حالة الورد اللي يقرأها كود Android من تخزين Flutter، مع "pending_wird":
 * الصفحات اللي اتقرأت من الشاشة الإجبارية والتطبيق مقفول، وبيدخّلها Flutter عند فتحه.
 */
object WirdState {
    private fun sp(c: Context) = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

    fun dayKey(cal: Calendar = Calendar.getInstance()) =
        "%04d-%02d-%02d".format(cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH))

    private fun pending(c: Context): JSONArray =
        try { JSONArray(sp(c).getString("flutter.pending_wird", "[]")) } catch (_: Exception) { JSONArray() }

    fun goal(c: Context): Int = sp(c).getLong("flutter.wGoal", 5).toInt().coerceAtLeast(1)

    fun todayPages(c: Context): Int {
        val k = dayKey()
        var n = try { JSONObject(sp(c).getString("flutter.wDays", "{}")).optInt(k, 0) } catch (_: Exception) { 0 }
        val p = pending(c)
        for (i in 0 until p.length()) { val o = p.getJSONObject(i); if (o.optString("date") == k) n += o.optInt("pages") }
        return n
    }

    /** الصفحة اللي دورك عليها (بعد حساب اللي اتقرأ ولم يدخل Flutter بعد). */
    fun pos(c: Context): Int {
        var pos = sp(c).getLong("flutter.wPos", 1).toInt()
        val p = pending(c)
        for (i in 0 until p.length()) pos += p.getJSONObject(i).optInt("pages")
        return ((pos - 1) % 604 + 604) % 604 + 1
    }

    fun addPages(c: Context, n: Int) {
        val p = pending(c)
        p.put(JSONObject().put("date", dayKey()).put("pages", n))
        sp(c).edit().putString("flutter.pending_wird", p.toString()).apply()
    }

    /** هل الورد مطلوب الآن؟ (مفعّل + داخل الفترة أو بعدها لو "حتى أنهيه" + لم يتحقق الهدف). */
    fun due(c: Context): Boolean {
        if (!NativeSettings.wLock(c)) return false
        if (NativeSettings.wSkipDay(c) == dayKey()) return false // تخطّاه اليوم
        val now = Calendar.getInstance()
        val m = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        val s = NativeSettings.wStart(c)
        if (m < s) return false
        if (!NativeSettings.wUntil(c) && m > s + NativeSettings.wDur(c)) return false
        return todayPages(c) < goal(c)
    }
}

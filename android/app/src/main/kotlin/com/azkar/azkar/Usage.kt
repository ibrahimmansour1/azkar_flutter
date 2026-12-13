package com.azkar.azkar

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Process
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/** قياس وقت استخدام التطبيقات من UsageStatsManager (محلي بالكامل، لا يخرج من الجهاز). */
object Usage {
    class Stat(var ms: Long = 0, var opens: Int = 0)

    fun granted(c: Context): Boolean {
        val ops = c.getSystemService(AppOpsManager::class.java)
        val mode = if (android.os.Build.VERSION.SDK_INT >= 29)
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
        else @Suppress("DEPRECATION") ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), c.packageName)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    fun openSettings(c: Context) {
        c.startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    fun dayStart(t: Long = System.currentTimeMillis()): Long = Calendar.getInstance().apply {
        timeInMillis = t
        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    /** وقت المقدمة وعدد الفتحات لكل حزمة في [from, to) — بحساب RESUMED/PAUSED (دقيق للثانية). */
    fun perApp(c: Context, from: Long, to: Long): Map<String, Stat> {
        val out = HashMap<String, Stat>()
        if (!granted(c)) return out
        val usm = c.getSystemService(UsageStatsManager::class.java)
        val ev = usm.queryEvents(from, to) ?: return out
        val e = UsageEvents.Event()
        val start = HashMap<String, Long>()
        var last: String? = null
        while (ev.hasNextEvent()) {
            ev.getNextEvent(e)
            val p = e.packageName ?: continue
            when (e.eventType) {
                1 /* RESUMED */ -> {
                    if (!start.containsKey(p)) start[p] = e.timeStamp
                    if (last != p) out.getOrPut(p) { Stat() }.opens++
                    last = p
                }
                2 /* PAUSED */, 23 /* STOPPED */ -> {
                    val s = start.remove(p)
                    if (s != null) out.getOrPut(p) { Stat() }.ms += (e.timeStamp - s).coerceAtLeast(0)
                }
            }
        }
        for ((p, s) in start) out.getOrPut(p) { Stat() }.ms += (to - s).coerceAtLeast(0)
        return out
    }

    // ---- التطبيق الذي في المقدمة الآن (تحديث تدريجي لتخفيف التكلفة) ----
    private var fgPkg: String? = null
    private var fgQueried = 0L

    @Synchronized
    fun foregroundNow(c: Context): String? {
        if (!granted(c)) return null
        val now = System.currentTimeMillis()
        val from = if (fgQueried == 0L) now - 3_600_000L else fgQueried - 2_000L
        val usm = c.getSystemService(UsageStatsManager::class.java)
        val ev = usm.queryEvents(from, now) ?: return fgPkg
        val e = UsageEvents.Event()
        while (ev.hasNextEvent()) {
            ev.getNextEvent(e)
            when (e.eventType) {
                1 -> fgPkg = e.packageName
                2, 23 -> if (fgPkg == e.packageName) fgPkg = null
            }
        }
        fgQueried = now
        return fgPkg
    }

    // ---- أسماء وتصنيفات ----
    fun label(c: Context, pkg: String): String = try {
        val pm = c.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
    } catch (_: Exception) { pkg }

    private val social = setOf(
        "com.instagram.android", "com.facebook.katana", "com.facebook.lite", "com.twitter.android", "com.zhiliaoapp.musically",
        "com.ss.android.ugc.trill", "com.snapchat.android", "com.reddit.frontpage", "com.pinterest", "com.linkedin.android",
        "com.instagram.barcelona", "com.threads", "org.telegram.messenger",
    )
    private val video = setOf(
        "com.google.android.youtube", "com.netflix.mediaclient", "com.amazon.avod.thirdpartyclient", "tv.twitch.android.app",
        "com.google.android.apps.youtube.music", "com.disney.disneyplus", "com.shahid.android", "com.watchit.vod",
    )
    private val shopping = setOf(
        "com.amazon.mShop.android.shopping", "com.noon.buyerapp", "com.shopee.id", "com.aliexpress.android", "com.alibaba.aliexpresshd",
        "com.jumia.android", "com.temu", "com.einnovation.temu",
    )
    private val newsSet = setOf("com.google.android.apps.magazines", "flipboard.app", "com.cnn.mobile.android.phone", "bbc.mobile.news.ww")

    /** social | video | games | shopping | news | other */
    fun category(c: Context, pkg: String): String {
        if (pkg in social) return "social"
        if (pkg in video) return "video"
        if (pkg in shopping) return "shopping"
        if (pkg in newsSet) return "news"
        return try {
            val ai = c.packageManager.getApplicationInfo(pkg, 0)
            @Suppress("DEPRECATION")
            when {
                ai.category == ApplicationInfo.CATEGORY_GAME || (ai.flags and ApplicationInfo.FLAG_IS_GAME) != 0 -> "games"
                ai.category == ApplicationInfo.CATEGORY_SOCIAL -> "social"
                ai.category == ApplicationInfo.CATEGORY_VIDEO -> "video"
                ai.category == ApplicationInfo.CATEGORY_NEWS -> "news"
                else -> "other"
            }
        } catch (_: Exception) { "other" }
    }

    /** تطبيقات قابلة للتشغيل (للقوائم: الحجب والاستثناءات). تعمل بدون QUERY_ALL_PACKAGES عبر <queries>. */
    fun launchable(c: Context): JSONArray {
        val pm = c.packageManager
        val i = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val arr = JSONArray()
        val seen = HashSet<String>()
        for (ri in pm.queryIntentActivities(i, 0)) {
            val p = ri.activityInfo.packageName
            if (p == c.packageName || !seen.add(p)) continue
            arr.put(JSONObject().put("pkg", p).put("label", ri.loadLabel(pm).toString()).put("cat", category(c, p)).put("exempt", Guard.isExempt(c, p)))
        }
        return arr
    }

    fun toJson(c: Context, m: Map<String, Stat>, minMs: Long = 1000): JSONArray {
        val arr = JSONArray()
        m.entries.filter { it.value.ms >= minMs && it.key != c.packageName && !Guard.isSystemUi(c, it.key) && !Guard.isHome(c, it.key) && !Guard.exemptFor(c, it.key, "all") }
            .sortedByDescending { it.value.ms }
            .forEach { (p, s) ->
                arr.put(JSONObject().put("pkg", p).put("label", label(c, p)).put("cat", category(c, p)).put("ms", s.ms).put("opens", s.opens))
            }
        return arr
    }
}

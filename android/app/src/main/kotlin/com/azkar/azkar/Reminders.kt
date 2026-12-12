package com.azkar.azkar

import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.VibrationEffect
import android.os.Vibrator
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * تنبيه مخصّص بوقت محدد وصوت يختاره المستخدم.
 * days: أيام الأسبوع بنظام 0=الأحد…6=السبت (فارغة = كل يوم). date: yyyy-MM-dd لتنبيه لمرة واحدة.
 * sound: none | default | res:اسم | uri:…
 */
data class Reminder(
    val id: Int, val title: String, val body: String, val h: Int, val m: Int,
    val days: List<Int>, val date: String, val on: Boolean, val sound: String,
    val loud: Boolean, val vibrate: Boolean, val dhikr: Boolean, val vol: Int, val raw: String,
)

object Reminders {
    private const val CODE = 5000
    private fun p(c: Context) = c.getSharedPreferences("azkar_native", Context.MODE_PRIVATE)
    private fun am(c: Context) = c.getSystemService(AlarmManager::class.java)

    fun parse(o: JSONObject): Reminder {
        val d = o.optJSONArray("days") ?: JSONArray()
        return Reminder(
            id = o.optInt("id"), title = o.optString("title", "تنبيه"), body = o.optString("body", ""),
            h = o.optInt("h"), m = o.optInt("m"), days = (0 until d.length()).map { d.getInt(it) },
            date = o.optString("date", ""), on = o.optBoolean("on", true), sound = o.optString("sound", "default"),
            loud = o.optBoolean("loud", false), vibrate = o.optBoolean("vibrate", true), dhikr = o.optBoolean("dhikr", false),
            vol = o.optInt("vol", 100), raw = o.toString(),
        )
    }

    fun saveJson(c: Context, json: String) { p(c).edit().putString("reminders", json).apply() }

    fun all(c: Context): List<Reminder> = try {
        val a = JSONArray(p(c).getString("reminders", "[]"))
        (0 until a.length()).map { parse(a.getJSONObject(it)) }
    } catch (_: Exception) { emptyList() }

    fun find(c: Context, id: Int) = all(c).firstOrNull { it.id == id }

    /** موعد التنبيه القادم بالمللي ثانية، أو null لو انتهى (لمرة واحدة) أو ما له أيام. */
    fun nextTime(r: Reminder): Long? {
        val now = System.currentTimeMillis()
        if (r.date.length == 10) {
            val ps = r.date.split("-")
            val cal = Calendar.getInstance().apply {
                set(ps[0].toInt(), ps[1].toInt() - 1, ps[2].toInt(), r.h, r.m, 0); set(Calendar.MILLISECOND, 0)
            }
            return if (cal.timeInMillis > now) cal.timeInMillis else null
        }
        for (i in 0..7) {
            val cal = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, i)
                set(Calendar.HOUR_OF_DAY, r.h); set(Calendar.MINUTE, r.m); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }
            val dow = cal.get(Calendar.DAY_OF_WEEK) - 1
            if ((r.days.isEmpty() || r.days.contains(dow)) && cal.timeInMillis > now) return cal.timeInMillis
        }
        return null
    }

    private fun pi(c: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        c, CODE + id % 100000, Intent(c, ReminderReceiver::class.java).setAction("rem").putExtra("id", id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    fun cancel(c: Context, id: Int) { am(c).cancel(pi(c, id)) }

    fun schedule(c: Context, r: Reminder) {
        val pi = pi(c, r.id)
        val at = if (r.on) nextTime(r) else null
        if (at == null) { am(c).cancel(pi); return }
        setAt(c, at, pi, alarmClock = r.loud)
    }

    /**
     * Android 12+ يمنع الدقيق (وsetAlarmClock أيضًا) بلا إذن «المنبهات والتذكيرات».
     * بدون الإذن نرجع لتنبيه غير دقيق بدل أن نفقد التنبيه كله بصمت.
     */
    fun canExact(c: Context): Boolean = Build.VERSION.SDK_INT < 31 || am(c).canScheduleExactAlarms()

    private fun setAt(c: Context, at: Long, pi: PendingIntent, alarmClock: Boolean) {
        val a = am(c)
        try {
            if (canExact(c)) {
                if (alarmClock) {
                    val show = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
                    a.setAlarmClock(AlarmManager.AlarmClockInfo(at, show), pi)
                } else a.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
                return
            }
        } catch (_: SecurityException) { /* سُحب الإذن للتو: نكمل بالبديل */ }
        a.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
    }

    /** يعيد جدولة كل التنبيهات ويلغي المحذوفة. */
    fun scheduleAll(c: Context) {
        val list = all(c)
        val old = p(c).getString("remIds", "")!!.split(",").mapNotNull { it.toIntOrNull() }
        for (id in old) if (list.none { it.id == id }) cancel(c, id)
        list.forEach { schedule(c, it) }
        p(c).edit().putString("remIds", list.joinToString(",") { it.id.toString() }).apply()
    }

    /** تنبيه لمرة واحدة بوقت مطلق (يستعمله مؤقت البومودورو). */
    fun oneShot(c: Context, key: Int, at: Long, json: String?) {
        val pi = PendingIntent.getBroadcast(
            c, CODE + 90000 + key, Intent(c, ReminderReceiver::class.java).setAction("oneshot").putExtra("json", json ?: ""),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (json == null) { am(c).cancel(pi); return }
        val loud = try { JSONObject(json).optBoolean("loud", false) } catch (_: Exception) { false }
        setAt(c, at, pi, alarmClock = loud)
    }

    fun fire(c: Context, json: String, force: Boolean = false) {
        if (!force && Prayer.isMuted(c)) return // نافذة الصمت (بعد الأذان): لا صوت ولا إشعار من التطبيق
        try {
            c.startForegroundService(Intent(c, ReminderService::class.java).putExtra("json", json))
        } catch (_: Exception) {
            // أسوأ الأحوال: إشعار صامت بدون خدمة
            try { ReminderService.post(c, parse(JSONObject(json)), null) } catch (_: Exception) {}
        }
    }

    /** نص ذكر عشوائي من أذكار المستخدم المفعّلة. */
    fun randomDhikr(c: Context): String? {
        val sp = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return try {
            val arr = JSONArray(sp.getString("flutter.items", "[]"))
            val pool = (0 until arr.length()).map { arr.getJSONObject(it) }.filter { it.optBoolean("on", true) }
            if (pool.isEmpty()) null else pool.random().getString("text")
        } catch (_: Exception) { null }
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        when (i.action) {
            "rem" -> {
                val r = Reminders.find(c, i.getIntExtra("id", -1)) ?: return
                if (!r.on) return
                Reminders.fire(c, r.raw)
                Reminders.schedule(c, r)
            }
            "oneshot" -> {
                val j = i.getStringExtra("json") ?: return
                if (j.isNotEmpty()) Reminders.fire(c, j)
            }
        }
    }
}

class ReminderService : Service() {
    override fun onBind(i: Intent?): IBinder? = null

    override fun onStartCommand(i: Intent?, flags: Int, startId: Int): Int {
        if (i?.action == "stop") {
            SoundPlayer.stop()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }
        val r = try { Reminders.parse(JSONObject(i?.getStringExtra("json") ?: "")) } catch (_: Exception) { stopSelf(); return START_NOT_STICKY }
        val n = build(this, r)
        val nid = notifId(r)
        try {
            if (Build.VERSION.SDK_INT >= 29) startForeground(nid, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK) else startForeground(nid, n)
        } catch (_: Exception) {
            getSystemService(NotificationManager::class.java).notify(nid, n); stopSelf(); return START_NOT_STICKY
        }
        if (r.vibrate) vibrate()
        val done = {
            try { stopForeground(STOP_FOREGROUND_DETACH) } catch (_: Exception) {}
            stopSelf()
        }
        if (r.sound == "none" || r.sound.isEmpty()) done() else SoundPlayer.play(this, r.sound, r.loud, r.vol, maxMs = (try { JSONObject(r.raw).optLong("maxMs", 60_000) } catch (_: Exception) { 60_000L }), onDone = done)
        return START_NOT_STICKY
    }

    private fun vibrate() {
        try {
            val v = getSystemService(Vibrator::class.java)
            if (Build.VERSION.SDK_INT >= 26) v.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 300, 150, 300), -1)) else @Suppress("DEPRECATION") v.vibrate(longArrayOf(0, 300, 150, 300), -1)
        } catch (_: Exception) {}
    }

    override fun onDestroy() { super.onDestroy() }

    companion object {
        const val CH = "rem_alert"
        const val CH_FALLBACK = "rem_alert_sound" // لو منع النظام تشغيل خدمة الصوت من الخلفية: ينبّه الإشعار نفسه
        fun notifId(r: Reminder) = 7000 + (r.id % 1000)

        fun build(c: Context, r: Reminder, fallback: Boolean = false): Notification {
            val nm = c.getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= 26) {
                val ch = NotificationChannel(CH, "تنبيهاتي", NotificationManager.IMPORTANCE_HIGH)
                ch.setSound(null, null); ch.enableVibration(false)
                nm.createNotificationChannel(ch)
                nm.createNotificationChannel(NotificationChannel(CH_FALLBACK, "تنبيهات (بصوت النظام)", NotificationManager.IMPORTANCE_HIGH))
            }
            val open = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val stop = PendingIntent.getService(c, notifId(r), Intent(c, ReminderService::class.java).setAction("stop"), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val body = if (r.dhikr) (Reminders.randomDhikr(c) ?: r.body) else r.body
            val b = Notification.Builder(c, if (fallback) CH_FALLBACK else CH)
                .setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle(r.title).setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setContentIntent(open).setAutoCancel(true).setCategory(Notification.CATEGORY_REMINDER)
            if (r.sound != "none" && r.sound.isNotEmpty())
                b.addAction(@Suppress("DEPRECATION") Notification.Action.Builder(0, "إيقاف الصوت", stop).build())
            return b.build()
        }

        fun post(c: Context, r: Reminder, n: Notification?) {
            c.getSystemService(NotificationManager::class.java).notify(notifId(r), n ?: build(c, r, fallback = true))
        }
    }
}

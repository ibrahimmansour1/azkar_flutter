package com.azkar.azkar

import android.Manifest
import android.app.AlarmManager
import android.app.Activity
import android.content.Intent
import android.media.RingtoneManager
import android.provider.OpenableColumns
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterFragmentActivity() {
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Dnd.restoreIfExpired(this) // لا نترك الهاتف صامتًا لو انتهت المدة والتطبيق مقفول
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "azkar/native")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "secure" -> {
                    val on = call.arguments as? Boolean ?: false
                    if (on) window.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
                    else window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
                    result.success(null)
                }
                "dial" -> {
                    startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + (call.arguments as? String ?: ""))).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(null)
                }
                "initialMode" -> {
                    val m = intent?.getStringExtra("mode")
                    intent?.removeExtra("mode")
                    result.success(m)
                }
                "apply" -> {
                    @Suppress("UNCHECKED_CAST")
                    NativeSettings.save(this, call.arguments as Map<String, Any?>)
                    NativeSettings.applyAll(this)
                    result.success(null)
                }
                "testPopup" -> {
                    if (Settings.canDrawOverlays(this)) {
                        startService(Intent(this, ListenerService::class.java).setAction(ListenerService.ACTION_POPUP))
                        result.success(true)
                    } else result.success(false)
                }
                "moveToBack" -> { moveTaskToBack(true); result.success(null) }
                "testLock" -> {
                    if (Settings.canDrawOverlays(this)) {
                        startService(Intent(this, ListenerService::class.java).setAction(ListenerService.ACTION_LOCK).putExtra("test", true))
                        result.success(true)
                    } else result.success(false)
                }
                "testWird" -> {
                    if (Settings.canDrawOverlays(this)) {
                        startService(Intent(this, ListenerService::class.java).setAction(ListenerService.ACTION_WIRD).putExtra("test", true))
                        result.success(true)
                    } else result.success(false)
                }
                "scheduleReminders" -> {
                    Reminders.saveJson(this, call.arguments as String)
                    Reminders.scheduleAll(this)
                    result.success(null)
                }
                "testReminder" -> {
                    Reminders.fire(this, call.arguments as String, force = true)
                    result.success(null)
                }
                "schedulePrayer" -> { Prayer.apply(this, call.arguments as String); result.success(null) }
                "timezoneName" -> result.success(java.util.TimeZone.getDefault().id)
                "tzChanged" -> {
                    val sp = getSharedPreferences("azkar_native", MODE_PRIVATE)
                    val f = sp.getBoolean("tzChanged", false)
                    sp.edit().putBoolean("tzChanged", false).apply()
                    result.success(f)
                }
                "dndStatus" -> { Dnd.restoreIfExpired(this); result.success(Dnd.status(this)) }
                "dndOpenSettings" -> {
                    startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                    result.success(null)
                }
                "dndRestore" -> { Dnd.restoreNow(this); result.success(Dnd.status(this)) }
                "usageGranted" -> result.success(Usage.granted(this))
                "usageOpenSettings" -> { Usage.openSettings(this); result.success(null) }
                "usageToday" -> {
                    val now = System.currentTimeMillis()
                    result.success(Usage.toJson(this, Usage.perApp(this, Usage.dayStart(now), now)).toString())
                }
                "usageDay" -> {
                    val a = call.arguments as Map<*, *>
                    result.success(Usage.toJson(this, Usage.perApp(this, (a["from"] as Number).toLong(), (a["to"] as Number).toLong())).toString())
                }
                "launchableApps" -> result.success(Usage.launchable(this).toString())
                "pushGuard" -> {
                    Guard.save(this, call.arguments as String)
                    NativeSettings.applyAll(this)
                    result.success(null)
                }
                "guardEvents" -> result.success(Guard.drainEvents(this))
                "guardInfo" -> result.success(mapOf(
                    "a11yAvailable" to Guard.a11yAvailable(),
                    "a11yEnabled" to Guard.a11yEnabled(this),
                    "overlay" to Settings.canDrawOverlays(this),
                    "usage" to Usage.granted(this),
                    "snoozeUsed" to Guard.snoozeUsedToday(this),
                    "battery" to (getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName)),
                ))
                "openAccessibility" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(null)
                }
                "stopSound" -> { SoundPlayer.stop(); result.success(null) }
                "previewSound" -> {
                    @Suppress("UNCHECKED_CAST")
                    val a = call.arguments as Map<String, Any?>
                    SoundPlayer.play(this, a["spec"] as String, a["loud"] == true, (a["vol"] as? Number)?.toInt() ?: 100, maxMs = 15_000)
                    result.success(null)
                }
                "pickSound" -> pickSound(call.arguments as String, result)
                "pickImage" -> pickImage(result)
                "pomoAlarm" -> {
                    @Suppress("UNCHECKED_CAST")
                    val a = call.arguments as Map<String, Any?>
                    val at = (a["at"] as? Number)?.toLong() ?: 0L
                    Reminders.oneShot(this, 1, at, a["json"] as? String)
                    result.success(null)
                }
                "pushWidgets" -> {
                    WidgetData.save(this, call.arguments as String)
                    WidgetData.updateAll(this)
                    result.success(null)
                }
                "openAppSettings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "has" -> result.success(has(call.arguments as String))
                "request" -> { request(call.arguments as String); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val m = intent.getStringExtra("mode")
        if (m == "unlock") {
            intent.removeExtra("mode")
            channel?.invokeMethod("unlock", null)
        } else if (m != null) {
            intent.removeExtra("mode")
            channel?.invokeMethod("openTab", m)
        }
    }

    private fun has(p: String): Boolean = when (p) {
        "overlay" -> Settings.canDrawOverlays(this)
        "notif" -> Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == android.content.pm.PackageManager.PERMISSION_GRANTED
        "exact" -> Build.VERSION.SDK_INT < 31 || getSystemService(AlarmManager::class.java).canScheduleExactAlarms()
        "battery" -> getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName)
        else -> false
    }

    private fun request(p: String) {
        val pkg = Uri.parse("package:$packageName")
        when (p) {
            "overlay" -> startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, pkg))
            "notif" -> if (Build.VERSION.SDK_INT >= 33) requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
            "exact" -> if (Build.VERSION.SDK_INT >= 31) startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, pkg))
            // نكهة play بدون إذن REQUEST_IGNORE_BATTERY_OPTIMIZATIONS: نفتح قائمة تحسين البطارية بدل النافذة المباشرة
            "battery" -> if (checkSelfPermission("android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS") == android.content.pm.PackageManager.PERMISSION_GRANTED)
                startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, pkg))
            else startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }

    // ---------- اختيار صوت من الجهاز ----------
    private var pending: MethodChannel.Result? = null

    private fun pickSound(kind: String, result: MethodChannel.Result) {
        pending?.success(null)
        pending = result
        try {
            if (kind == "ringtone") {
                val i = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
                    .putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALL)
                    .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                    .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                startActivityForResult(i, 811)
            } else {
                val i = Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("audio/*")
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                startActivityForResult(i, 812)
            }
        } catch (e: Exception) { pending = null; result.success(null) }
    }

    /** يختار صورة من الجهاز ويحفظ نسخة مصغّرة داخل التطبيق (خلفية شاشة القفل). */
    private fun pickImage(result: MethodChannel.Result) {
        pending?.success(null)
        pending = result
        try {
            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*"), 813)
        } catch (e: Exception) { pending = null; result.success(null) }
    }

    private fun saveLockImage(uri: Uri): String? = try {
        val o = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)?.use { android.graphics.BitmapFactory.decodeStream(it, null, o) }
        var sample = 1
        while (o.outWidth / sample > 1800 || o.outHeight / sample > 1800) sample *= 2
        val o2 = android.graphics.BitmapFactory.Options().apply { inSampleSize = sample }
        val bmp = contentResolver.openInputStream(uri)?.use { android.graphics.BitmapFactory.decodeStream(it, null, o2) }
        if (bmp == null) null else {
            val f = java.io.File(filesDir, "lock_bg_" + System.currentTimeMillis() + ".jpg")
            java.io.FileOutputStream(f).use { bmp.compress(android.graphics.Bitmap.CompressFormat.JPEG, 88, it) }
            filesDir.listFiles()?.filter { it.name.startsWith("lock_bg_") && it != f }?.forEach { it.delete() }
            f.absolutePath
        }
    } catch (_: Throwable) { null }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 813) {
            val r = pending ?: return
            pending = null
            val u = if (resultCode == Activity.RESULT_OK) data?.data else null
            r.success(if (u == null) null else saveLockImage(u))
            return
        }
        if (requestCode != 811 && requestCode != 812) return
        val res = pending ?: return
        pending = null
        if (resultCode != Activity.RESULT_OK || data == null) { res.success(null); return }
        val uri: Uri? = if (requestCode == 811)
            (if (Build.VERSION.SDK_INT >= 33) data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
             else @Suppress("DEPRECATION") data.getParcelableExtra<Uri>(RingtoneManager.EXTRA_RINGTONE_PICKED_URI))
        else data.data
        if (uri == null) { res.success(null); return }
        var name = "صوت مخصص"
        try {
            if (requestCode == 812) contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (requestCode == 811) name = RingtoneManager.getRingtone(this, uri)?.getTitle(this) ?: name
            else contentResolver.query(uri, null, null, null, null)?.use { c ->
                val ix = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (c.moveToFirst() && ix >= 0) name = c.getString(ix)
            }
        } catch (_: Exception) {}
        res.success(mapOf("spec" to "uri:$uri", "name" to name))
    }
}

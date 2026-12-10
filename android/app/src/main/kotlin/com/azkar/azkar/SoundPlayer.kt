package com.azkar.azkar

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Handler
import android.os.Looper

/**
 * مشغّل الأصوات الموحّد (للتنبيهات والمعاينة).
 * صيغ المصدر: none | default | res:اسم_ملف_raw | uri:content://… (من منتقي الملفات أو النغمات).
 */
object SoundPlayer {
    private var mp: MediaPlayer? = null
    private val h = Handler(Looper.getMainLooper())
    private var stopper: Runnable? = null
    private var focusReq: AudioFocusRequest? = null
    private var am: AudioManager? = null
    private val focusListener = AudioManager.OnAudioFocusChangeListener { ch ->
        // فقدان التركيز (مكالمة/تطبيق آخر): نوقف الأذان ولا نكمله
        if (ch == AudioManager.AUDIOFOCUS_LOSS || ch == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) h.post { stop() }
    }

    private fun requestFocus(c: Context, attrs: AudioAttributes): Boolean {
        val a = c.getSystemService(AudioManager::class.java); am = a
        return if (Build.VERSION.SDK_INT >= 26) {
            val r = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT).setAudioAttributes(attrs).setOnAudioFocusChangeListener(focusListener).build()
            focusReq = r
            a.requestAudioFocus(r) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            a.requestAudioFocus(focusListener, AudioManager.STREAM_NOTIFICATION, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    }

    private fun releaseFocus() {
        try {
            if (Build.VERSION.SDK_INT >= 26) focusReq?.let { am?.abandonAudioFocusRequest(it) }
            else @Suppress("DEPRECATION") am?.abandonAudioFocus(focusListener)
        } catch (_: Exception) {}
        focusReq = null
    }

    fun resolve(c: Context, spec: String): Uri? = when {
        spec == "none" || spec.isEmpty() -> null
        spec.startsWith("asset:") -> null // يُفتح مباشرة من assets (انظر play)
        spec == "default" -> RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        spec.startsWith("res:") -> {
            val id = c.resources.getIdentifier(spec.removePrefix("res:"), "raw", c.packageName)
            if (id == 0) null else Uri.parse("android.resource://${c.packageName}/$id")
        }
        spec.startsWith("uri:") -> Uri.parse(spec.removePrefix("uri:"))
        else -> null
    }

    /** يشغّل الصوت. [loud] = على قناة المنبّه (يُسمع حتى في وضع الصامت). [onDone] عند الانتهاء أو الفشل. */
    fun play(c: Context, spec: String, loud: Boolean, volPercent: Int, maxMs: Long = 60_000, onDone: () -> Unit = {}) {
        stop()
        val isAsset = spec.startsWith("asset:")
        val uri = resolve(c, spec)
        if (uri == null && !isAsset) { onDone(); return }
        try {
            val p = MediaPlayer()
            val attrs = AudioAttributes.Builder()
                .setUsage(if (loud) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(if (isAsset) AudioAttributes.CONTENT_TYPE_MUSIC else AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
            p.setAudioAttributes(attrs)
            requestFocus(c, attrs)
            if (isAsset) {
                // ملف من assets بدون نسخ (m4a غير مضغوط داخل الـ APK)
                val afd = c.assets.openFd(spec.removePrefix("asset:"))
                p.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                afd.close()
            } else p.setDataSource(c.applicationContext, uri!!)
            val v = (volPercent.coerceIn(0, 100)) / 100f
            p.setVolume(v, v)
            p.setOnCompletionListener { stop(); onDone() }
            p.setOnErrorListener { _, _, _ -> stop(); onDone(); true }
            p.setOnPreparedListener { it.start() }
            p.prepareAsync()
            mp = p
            val r = Runnable { stop(); onDone() }
            stopper = r
            h.postDelayed(r, maxMs)
        } catch (_: Exception) {
            stop(); onDone()
        }
    }

    fun stop() {
        stopper?.let { h.removeCallbacks(it) }
        stopper = null
        try { mp?.stop() } catch (_: Exception) {}
        try { mp?.release() } catch (_: Exception) {}
        mp = null
        releaseFocus()
    }
}

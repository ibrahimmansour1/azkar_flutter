package com.azkar.azkar

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val kind = i.getStringExtra("kind") ?: return
        if (kind == "popup") {
            try {
                c.startForegroundService(Intent(c, ListenerService::class.java).setAction(ListenerService.ACTION_POPUP))
            } catch (_: Exception) {}
            NativeSettings.schedulePopup(c)
        } else if (kind == "dua") {
            try {
                c.startForegroundService(Intent(c, ListenerService::class.java).setAction(ListenerService.ACTION_DUA))
            } catch (_: Exception) {}
            NativeSettings.scheduleDua(c)
        } else if (kind == "wird") {
            Channels.ensure(c)
            val open = PendingIntent.getActivity(
                c, 0, Intent(c, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val n = Notification.Builder(c, Channels.REMIND)
                .setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle("ورد القرآن").setContentText("حان وقت وردك")
                .setContentIntent(open).setAutoCancel(true).build()
            c.getSystemService(NotificationManager::class.java).notify(200, n)
            try {
                c.startForegroundService(Intent(c, ListenerService::class.java).setAction(ListenerService.ACTION_WIRD))
            } catch (_: Exception) {}
            NativeSettings.scheduleWird(c)
        } else if (kind.startsWith("cat:")) {
            val idx = kind.removePrefix("cat:").toInt()
            val title = arrayOf("أذكار الصباح", "أذكار المساء", "أذكار النوم")[idx]
            Channels.ensure(c)
            val open = PendingIntent.getActivity(
                c, 0, Intent(c, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val n = Notification.Builder(c, Channels.REMIND)
                .setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle(title).setContentText("حان وقت $title")
                .setContentIntent(open).setAutoCancel(true).build()
            c.getSystemService(NotificationManager::class.java).notify(100 + idx, n)
            NativeSettings.scheduleCategory(c, idx)
        }
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        NativeSettings.applyAll(c)
    }
}

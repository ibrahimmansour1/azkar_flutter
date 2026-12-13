package com.azkar.azkar

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent

/**
 * نكهة direct فقط. نعرف اسم التطبيق الذي في المقدمة فقط (canRetrieveWindowContent=false):
 *  - يطبّق قواعد الحجب التي حددها المستخدم.
 *  - أثناء «القفل الإجباري» للأذكار يُرجع المستخدم للرئيسية لو حاول فتح تطبيق آخر أو لوحة الإشعارات.
 * لا قراءة لمحتوى الشاشة، لا تسجيل، لا إرسال لأي مكان.
 */
class GuardAccessibility : AccessibilityService() {
    override fun onAccessibilityEvent(e: AccessibilityEvent) {
        if (e.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = e.packageName?.toString() ?: return
        if (Guard.lockActive(this)) {
            if (!Guard.lockAllows(this, pkg)) performGlobalAction(GLOBAL_ACTION_HOME)
            return
        }
        Guard.onForeground(this, pkg, this)
    }

    override fun onInterrupt() {}
}

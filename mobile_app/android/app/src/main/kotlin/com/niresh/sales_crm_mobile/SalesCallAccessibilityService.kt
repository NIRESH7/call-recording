package com.niresh.sales_crm_mobile

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent

/**
 * Adapted from Benojir/Android-Call-Recorder (v2.0.3 non-root mode).
 * Keeps a reference to the active AccessibilityService context so MediaRecorder
 * qualifies for Android 10+ Accessibility audio-input sharing during MODE_IN_CALL.
 */
class SalesCallAccessibilityService : AccessibilityService() {
    companion object {
        @Volatile
        var instance: SalesCallAccessibilityService? = null
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Intentionally empty: no screen scraping or UI interaction.
    }

    override fun onInterrupt() {
        // Keep active recording session until call ends.
    }

    override fun onDestroy() {
        if (instance === this) {
            instance = null
        }
        super.onDestroy()
    }
}

package com.niresh.sales_crm_mobile

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Dual-purpose AccessibilityService:
 * 1) Provides Android 10+ Accessibility audio-input sharing context for backup mic recording.
 * 2) During active Sales CRM calls ONLY, automatically taps the phone's built-in System Dialer
 *    "Record" button as soon as the call connects (client picks up) so the phone's native 2-way
 *    recorder captures both voices cleanly without needing speakerphone.
 */
class SalesCallAccessibilityService : AccessibilityService() {
    companion object {
        @Volatile
        var instance: SalesCallAccessibilityService? = null

        @Volatile
        var autoRecordTappedForCall: Boolean = false

        @Volatile
        var moreMenuTappedForCall: Boolean = false

        @Volatile
        var callStartMs: Long = 0L

        @Volatile
        var lastTapTimeMs: Long = 0L

        fun resetForNewCall() {
            autoRecordTappedForCall = false
            moreMenuTappedForCall = false
            callStartMs = System.currentTimeMillis()
            lastTapTimeMs = 0L
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (!CallRecordingService.isCallActive) return
        val pkg = event?.packageName?.toString() ?: ""
        // Never touch our own app UI
        if (pkg == packageName) return
        tryAutoTapDialerRecord()
    }

    /**
     * Scans the active in-call screen for the native Dialer's "Record" button
     * (and any "Start recording" confirmation dialog). Safe, brand-agnostic,
     * and only fires once per Sales CRM call.
     */
    fun tryAutoTapDialerRecord(): Boolean {
        if (!CallRecordingService.isCallActive) return false

        val roots = mutableListOf<AccessibilityNodeInfo>()
        try {
            rootInActiveWindow?.let { roots.add(it) }
            windows?.forEach { w ->
                w.root?.let { r ->
                    if (r.packageName?.toString() != packageName) {
                        roots.add(r)
                    }
                }
            }
        } catch (_: Exception) {
        }

        if (roots.isEmpty()) return false

        // 1) If we just tapped Record within the last 5 seconds, check for a "Start recording" confirm dialog
        if (autoRecordTappedForCall) {
            if (System.currentTimeMillis() - lastTapTimeMs <= 5000L) {
                for (root in roots) {
                    if (findAndClickConfirmDialog(root)) {
                        return true
                    }
                }
            }
            return true
        }

        // 2) Look for an enabled, un-selected "Record" button on the system dialer
        for (root in roots) {
            if (root.packageName?.toString() == packageName) continue
            if (findAndClickRecordButton(root)) {
                autoRecordTappedForCall = true
                lastTapTimeMs = System.currentTimeMillis()
                return true
            }
        }

        // 3) If Record is hidden inside a "More" menu, tap "More" once after 3.5 seconds
        if (!moreMenuTappedForCall && System.currentTimeMillis() - callStartMs >= 3500L) {
            for (root in roots) {
                if (root.packageName?.toString() == packageName) continue
                if (findAndClickMoreButton(root)) {
                    moreMenuTappedForCall = true
                    return false
                }
            }
        }
        return false
    }

    private fun findAndClickMoreButton(node: AccessibilityNodeInfo?): Boolean {
        if (node == null) return false
        val txt = (node.text?.toString() ?: "").trim().lowercase()
        val desc = (node.contentDescription?.toString() ?: "").trim().lowercase()
        val combined = "$txt $desc".trim()

        if ((combined == "more" || combined == "more options") && node.isEnabled) {
            val target = findClickableAncestor(node)
            if (target != null && target.isEnabled) {
                return target.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }
        }
        for (i in 0 until node.childCount) {
            if (findAndClickMoreButton(node.getChild(i))) return true
        }
        return false
    }

    private fun findAndClickConfirmDialog(node: AccessibilityNodeInfo?): Boolean {
        if (node == null) return false
        val txt = (node.text?.toString() ?: "").trim().lowercase()
        val desc = (node.contentDescription?.toString() ?: "").trim().lowercase()
        val combined = "$txt $desc".trim()

        val isConfirm = combined == "start recording" ||
            combined == "start" ||
            combined == "allow" ||
            combined == "ok" ||
            combined == "continue"

        if (isConfirm && node.isEnabled) {
            val target = findClickableAncestor(node)
            if (target != null) {
                return target.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }
        }

        for (i in 0 until node.childCount) {
            if (findAndClickConfirmDialog(node.getChild(i))) return true
        }
        return false
    }

    private fun findAndClickRecordButton(node: AccessibilityNodeInfo?): Boolean {
        if (node == null) return false

        val txt = (node.text?.toString() ?: "").trim().lowercase()
        val desc = (node.contentDescription?.toString() ?: "").trim().lowercase()
        val viewId = (node.viewIdResourceName ?: "").trim().lowercase()
        val combined = "$txt $desc".trim()

        // Ignore anything that indicates recording is ALREADY active or would STOP recording
        val isStopOrActive = combined.contains("stop") ||
            combined.contains("pause") ||
            combined.contains("recording") ||
            combined.contains("sales crm") ||
            viewId.contains("stop")

        if (!isStopOrActive && !node.isSelected && !node.isChecked && node.isEnabled) {
            val labelMatches = combined == "record" ||
                combined == "call record" ||
                combined == "record call" ||
                combined == "start recording" ||
                combined == "rec" ||
                (combined.contains("record") && !combined.contains("recorder"))

            val idMatches = (viewId.contains("record") &&
                !viewId.contains("recorder") &&
                !viewId.contains("recording_time") &&
                !viewId.contains("timer"))

            if (labelMatches || idMatches) {
                val target = findClickableAncestor(node)
                if (target != null && target.isEnabled && !target.isSelected && !target.isChecked) {
                    return target.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                }
            }
        }

        for (i in 0 until node.childCount) {
            if (findAndClickRecordButton(node.getChild(i))) return true
        }
        return false
    }

    private fun findClickableAncestor(node: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        var cur = node
        var depth = 0
        while (cur != null && depth < 5) {
            if (cur.isClickable && cur.isEnabled) return cur
            cur = cur.parent
            depth++
        }
        return null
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

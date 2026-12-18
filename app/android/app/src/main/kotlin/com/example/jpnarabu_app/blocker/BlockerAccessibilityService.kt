package com.example.jpnarabu_app.blocker

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityWindowInfo
import android.view.inputmethod.InputMethodManager

class BlockerAccessibilityService : AccessibilityService() {

    private val handler = Handler(Looper.getMainLooper())
    private var overlayController: GateOverlayController? = null
    private var screenOn = true
    private var started = false
    private var graceExpiry: Runnable? = null
    private var gracePackage: String? = null

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_SCREEN_OFF -> screenOn = false
                Intent.ACTION_SCREEN_ON -> screenOn = true
                Intent.ACTION_USER_PRESENT -> {
                    screenOn = true
                    handler.postDelayed({ evaluateCurrentForeground() }, 300L)
                }
            }
        }
    }

    private val pollRunnable = object : Runnable {
        override fun run() {
            if (!started) return
            handler.postDelayed(this, POLL_INTERVAL_MS)
            if (screenOn) evaluateCurrentForeground()
        }
    }

    private val systemPackages = setOf(
        "android",
        "com.android.systemui",
        "com.android.permissioncontroller",
        "com.google.android.permissioncontroller",
        "com.lbe.security.miui",
        "com.miui.securitycenter",
    )

    private val imePackages: Set<String> by lazy {
        runCatching {
            val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
            imm.enabledInputMethodList.map { it.packageName }.toSet()
        }.getOrDefault(emptySet())
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        BlockerStore.init(this)
        applyServiceInfo()
        screenOn = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        if (overlayController == null) {
            overlayController = GateOverlayController(
                context = this,
                onPassed = { pkg ->
                    overlayController?.hide(clearTarget = true)
                    scheduleGraceExpiry(pkg)
                },
                onGiveUp = {
                    overlayController?.hide(clearTarget = true)
                    goHome()
                },
                onTimeout = { pkg ->
                    Log.w(TAG, "overlay timeout, beralih ke GateActivity untuk $pkg")
                    startGate(pkg)
                },
            )
        }
        overlayController?.warmUp()
        registerScreenReceiver()
        started = true
        handler.removeCallbacks(pollRunnable)
        handler.postDelayed(pollRunnable, POLL_INTERVAL_MS)
        evaluateCurrentForeground()
        Log.i(TAG, "layanan aksesibilitas tersambung")
    }

    private fun applyServiceInfo() {
        runCatching {
            val info = serviceInfo ?: AccessibilityServiceInfo()
            info.eventTypes =
                AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                AccessibilityEvent.TYPE_WINDOWS_CHANGED
            info.feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            info.notificationTimeout = 100L
            info.flags = info.flags or AccessibilityServiceInfo.FLAG_RETRIEVE_INTERACTIVE_WINDOWS
            serviceInfo = info
        }.onFailure { Log.w(TAG, "gagal memperbarui serviceInfo", it) }
    }

    private fun registerScreenReceiver() {
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(screenReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(screenReceiver, filter)
            }
        }.onFailure { Log.w(TAG, "gagal mendaftarkan penerima layar", it) }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val type = event.eventType
        if (type != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
            type != AccessibilityEvent.TYPE_WINDOWS_CHANGED
        ) {
            return
        }

        BlockerStore.init(this)
        val hint = event.packageName?.toString()?.takeIf { it.isNotBlank() }
        if (hint != null && !isIgnored(hint) && isInteresting(hint)) {
            handleForeground(hint)
        }
        val resolved = resolveForegroundPackage(hint)
        if (resolved != null) handleForeground(resolved)
    }

    private fun isInteresting(pkg: String): Boolean {
        val controller = overlayController
        if (controller != null && controller.isShowing && controller.targetPackage == pkg) {
            return true
        }
        if (BlockerRuntime.gateVisible && BlockerRuntime.gateTarget == pkg) return true
        BlockerStore.init(this)
        if (!BlockerStore.isEnabled()) return false
        return BlockerStore.isBlocked(pkg)
    }

    private fun isIgnored(pkg: String): Boolean =
        pkg == packageName || pkg in systemPackages || pkg in imePackages

    private fun evaluateCurrentForeground() {
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!powerManager.isInteractive) return
        val pkg = resolveForegroundPackage(null) ?: return
        handleForeground(pkg)
    }

    private fun resolveForegroundPackage(hint: String?): String? {
        val top = topApplicationPackage()
        if (top != null) return top
        val rootPkg = runCatching { rootInActiveWindow?.packageName?.toString() }.getOrNull()
        if (!rootPkg.isNullOrBlank() && !isIgnored(rootPkg)) return rootPkg
        return hint?.takeIf { it.isNotBlank() && !isIgnored(it) }
    }

    private fun topApplicationPackage(): String? = runCatching {
        val currentWindows = windows ?: return null
        currentWindows.asSequence()
            .filter { it.type == AccessibilityWindowInfo.TYPE_APPLICATION }
            .sortedByDescending { it.layer }
            .mapNotNull { window ->
                runCatching { window.root?.packageName?.toString() }.getOrNull()
            }
            .firstOrNull { it.isNotBlank() && !isIgnored(it) }
    }.getOrNull()

    private fun handleForeground(rawPackage: String?) {
        val pkg = rawPackage?.takeIf { it.isNotBlank() } ?: return
        if (isIgnored(pkg)) return
        BlockerRuntime.lastForegroundPackage = pkg
        BlockerRuntime.lastForegroundAt = System.currentTimeMillis()

        val controller = overlayController
        val activeTarget = controller?.targetPackage
        if (controller != null && controller.isShowing && activeTarget != null) {
            if (pkg == activeTarget) return
            Log.i(TAG, "foreground pindah ke $pkg, menutup overlay $activeTarget")
            controller.hide(clearTarget = true)
        }

        if (BlockerRuntime.gateTarget == pkg && BlockerRuntime.gateVisible) return

        BlockerStore.init(this)
        if (!BlockerStore.isEnabled()) return

        if (BlockerStore.isUnlocked(pkg)) {
            scheduleGraceExpiry(pkg)
            return
        }
        cancelGraceExpiry()
        if (!BlockerStore.isBlocked(pkg)) return
        val config = BlockerStore.configFor(pkg) ?: return
        launchGate(pkg, config.appLabel)
    }

    private fun launchGate(packageName: String, appLabel: String) {
        cancelGraceExpiry()
        val controller = overlayController
        val shown = if (controller != null) controller.show(packageName, appLabel) else false
        if (shown) {
            Log.i(TAG, "gerbang overlay diminta untuk $packageName")
            return
        }
        Log.w(TAG, "overlay gagal, mencoba GateActivity")
        startGate(packageName)
    }

    private fun startGate(packageName: String): Boolean {
        BlockerRuntime.gateTarget = packageName
        BlockerRuntime.gateVisible = false
        val intent = Intent(this, GateActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            putExtra(GateActivity.EXTRA_TARGET_PKG, packageName)
        }
        return runCatching { startActivity(intent) }
            .onFailure { Log.w(TAG, "gagal membuka GateActivity", it) }
            .isSuccess
    }

    private fun scheduleGraceExpiry(pkg: String) {
        if (gracePackage == pkg && graceExpiry != null) return
        cancelGraceExpiry()
        val until = BlockerStore.graceUntil(pkg)
        val delay = (until - System.currentTimeMillis()).coerceAtLeast(0L) + 200L
        val runnable = Runnable {
            graceExpiry = null
            gracePackage = null
            evaluateCurrentForeground()
        }
        graceExpiry = runnable
        gracePackage = pkg
        handler.postDelayed(runnable, delay)
    }

    private fun cancelGraceExpiry() {
        graceExpiry?.let { handler.removeCallbacks(it) }
        graceExpiry = null
        gracePackage = null
    }

    private fun goHome() {
        val intent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        runCatching { startActivity(intent) }
    }

    override fun onInterrupt() = Unit

    override fun onDestroy() {
        started = false
        handler.removeCallbacks(pollRunnable)
        cancelGraceExpiry()
        runCatching { unregisterReceiver(screenReceiver) }
        overlayController?.destroy()
        overlayController = null
        Log.i(TAG, "layanan aksesibilitas berhenti")
        super.onDestroy()
    }

    companion object {
        private const val TAG = "RiLearnBlocker"
        private const val POLL_INTERVAL_MS = 500L
    }
}

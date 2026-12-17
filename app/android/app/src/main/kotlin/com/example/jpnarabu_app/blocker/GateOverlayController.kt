package com.example.jpnarabu_app.blocker

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.renderer.FlutterUiDisplayListener

@Suppress("DEPRECATION")
class GateOverlayController(
    private val context: Context,
    private val onPassed: (String) -> Unit,
    private val onGiveUp: () -> Unit,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val windowManager =
        context.getSystemService(Context.WINDOW_SERVICE) as WindowManager

    private var engine: FlutterEngine? = null
    private var flutterView: FlutterView? = null
    private var root: FrameLayout? = null
    private var channelHandler: GateChannelHandler? = null
    private var firstFrameListener: FlutterUiDisplayListener? = null

    val isShowing: Boolean
        get() = root != null

    var targetPackage: String? = null
        private set

    fun show(packageName: String, appLabel: String): Boolean {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { show(packageName, appLabel) }
            return true
        }
        if (root != null) {
            if (targetPackage == packageName) return true
            hide(clearTarget = false)
        }

        BlockerRuntime.gateTarget = packageName
        BlockerRuntime.gateVisible = true
        targetPackage = packageName

        val density = context.resources.displayMetrics.density
        val dp: (Int) -> Int = { (it * density).toInt() }
        var newEngine: FlutterEngine? = null
        var newHandler: GateChannelHandler? = null
        var newView: FlutterView? = null
        val container = FrameLayout(context)
        val loadingView = buildLoadingView(appLabel, dp)

        try {
            val createdEngine = FlutterEngine(context)
            newEngine = createdEngine
            val handler = GateChannelHandler(
                packageProvider = { targetPackage ?: packageName },
                onPassed = { pkg -> mainHandler.post { onPassed(pkg) } },
                onGiveUp = { mainHandler.post { onGiveUp() } },
            )
            newHandler = handler
            handler.attach(createdEngine.dartExecutor.binaryMessenger)

            val view = FlutterView(context)
            newView = view
            view.attachToFlutterEngine(createdEngine)

            val listener = object : FlutterUiDisplayListener {
                override fun onFlutterUiDisplayed() {
                    mainHandler.post {
                        if (loadingView.parent != null) {
                            container.removeView(loadingView)
                        }
                        view.removeOnFirstFrameRenderedListener(this)
                    }
                }

                override fun onFlutterUiNoLongerDisplayed() = Unit
            }
            firstFrameListener = listener
            view.addOnFirstFrameRenderedListener(listener)

            container.addView(
                view,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                ),
            )
            container.addView(
                loadingView,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                ),
            )

            val bundlePath = FlutterInjector.instance().flutterLoader().findAppBundlePath()
            createdEngine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(bundlePath, "gateMain"),
            )
            createdEngine.lifecycleChannel.appIsResumed()

            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
                PixelFormat.TRANSLUCENT,
            ).apply {
                gravity = Gravity.TOP or Gravity.START
            }

            windowManager.addView(container, params)

            engine = createdEngine
            channelHandler = handler
            flutterView = view
            root = container
            Log.i(TAG, "overlay Flutter tampil untuk $packageName")
            return true
        } catch (error: Throwable) {
            Log.w(TAG, "gagal menampilkan overlay Flutter", error)
            firstFrameListener = null
            runCatching { newHandler?.detach() }
            runCatching { newView?.detachFromFlutterEngine() }
            runCatching { newEngine?.destroy() }
            targetPackage = null
            if (BlockerRuntime.gateTarget == packageName) {
                BlockerRuntime.gateTarget = null
            }
            BlockerRuntime.gateVisible = false
            return false
        }
    }

    fun hide(clearTarget: Boolean = true) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { hide(clearTarget) }
            return
        }
        val currentRoot = root
        val currentView = flutterView
        val currentEngine = engine
        val currentHandler = channelHandler
        val listener = firstFrameListener
        root = null
        flutterView = null
        engine = null
        channelHandler = null
        firstFrameListener = null

        if (currentView != null && listener != null) {
            runCatching { currentView.removeOnFirstFrameRenderedListener(listener) }
        }
        if (currentRoot != null) {
            runCatching { windowManager.removeView(currentRoot) }
        }
        if (currentView != null) {
            runCatching { currentView.detachFromFlutterEngine() }
        }
        runCatching { currentHandler?.detach() }
        runCatching { currentEngine?.destroy() }

        if (clearTarget) {
            val previous = targetPackage
            targetPackage = null
            if (previous == null || BlockerRuntime.gateTarget == previous) {
                BlockerRuntime.gateTarget = null
            }
            BlockerRuntime.gateVisible = false
        }
    }

    fun destroy() {
        hide(clearTarget = true)
    }

    private fun buildLoadingView(appLabel: String, dp: (Int) -> Int): View {
        val column = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(32), dp(32), dp(32), dp(32))
        }
        val title = TextView(context).apply {
            text = if (appLabel.isBlank()) "Gerbang Hafalan" else appLabel
            setTextColor(Color.WHITE)
            textSize = 20f
        }
        val status = TextView(context).apply {
            text = "Menyiapkan gerbang hafalan..."
            setTextColor(Color.parseColor("#B8B8C2"))
            textSize = 14f
        }
        column.addView(
            ProgressBar(context),
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        column.addView(
            title,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(16) },
        )
        column.addView(
            status,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(6) },
        )
        return FrameLayout(context).apply {
            setBackgroundColor(Color.parseColor("#F20E0E12"))
            addView(
                column,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                ),
            )
        }
    }

    companion object {
        private const val TAG = "RiLearnBlocker"
    }
}

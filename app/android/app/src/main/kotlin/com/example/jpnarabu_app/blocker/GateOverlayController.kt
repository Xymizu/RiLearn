package com.example.jpnarabu_app.blocker

import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugins.GeneratedPluginRegistrant

class GateOverlayController(
    private val context: Context,
    private val onPassed: (String) -> Unit,
    private val onGiveUp: () -> Unit,
    private val onTimeout: (String) -> Unit = {},
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val windowManager =
        context.getSystemService(Context.WINDOW_SERVICE) as WindowManager

    private var engine: FlutterEngine? = null
    private var channelHandler: GateChannelHandler? = null
    private var flutterView: FlutterView? = null
    private var root: FrameLayout? = null
    private var loadingView: View? = null
    private var fallbackRunnable: Runnable? = null
    private var sessionShown = false

    val isShowing: Boolean
        get() = root != null

    var targetPackage: String? = null
        private set

    fun warmUp() {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { warmUp() }
            return
        }
        ensureEngine()
    }

    private fun ensureEngine(): Boolean {
        if (engine != null && channelHandler != null) return true
        var created: FlutterEngine? = null
        var handler: GateChannelHandler? = null
        return try {
            FlutterInjector.instance().flutterLoader().startInitialization(context.applicationContext)
            val flutterEngine = FlutterEngine(context)
            created = flutterEngine
            GeneratedPluginRegistrant.registerWith(flutterEngine)
            val channel = GateChannelHandler(
                packageProvider = { targetPackage ?: "" },
                onPassed = { pkg -> mainHandler.post { onPassed(pkg) } },
                onGiveUp = { mainHandler.post { onGiveUp() } },
                onShown = { mainHandler.post { onSessionShown() } },
            )
            handler = channel
            channel.attach(flutterEngine.dartExecutor.binaryMessenger)
            val bundlePath = FlutterInjector.instance().flutterLoader().findAppBundlePath()
            flutterEngine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(bundlePath, "gateMain"),
            )
            flutterEngine.lifecycleChannel.appIsResumed()
            engine = flutterEngine
            channelHandler = channel
            Log.i(TAG, "engine gerbang overlay dipanaskan")
            true
        } catch (error: Throwable) {
            Log.w(TAG, "gagal menyiapkan engine gerbang overlay", error)
            runCatching { handler?.detach() }
            runCatching { created?.destroy() }
            false
        }
    }

    fun show(packageName: String, appLabel: String): Boolean {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { show(packageName, appLabel) }
            return true
        }
        if (root != null) {
            if (targetPackage == packageName) return true
            hide(clearTarget = false)
        }

        val config = BlockerStore.gateConfigMap(packageName)
        if (config == null) {
            Log.w(TAG, "config gerbang hilang untuk $packageName")
            clearTarget(packageName)
            return false
        }

        BlockerRuntime.gateTarget = packageName
        BlockerRuntime.gateVisible = true
        targetPackage = packageName

        if (!ensureEngine()) {
            clearTarget(packageName)
            return false
        }
        val currentEngine = engine ?: run {
            clearTarget(packageName)
            return false
        }
        val currentHandler = channelHandler ?: run {
            clearTarget(packageName)
            return false
        }

        val density = context.resources.displayMetrics.density
        val dp: (Int) -> Int = { (it * density).toInt() }
        var newView: FlutterView? = null
        val container = FrameLayout(context)
        val loading = buildLoadingView(appLabel, dp)

        try {
            val view = FlutterView(context)
            newView = view
            view.attachToFlutterEngine(currentEngine)

            container.addView(
                view,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                ),
            )
            container.addView(
                loading,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                ),
            )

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

            flutterView = view
            root = container
            loadingView = loading
            sessionShown = false

            val timeout = Runnable {
                if (root == container && !sessionShown) {
                    Log.w(
                        TAG,
                        "overlay tidak siap dalam ${SHOW_TIMEOUT_MS}ms, fallback ke GateActivity",
                    )
                    val pkg = targetPackage
                    hide(clearTarget = true)
                    if (pkg != null) onTimeout(pkg)
                }
            }
            fallbackRunnable = timeout
            mainHandler.postDelayed(timeout, SHOW_TIMEOUT_MS)

            currentHandler.openSession(config)
            Log.i(TAG, "overlay Flutter tampil untuk $packageName")
            return true
        } catch (error: Throwable) {
            Log.w(TAG, "gagal menampilkan overlay Flutter", error)
            cancelFallback()
            if (loading.parent != null) container.removeView(loading)
            runCatching { newView?.detachFromFlutterEngine() }
            runCatching { windowManager.removeView(container) }
            root = null
            flutterView = null
            loadingView = null
            clearTarget(packageName)
            return false
        }
    }

    private fun onSessionShown() {
        if (root == null) return
        cancelFallback()
        sessionShown = true
        val loading = loadingView
        val container = root
        if (loading != null && container != null && loading.parent != null) {
            container.removeView(loading)
        }
        loadingView = null
        Log.d(TAG, "overlay siap menampilkan gerbang")
    }

    fun hide(clearTarget: Boolean = true) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { hide(clearTarget) }
            return
        }
        cancelFallback()
        sessionShown = false

        val currentRoot = root
        val currentView = flutterView
        val currentHandler = channelHandler
        root = null
        flutterView = null
        loadingView = null

        if (currentRoot != null) {
            runCatching { windowManager.removeView(currentRoot) }
        }
        if (currentView != null) {
            runCatching { currentView.detachFromFlutterEngine() }
        }
        runCatching { currentHandler?.closeSession() }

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
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { destroy() }
            return
        }
        hide(clearTarget = true)
        runCatching { channelHandler?.detach() }
        runCatching { engine?.destroy() }
        channelHandler = null
        engine = null
    }

    private fun cancelFallback() {
        fallbackRunnable?.let { mainHandler.removeCallbacks(it) }
        fallbackRunnable = null
    }

    private fun clearTarget(packageName: String) {
        targetPackage = null
        if (BlockerRuntime.gateTarget == packageName) {
            BlockerRuntime.gateTarget = null
        }
        BlockerRuntime.gateVisible = false
    }

    private fun buildLoadingView(appLabel: String, dp: (Int) -> Int): View {
        val column = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(32), dp(32), dp(32), dp(32))
        }
        val icon = ImageView(context).apply {
            setImageDrawable(context.applicationInfo.loadIcon(context.packageManager))
            scaleType = ImageView.ScaleType.CENTER_INSIDE
            setPadding(dp(14), dp(14), dp(14), dp(14))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(22).toFloat()
                setColor(Color.parseColor("#FF2A2D34"))
                setStroke(dp(1), Color.parseColor("#1AFFFFFF"))
            }
        }
        column.addView(
            icon,
            LinearLayout.LayoutParams(dp(76), dp(76)),
        )
        val title = TextView(context).apply {
            text = "RiLearn"
            setTextColor(Color.WHITE)
            textSize = 24f
            typeface = android.graphics.Typeface.DEFAULT_BOLD
        }
        column.addView(
            title,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(18) },
        )
        if (appLabel.isNotBlank()) {
            val target = TextView(context).apply {
                text = "untuk $appLabel"
                setTextColor(Color.parseColor("#FF9A9EA7"))
                textSize = 14f
            }
            column.addView(
                target,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { topMargin = dp(4) },
            )
        }
        val progress = ProgressBar(
            context,
            null,
            android.R.attr.progressBarStyleSmall,
        ).apply {
            progressTintList = ColorStateList.valueOf(Color.parseColor("#FF0A6CFF"))
            indeterminateTintList = ColorStateList.valueOf(Color.parseColor("#FF0A6CFF"))
        }
        column.addView(
            progress,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(22) },
        )
        val status = TextView(context).apply {
            text = "Menyiapkan gerbang hafalan..."
            setTextColor(Color.parseColor("#FFB8B8C2"))
            textSize = 13f
        }
        column.addView(
            status,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(10) },
        )
        return FrameLayout(context).apply {
            setBackgroundColor(Color.parseColor("#FF0E0E12"))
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
        private const val SHOW_TIMEOUT_MS = 3500L
    }
}

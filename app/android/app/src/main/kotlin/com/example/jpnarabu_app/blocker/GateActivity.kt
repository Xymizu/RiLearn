package com.example.jpnarabu_app.blocker

import android.content.Intent
import android.os.Bundle
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class GateActivity : FlutterActivity() {

    companion object {
        const val EXTRA_TARGET_PKG = "target_pkg"
        private const val TAG = "RiLearnBlocker"
    }

    private var targetPackage: String = ""
    private var channelHandler: GateChannelHandler? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        targetPackage = intent?.getStringExtra(EXTRA_TARGET_PKG).orEmpty()
        super.onCreate(savedInstanceState)
        BlockerStore.init(this)
        if (targetPackage.isEmpty()) {
            Log.w(TAG, "target kosong, menutup GateActivity")
            finish()
            return
        }
        BlockerRuntime.gateTarget = targetPackage
        Log.i(TAG, "GateActivity dibuat untuk target=$targetPackage")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val newTarget = intent.getStringExtra(EXTRA_TARGET_PKG).orEmpty()
        if (newTarget.isNotBlank() && newTarget != targetPackage) {
            targetPackage = newTarget
            BlockerRuntime.gateTarget = newTarget
            Log.i(TAG, "GateActivity ganti target ke $newTarget, memuat ulang")
            finish()
            startActivity(
                Intent(this, GateActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP,
                    )
                    putExtra(EXTRA_TARGET_PKG, newTarget)
                },
            )
        }
    }

    override fun getDartEntrypointFunctionName(): String = "gateMain"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        BlockerStore.init(this)
        val handler = GateChannelHandler(
            packageProvider = { targetPackage },
            onPassed = { _ ->
                runOnUiThread { finish() }
            },
            onGiveUp = {
                runOnUiThread { goHome() }
            },
        )
        handler.attach(flutterEngine.dartExecutor.binaryMessenger)
        channelHandler = handler
    }

    override fun onResume() {
        super.onResume()
        BlockerRuntime.gateVisible = true
        Log.d(TAG, "GateActivity terlihat")
    }

    override fun onPause() {
        BlockerRuntime.gateVisible = false
        super.onPause()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        goHome()
    }

    private fun goHome() {
        startActivity(
            Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_HOME)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            },
        )
        finish()
    }

    override fun onDestroy() {
        channelHandler?.detach()
        channelHandler = null
        if (BlockerRuntime.gateTarget == targetPackage) {
            BlockerRuntime.gateTarget = null
        }
        BlockerRuntime.gateVisible = false
        Log.i(TAG, "GateActivity ditutup")
        super.onDestroy()
    }
}

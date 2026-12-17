package com.example.jpnarabu_app.blocker

import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class GateChannelHandler(
    private val packageProvider: () -> String,
    private val onPassed: (String) -> Unit,
    private val onGiveUp: () -> Unit,
) {
    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger) {
        val methodChannel = MethodChannel(messenger, CHANNEL)
        channel = methodChannel
        methodChannel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getConfig" -> {
                        val pkg = packageProvider()
                        val config = if (pkg.isEmpty()) null else BlockerStore.gateConfigMap(pkg)
                        Log.d(TAG, "getConfig target=$pkg ada=${config != null}")
                        result.success(config)
                    }

                    "recordDelta" -> {
                        val raw = call.arguments as? String
                        if (raw != null) {
                            BlockerStore.enqueueDelta(raw)
                            Log.d(TAG, "delta hafalan dicatat")
                        }
                        result.success(null)
                    }

                    "passGate" -> {
                        val pkg = packageProvider()
                        val graceMinutes =
                            BlockerStore.configFor(pkg)?.graceMinutes ?: 10
                        if (pkg.isNotEmpty()) {
                            BlockerStore.unlock(pkg, graceMinutes)
                        }
                        Log.i(TAG, "gerbang lulus untuk $pkg, akses $graceMinutes menit")
                        result.success(null)
                        onPassed(pkg)
                    }

                    "giveUp" -> {
                        Log.i(TAG, "pengguna keluar dari gerbang")
                        result.success(null)
                        onGiveUp()
                    }

                    else -> result.notImplemented()
                }
            } catch (error: Throwable) {
                result.error("gate_error", error.message, null)
            }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    companion object {
        const val CHANNEL = "rilearn/blocker/gate"
        private const val TAG = "RiLearnBlocker"
    }
}

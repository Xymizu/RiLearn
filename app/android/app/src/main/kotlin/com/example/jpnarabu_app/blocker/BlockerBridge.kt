package com.example.jpnarabu_app.blocker

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class BlockerBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    companion object {
        const val CHANNEL = "rilearn/blocker"
    }

    private val channel = MethodChannel(messenger, CHANNEL)

    fun attach() {
        BlockerStore.init(activity)
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "isSupported" -> result.success(true)
                    "getStatus" -> result.success(status())
                    "isAccessibilityEnabled" -> result.success(isAccessibilityEnabled())
                    "openAccessibilitySettings" -> {
                        openSettings(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                        result.success(null)
                    }

                    "openBatteryOptimizationSettings" -> {
                        openSettings(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        result.success(null)
                    }

                    "openOverlaySettings" -> {
                        openSettings(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.fromParts("package", activity.packageName, null),
                        )
                        result.success(null)
                    }

                    "openAppDetails" -> {
                        openSettings(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", activity.packageName, null),
                        )
                        result.success(null)
                    }

                    "listLaunchableApps" -> result.success(listLaunchableApps())
                    "getBlockedApps" ->
                        result.success(BlockerStore.getBlockedApps().map { it.toMap() })
                    "setBlockedApps" -> {
                        val parsed = parseBlockedApps(call.arguments as? List<*>)
                        BlockerStore.saveBlockedApps(parsed)
                        result.success(null)
                    }

                    "setBlockerEnabled" -> {
                        BlockerStore.setEnabled(call.arguments as? Boolean ?: false)
                        result.success(null)
                    }

                    "takePendingDeltas" -> result.success(takePendingDeltas())
                    "pendingDeltaCount" -> result.success(BlockerStore.pendingDeltaCount())
                    else -> result.notImplemented()
                }
            } catch (error: Throwable) {
                result.error("blocker_error", error.message, null)
            }
        }
    }

    private fun status(): Map<String, Any> {
        val powerManager =
            activity.getSystemService(Context.POWER_SERVICE) as PowerManager
        return mapOf(
            "supported" to true,
            "blockerEnabled" to BlockerStore.isEnabled(),
            "accessibilityEnabled" to isAccessibilityEnabled(),
            "batteryOptimized" to !powerManager.isIgnoringBatteryOptimizations(
                activity.packageName,
            ),
            "pendingDeltaCount" to BlockerStore.pendingDeltaCount(),
            "overlayGranted" to Settings.canDrawOverlays(activity),
        )
    }

    private fun isAccessibilityEnabled(): Boolean {
        val expected = android.content.ComponentName(
            activity,
            BlockerAccessibilityService::class.java,
        )
        val enabled = Settings.Secure.getString(
            activity.contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ).orEmpty()
        if (enabled.isEmpty()) return false
        return enabled.split(':').any { entry ->
            entry.equals(expected.flattenToString(), ignoreCase = true) ||
                entry.equals(expected.flattenToShortString(), ignoreCase = true)
        }
    }

    @Suppress("DEPRECATION")
    private fun listLaunchableApps(): List<Map<String, String>> {
        val packageManager = activity.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(
                intent,
                android.content.pm.PackageManager.ResolveInfoFlags.of(0L),
            )
        } else {
            packageManager.queryIntentActivities(intent, 0)
        }
        val self = activity.packageName
        val seen = mutableSetOf<String>()
        val result = mutableListOf<Map<String, String>>()
        for (info in resolved) {
            val packageName = info.activityInfo?.packageName ?: continue
            if (packageName == self || !seen.add(packageName)) continue
            val label = runCatching { info.loadLabel(packageManager).toString() }
                .getOrDefault(packageName)
                .ifBlank { packageName }
            result.add(
                mapOf(
                    "packageName" to packageName,
                    "appLabel" to label,
                ),
            )
        }
        return result.sortedBy { it["appLabel"]?.lowercase() }
    }

    private fun parseBlockedApps(raw: List<*>?): List<BlockedAppConfig> {
        if (raw == null) return emptyList()
        return raw.mapNotNull { item ->
            val map = item as? Map<*, *> ?: return@mapNotNull null
            val packageName = map["packageName"] as? String ?: return@mapNotNull null
            BlockedAppConfig(
                packageName = packageName,
                appLabel = map["appLabel"] as? String ?: packageName,
                deckId = map["deckId"] as? String ?: "",
                targetType = map["targetType"] as? String ?: "cards",
                targetCards = (map["targetCards"] as? Number)?.toInt() ?: 10,
                targetMinutes = (map["targetMinutes"] as? Number)?.toInt() ?: 5,
                graceMinutes = (map["graceMinutes"] as? Number)?.toInt() ?: 10,
                enabled = map["enabled"] as? Boolean ?: true,
            )
        }
    }

    private fun takePendingDeltas(): List<Map<String, Any?>> {
        val raw = BlockerStore.takeDeltasJson()
        val deltas = mutableListOf<Map<String, Any?>>()
        runCatching {
            val array = JSONArray(raw)
            for (index in 0 until array.length()) {
                val obj = array.optJSONObject(index) ?: continue
                val map = mutableMapOf<String, Any?>()
                obj.keys().forEach { key ->
                    val value = obj.get(key)
                    map[key] = if (value == JSONObject.NULL) null else value
                }
                deltas.add(map)
            }
        }
        return deltas
    }

    private fun openSettings(action: String, data: Uri? = null) {
        val intent = Intent(action).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (data != null) setData(data)
        }
        runCatching { activity.startActivity(intent) }
    }
}

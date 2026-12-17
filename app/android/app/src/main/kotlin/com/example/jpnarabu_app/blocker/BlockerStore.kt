package com.example.jpnarabu_app.blocker

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

data class BlockedAppConfig(
    val packageName: String,
    val appLabel: String,
    val deckId: String,
    val targetType: String,
    val targetCards: Int,
    val targetMinutes: Int,
    val graceMinutes: Int,
    val enabled: Boolean,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("packageName", packageName)
        put("appLabel", appLabel)
        put("deckId", deckId)
        put("targetType", targetType)
        put("targetCards", targetCards)
        put("targetMinutes", targetMinutes)
        put("graceMinutes", graceMinutes)
        put("enabled", enabled)
    }

    fun toMap(): Map<String, Any> = mapOf(
        "packageName" to packageName,
        "appLabel" to appLabel,
        "deckId" to deckId,
        "targetType" to targetType,
        "targetCards" to targetCards,
        "targetMinutes" to targetMinutes,
        "graceMinutes" to graceMinutes,
        "enabled" to enabled,
    )

    companion object {
        fun fromJson(obj: JSONObject): BlockedAppConfig = BlockedAppConfig(
            packageName = obj.optString("packageName"),
            appLabel = obj.optString("appLabel"),
            deckId = obj.optString("deckId"),
            targetType = obj.optString("targetType", "cards"),
            targetCards = obj.optInt("targetCards", 10).coerceAtLeast(1),
            targetMinutes = obj.optInt("targetMinutes", 5).coerceAtLeast(1),
            graceMinutes = obj.optInt("graceMinutes", 10).coerceAtLeast(1),
            enabled = obj.optBoolean("enabled", true),
        )
    }
}

object BlockerStore {
    private const val PREFS = "rilearn_blocker"
    private const val KEY_APPS = "blocked_apps"
    private const val KEY_ENABLED = "blocker_enabled"
    private const val KEY_GRACE = "grace_until"
    private const val KEY_DELTAS = "pending_deltas"
    private const val MAX_DELTAS = 1000

    private var prefs: SharedPreferences? = null

    @Volatile
    private var appsCache: List<BlockedAppConfig>? = null

    @Volatile
    private var enabledCache: Boolean? = null

    private val unlockUntil = mutableMapOf<String, Long>()

    @Synchronized
    fun init(context: Context) {
        if (prefs != null) return
        val shared = context.applicationContext.getSharedPreferences(
            PREFS,
            Context.MODE_PRIVATE,
        )
        prefs = shared
        shared.registerOnSharedPreferenceChangeListener { _, key ->
            when (key) {
                KEY_APPS -> appsCache = null
                KEY_ENABLED -> enabledCache = null
                KEY_GRACE -> loadGrace()
            }
        }
        loadGrace()
    }

    private fun prefs(): SharedPreferences =
        prefs ?: error("BlockerStore.init() belum dipanggil")

    @Synchronized
    private fun loadGrace() {
        unlockUntil.clear()
        val raw = prefs().getString(KEY_GRACE, null) ?: return
        runCatching {
            val obj = JSONObject(raw)
            obj.keys().forEach { key -> unlockUntil[key] = obj.optLong(key, 0L) }
        }
    }

    @Synchronized
    private fun persistGrace() {
        val now = System.currentTimeMillis()
        unlockUntil.entries.removeAll { it.value <= now }
        val obj = JSONObject()
        unlockUntil.forEach { (key, value) -> obj.put(key, value) }
        prefs().edit().putString(KEY_GRACE, obj.toString()).apply()
    }

    fun isEnabled(): Boolean =
        enabledCache ?: prefs().getBoolean(KEY_ENABLED, false).also { enabledCache = it }

    fun setEnabled(value: Boolean) {
        enabledCache = value
        prefs().edit().putBoolean(KEY_ENABLED, value).apply()
    }

    @Synchronized
    fun getBlockedApps(): List<BlockedAppConfig> {
        appsCache?.let { return it }
        val raw = prefs().getString(KEY_APPS, null)
        val list = ArrayList<BlockedAppConfig>()
        if (!raw.isNullOrEmpty()) {
            runCatching {
                val array = JSONArray(raw)
                for (index in 0 until array.length()) {
                    array.optJSONObject(index)?.let { list.add(BlockedAppConfig.fromJson(it)) }
                }
            }
        }
        appsCache = list
        return list
    }

    @Synchronized
    fun saveBlockedApps(apps: List<BlockedAppConfig>) {
        val array = JSONArray()
        apps.forEach { array.put(it.toJson()) }
        prefs().edit().putString(KEY_APPS, array.toString()).apply()
        appsCache = apps
    }

    fun getBlockedPackages(): Set<String> {
        if (!isEnabled()) return emptySet()
        return getBlockedApps()
            .filter { it.enabled }
            .map { it.packageName }
            .toSet()
    }

    fun isBlocked(packageName: String): Boolean =
        getBlockedApps().any { it.packageName == packageName && it.enabled }

    fun configFor(packageName: String): BlockedAppConfig? =
        getBlockedApps().firstOrNull { it.packageName == packageName && it.enabled }

    @Synchronized
    fun isUnlocked(packageName: String): Boolean =
        graceUntil(packageName) > System.currentTimeMillis()

    @Synchronized
    fun graceUntil(packageName: String): Long = unlockUntil[packageName] ?: 0L

    @Synchronized
    fun unlock(packageName: String, minutes: Int) {
        unlockUntil[packageName] =
            System.currentTimeMillis() + minutes.coerceAtLeast(1) * 60_000L
        persistGrace()
    }

    @Synchronized
    fun enqueueDelta(deltaJson: String) {
        val array = runCatching {
            JSONArray(prefs().getString(KEY_DELTAS, "[]"))
        }.getOrDefault(JSONArray())
        runCatching { array.put(JSONObject(deltaJson)) }
        while (array.length() > MAX_DELTAS) {
            array.remove(0)
        }
        prefs().edit().putString(KEY_DELTAS, array.toString()).apply()
    }

    @Synchronized
    fun pendingDeltaCount(): Int = runCatching {
        JSONArray(prefs().getString(KEY_DELTAS, "[]")).length()
    }.getOrDefault(0)

    @Synchronized
    fun takeDeltasJson(): String {
        val raw = prefs().getString(KEY_DELTAS, "[]") ?: "[]"
        prefs().edit().remove(KEY_DELTAS).apply()
        return raw
    }

    fun gateConfigMap(packageName: String): Map<String, Any>? =
        configFor(packageName)?.toMap()
}

package com.example.jpnarabu_app.blocker

object BlockerRuntime {
    @Volatile
    var gateTarget: String? = null

    @Volatile
    var gateVisible: Boolean = false

    @Volatile
    var lastForegroundPackage: String? = null

    @Volatile
    var lastForegroundAt: Long = 0L
}

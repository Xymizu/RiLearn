package com.example.jpnarabu_app

import com.example.jpnarabu_app.blocker.BlockerBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        BlockerBridge(this, flutterEngine.dartExecutor.binaryMessenger).attach()
    }
}

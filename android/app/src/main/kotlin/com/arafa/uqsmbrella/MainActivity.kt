package com.arafa.uqsmbrella

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var player: PcmPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        player = PcmPlayer(flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onDestroy() {
        player?.dispose()
        player = null
        super.onDestroy()
    }
}

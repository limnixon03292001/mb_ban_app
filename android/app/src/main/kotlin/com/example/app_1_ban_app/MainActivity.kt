package com.example.app_1_ban_app

import android.content.Intent
import com.example.app_1_ban_app.channel.AppBlockerChannelHandler
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {

    private var channelHandler: AppBlockerChannelHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channelHandler = AppBlockerChannelHandler(this).also {
            it.attach(flutterEngine.dartExecutor.binaryMessenger)
        }
    }

    @Deprecated("Needed for the screen-lock confirmation on Android 7-10.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (channelHandler?.onActivityResult(requestCode, resultCode) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channelHandler?.detach()
        channelHandler = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

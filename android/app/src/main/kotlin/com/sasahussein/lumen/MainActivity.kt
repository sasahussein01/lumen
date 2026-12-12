package com.sasahussein.lumen

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "lumen/terminal"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        TerminalService.start(this)
                        result.success(true)
                    }
                    "stop" -> {
                        TerminalService.stop(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        // The notification's stop action asks the running app to close the
        // socket itself, so the link dies immediately rather than lingering.
        TerminalService.onStopRequested = {
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
                .invokeMethod("stopFromNotification", null)
        }
    }

    override fun onDestroy() {
        TerminalService.onStopRequested = null
        super.onDestroy()
    }
}

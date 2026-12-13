package com.sasahussein.lumen

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "lumen/terminal"

    /// Pictures shared into Lumen from another app. The bytes are copied into
    /// the app's own cache first, because the uri the sender handed over can
    /// stop being readable the moment its activity goes away.
    private val shareChannel = "lumen/share"
    private var shareChannelRef: MethodChannel? = null
    private var pendingShare: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleShare(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShare(intent)
    }

    private fun handleShare(intent: Intent?) {
        if (intent == null || intent.action != Intent.ACTION_SEND) return
        if (intent.type?.startsWith("image/") != true) return
        val uri: Uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        } ?: return
        try {
            val dir = File(cacheDir, "shared")
            if (!dir.exists()) dir.mkdirs()
            val name = "shared-${System.currentTimeMillis()}.jpg"
            val target = File(dir, name)
            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            }
            deliver(target.absolutePath)
        } catch (e: Exception) {
            // A share that cannot be read is dropped rather than crashing the
            // app he just switched to.
        }
    }

    private fun deliver(path: String) {
        val channel = shareChannelRef
        if (channel == null) {
            pendingShare = path
            return
        }
        channel.invokeMethod("sharedImage", path)
    }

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
        shareChannelRef =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannel)
        shareChannelRef?.setMethodCallHandler { call, result ->
            when (call.method) {
                "take" -> {
                    val path = pendingShare
                    pendingShare = null
                    result.success(path)
                }
                else -> result.notImplemented()
            }
        }
        pendingShare?.let { deliver(it) }
        // The notification's stop action asks the running app to close the
        // socket itself, so the link dies immediately rather than lingering.
        TerminalService.onStopRequested = {
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
                .invokeMethod("stopFromNotification", null)
        }
    }

    override fun onDestroy() {
        TerminalService.onStopRequested = null
        shareChannelRef = null
        super.onDestroy()
    }
}

package com.yousefsayed.noteit

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        const val ACTION_CAPTURE = "com.yousefsayed.noteit.CAPTURE"
    }

    private var launchChannel: MethodChannel? = null
    private var pendingAction: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "noteit/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "memoryInfo" -> result.success(memoryInfo())
                    else -> result.notImplemented()
                }
            }
        launchChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "noteit/launch").also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    // Cold start: Dart asks once the UI is ready.
                    "consumeLaunchAction" -> {
                        result.success(pendingAction)
                        pendingAction = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        pendingAction = actionOf(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val action = actionOf(intent) ?: return
        // Warm start: push the action to Dart.
        launchChannel?.invokeMethod("launchAction", action)
    }

    private fun actionOf(intent: Intent?): String? =
        if (intent?.action == ACTION_CAPTURE) "capture" else null

    /** Physical and currently available memory, used to gate AI model loads. */
    private fun memoryInfo(): Map<String, Any> {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val mi = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mi)
        return mapOf(
            "platform" to "android",
            "totalBytes" to mi.totalMem,
            "availableBytes" to mi.availMem,
            "thresholdBytes" to mi.threshold,
            "lowMemory" to mi.lowMemory,
            "isLowRamDevice" to am.isLowRamDevice,
            "memoryClassMb" to am.memoryClass,
            "largeMemoryClassMb" to am.largeMemoryClass,
            "abis" to Build.SUPPORTED_ABIS.toList(),
            "is64Bit" to Build.SUPPORTED_64_BIT_ABIS.isNotEmpty(),
            "sdkInt" to Build.VERSION.SDK_INT,
            "cores" to Runtime.getRuntime().availableProcessors(),
            "model" to "${Build.MANUFACTURER} ${Build.MODEL}",
        )
    }
}

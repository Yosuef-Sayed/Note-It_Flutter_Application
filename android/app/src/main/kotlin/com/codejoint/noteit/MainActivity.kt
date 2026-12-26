package com.codejoint.noteit

import android.app.ActivityManager
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.lifecycle.Observer
import com.gdelataillade.alarm.services.AlarmRingingLiveData
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        const val ACTION_CAPTURE = "com.codejoint.noteit.CAPTURE"
    }

    private var launchChannel: MethodChannel? = null
    private var pendingAction: String? = null

    // The alarm screen may cover the lock screen, but only while an alarm is
    // ringing: at any other time notes must stay behind the lock.
    private val ringing = Observer<Boolean> { showOverLockScreen(it == true) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AlarmRingingLiveData.instance.observeForever(ringing)
    }

    override fun onDestroy() {
        AlarmRingingLiveData.instance.removeObserver(ringing)
        super.onDestroy()
    }

    private fun showOverLockScreen(show: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(show)
            setTurnScreenOn(show)
        } else {
            @Suppress("DEPRECATION")
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (show) window.addFlags(flags) else window.clearFlags(flags)
        }
    }

    /** Special access for alarms: what is granted, and where to change it. */
    private fun system(method: String): Boolean? = when (method) {
        "canShowFullScreen" ->
            Build.VERSION.SDK_INT < 34 ||
                getSystemService(NotificationManager::class.java).canUseFullScreenIntent()
        "isBatteryUnrestricted" ->
            getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName)
        "hasDeviceLock" ->
            getSystemService(KeyguardManager::class.java).isDeviceSecure
        "openFullScreenSettings" ->
            if (Build.VERSION.SDK_INT >= 34) {
                open(Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:$packageName")))
            } else {
                true
            }
        "openBatterySettings" ->
            open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
        else -> null
    }

    /** While private notes are open: no screenshots, no app switcher preview. */
    private fun shieldScreen(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_SECURE
        if (on) window.addFlags(flag) else window.clearFlags(flag)
    }

    private fun open(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "noteit/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "memoryInfo" -> result.success(memoryInfo())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "noteit/system")
            .setMethodCallHandler { call, result ->
                if (call.method == "shieldScreen") {
                    shieldScreen(call.arguments == true)
                    result.success(null)
                } else {
                    system(call.method)?.let(result::success) ?: result.notImplemented()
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
            "fastCores" to fastCores(),
            "cpuClass" to cpuClass(),
            "freeStorageBytes" to filesDir.usableSpace,
            "model" to "${Build.MANUFACTURER} ${Build.MODEL}",
        )
    }

    /** Cores that reach at least 80 % of the fastest one's clock; 0 if unknown. */
    private fun fastCores(): Int {
        val clocks = (0 until Runtime.getRuntime().availableProcessors()).mapNotNull { cpu ->
            runCatching {
                File("/sys/devices/system/cpu/cpu$cpu/cpufreq/cpuinfo_max_freq").readText().trim().toLong()
            }.getOrNull()
        }
        val top = clocks.maxOrNull() ?: return 0
        return clocks.count { it >= top * 0.8 }
    }

    /**
     * What the processor can do for neural networks: "asimddp" (dot product)
     * and "i8mm" (matrix multiply) each make them several times faster.
     */
    private fun cpuClass(): String {
        val features = runCatching {
            File("/proc/cpuinfo").useLines { lines ->
                lines.firstOrNull { it.startsWith("Features") }?.split(' ', '\t')?.toSet()
            }
        }.getOrNull() ?: return "modern"
        return when {
            "i8mm" in features -> "fast"
            "asimddp" in features -> "modern"
            else -> "basic"
        }
    }
}

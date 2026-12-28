package com.codejoint.noteit

import android.app.ActivityManager
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.lifecycle.Observer
import com.codejoint.noteit.widgets.NautaWidget
import com.codejoint.noteit.widgets.WidgetData
import com.gdelataillade.alarm.services.AlarmRingingLiveData
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        const val ACTION_CAPTURE = "com.codejoint.noteit.CAPTURE"

        /** A tap on a widget; the data says where to: nauta://open/task/ID */
        const val ACTION_OPEN = "com.codejoint.noteit.OPEN"
    }

    private var launchChannel: MethodChannel? = null
    private var pendingAction: String? = null
    private lateinit var lock: DeviceLock
    private val widgetWork = Executors.newSingleThreadExecutor()

    // The alarm screen may cover the lock screen, but only while an alarm is
    // ringing: at any other time notes must stay behind the lock.
    private val ringing = Observer<Boolean> { showOverLockScreen(it == true) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AlarmRingingLiveData.instance.observeForever(ringing)
    }

    override fun onDestroy() {
        AlarmRingingLiveData.instance.removeObserver(ringing)
        lock.dispose()
        widgetWork.shutdown()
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
    private fun system(method: String, argument: Any?): Boolean? = when (method) {
        "canShowFullScreen" ->
            Build.VERSION.SDK_INT < 34 ||
                getSystemService(NotificationManager::class.java).canUseFullScreenIntent()
        "isBatteryUnrestricted" ->
            getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName)
        "openFullScreenSettings" ->
            if (Build.VERSION.SDK_INT >= 34) {
                open(Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:$packageName")))
            } else {
                true
            }
        "openNotificationSettings" -> open(
            Intent(
                if (argument is String) Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS else Settings.ACTION_APP_NOTIFICATION_SETTINGS,
            )
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                .putExtra(Settings.EXTRA_CHANNEL_ID, argument as? String),
        )
        // Where a fingerprint, face or screen lock is set up.
        "openLockSettings" ->
            (Build.VERSION.SDK_INT >= 30 && argument == true && open(Intent(Settings.ACTION_BIOMETRIC_ENROLL))) ||
                open(Intent(Settings.ACTION_SECURITY_SETTINGS))
        "openBatterySettings" ->
            open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
        else -> null
    }

    private var privateOpen = false
    private var appLocks = false

    /**
     * While private notes are open: no screenshots, no app switcher preview.
     * With the app lock on: no preview, but screenshots still work where
     * Android can tell the two apart.
     */
    private fun shield() {
        if (Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(!appLocks)
        val flag = WindowManager.LayoutParams.FLAG_SECURE
        val on = privateOpen || (appLocks && Build.VERSION.SDK_INT < 33)
        if (on) window.addFlags(flag) else window.clearFlags(flag)
    }

    @Deprecated("The system page for the phone's lock on Android 9 and earlier answers here")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!lock.onActivityResult(requestCode, resultCode)) super.onActivityResult(requestCode, resultCode, data)
    }

    private fun open(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        lock = DeviceLock(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nauta/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "memoryInfo" -> result.success(memoryInfo())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nauta/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shieldScreen" -> {
                        privateOpen = call.arguments == true
                        shield()
                        result.success(null)
                    }
                    "shieldPreview" -> {
                        appLocks = call.arguments == true
                        shield()
                        result.success(null)
                    }
                    "deviceLock" -> result.success(lock.info())
                    "askDeviceLock" -> lock.ask(
                        title = call.argument<String>("title").orEmpty(),
                        reason = call.argument<String>("reason"),
                        biometrics = call.argument<Boolean>("biometrics") != false,
                        result = result,
                    )
                    else -> system(call.method, call.arguments)?.let(result::success) ?: result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nauta/widgets").setMethodCallHandler(::widgets)
        launchChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nauta/launch").also {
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

    private fun actionOf(intent: Intent?): String? = when {
        intent == null -> null
        // Opened again from the recent apps: the tap was long ago.
        intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0 -> null
        intent.action == ACTION_CAPTURE -> "capture"
        intent.action == ACTION_OPEN -> intent.data?.path?.trim('/')
        else -> null
    }

    private fun widgets(call: MethodCall, result: MethodChannel.Result) {
        val manager = AppWidgetManager.getInstance(this)
        when (call.method) {
            "publish" -> {
                val json = call.arguments as String
                widgetWork.execute {
                    WidgetData.save(applicationContext, json)
                    NautaWidget.updateAll(applicationContext)
                    runOnUiThread { result.success(null) }
                }
            }
            "canPin" -> result.success(manager?.isRequestPinAppWidgetSupported == true)
            "pin" -> {
                val type = NautaWidget.all[call.arguments]
                result.success(type != null && manager.requestPinAppWidget(ComponentName(this, type), null, null))
            }
            else -> result.notImplemented()
        }
    }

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

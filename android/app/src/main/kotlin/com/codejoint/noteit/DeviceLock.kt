package com.codejoint.noteit

import android.app.Activity
import android.app.KeyguardManager
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_STRONG
import android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_WEAK
import android.hardware.biometrics.BiometricManager.Authenticators.DEVICE_CREDENTIAL
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import io.flutter.plugin.common.MethodChannel

/**
 * The phone's own lock: what it offers, and asking for it. The system shows
 * the prompt and checks the person; the app only hears whether it was them.
 */
class DeviceLock(private val activity: Activity) {
    companion object {
        private const val REQUEST = 4207
    }

    private val keyguard = activity.getSystemService(KeyguardManager::class.java)
    private var waiting: MethodChannel.Result? = null
    private var prompt: CancellationSignal? = null

    fun info(): Map<String, Any> {
        val secure = keyguard.isDeviceSecure
        val biometric = biometric(BIOMETRIC_WEAK)
        val features = activity.packageManager
        return mapOf(
            "secure" to secure,
            "biometric" to biometric,
            "fingerprint" to features.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT),
            "face" to (Build.VERSION.SDK_INT >= 29 && features.hasSystemFeature(PackageManager.FEATURE_FACE)),
            // Whether a key can be kept behind this lock. Before Android 11 only
            // a fingerprint or face can open one, and before 9 nothing can.
            "keys" to when {
                Build.VERSION.SDK_INT >= 30 -> secure
                Build.VERSION.SDK_INT >= 28 -> secure && biometric(BIOMETRIC_STRONG) == "ready"
                else -> false
            },
        )
    }

    /** ready, notSetUp, busy (at the moment) or missing. */
    private fun biometric(strength: Int): String {
        if (Build.VERSION.SDK_INT >= 29) {
            val manager = activity.getSystemService(BiometricManager::class.java) ?: return "missing"
            @Suppress("DEPRECATION")
            val state = if (Build.VERSION.SDK_INT >= 30) manager.canAuthenticate(strength) else manager.canAuthenticate()
            return when (state) {
                BiometricManager.BIOMETRIC_SUCCESS -> "ready"
                BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED -> "notSetUp"
                BiometricManager.BIOMETRIC_ERROR_HW_UNAVAILABLE -> "busy"
                else -> "missing"
            }
        }
        // Android 8 and 9 have an older check, which today's SDK no longer names.
        fun ask(manager: Any, question: String) =
            runCatching { manager.javaClass.getMethod(question).invoke(manager) == true }.getOrDefault(false)
        val finger = activity.getSystemService("fingerprint")
        return when {
            finger == null || !ask(finger, "isHardwareDetected") -> "missing"
            ask(finger, "hasEnrolledFingerprints") -> "ready"
            else -> "notSetUp"
        }
    }

    /**
     * Answers ok, cancelled, lockedOut (too many wrong tries), none (the phone
     * has no lock) or failed. The phone's PIN, pattern or password always works
     * too, so a finger that isn't recognised never locks anybody out.
     */
    fun ask(title: String, reason: String?, biometrics: Boolean, result: MethodChannel.Result) {
        if (waiting != null) return result.success("cancelled")
        if (!keyguard.isDeviceSecure) return result.success("none")
        waiting = result
        try {
            // Android 9 and earlier: the system's own page, which takes a
            // fingerprint as well as the PIN.
            if (Build.VERSION.SDK_INT < 29 || (Build.VERSION.SDK_INT == 29 && !biometrics)) askOnPage(title, reason)
            else askInPrompt(title, reason, biometrics)
        } catch (e: Exception) {
            answer("failed")
        }
    }

    private fun askInPrompt(title: String, reason: String?, biometrics: Boolean) {
        val builder = BiometricPrompt.Builder(activity).setTitle(title).setConfirmationRequired(false)
        if (reason != null) builder.setSubtitle(reason)
        if (Build.VERSION.SDK_INT >= 30) {
            builder.setAllowedAuthenticators(
                if (biometrics) BIOMETRIC_WEAK or DEVICE_CREDENTIAL else DEVICE_CREDENTIAL,
            )
        } else {
            @Suppress("DEPRECATION")
            builder.setDeviceCredentialAllowed(true)
        }
        val signal = CancellationSignal().also { prompt = it }
        builder.build().authenticate(
            signal,
            activity.mainExecutor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) = answer("ok")

                override fun onAuthenticationError(code: Int, message: CharSequence) = answer(
                    when (code) {
                        BiometricPrompt.BIOMETRIC_ERROR_CANCELED,
                        BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED,
                        BiometricPrompt.BIOMETRIC_ERROR_TIMEOUT,
                        -> "cancelled"
                        BiometricPrompt.BIOMETRIC_ERROR_LOCKOUT,
                        BiometricPrompt.BIOMETRIC_ERROR_LOCKOUT_PERMANENT,
                        -> "lockedOut"
                        BiometricPrompt.BIOMETRIC_ERROR_NO_DEVICE_CREDENTIAL -> "none"
                        else -> "failed"
                    },
                )
            },
        )
    }

    private fun askOnPage(title: String, reason: String?) {
        @Suppress("DEPRECATION")
        val intent = keyguard.createConfirmDeviceCredentialIntent(title, reason) ?: return answer("none")
        @Suppress("DEPRECATION")
        activity.startActivityForResult(intent, REQUEST)
    }

    fun onActivityResult(request: Int, code: Int): Boolean {
        if (request != REQUEST) return false
        answer(if (code == Activity.RESULT_OK) "ok" else "cancelled")
        return true
    }

    private fun answer(text: String) {
        prompt = null
        waiting?.success(text)
        waiting = null
    }

    /** The app's window is going away: nobody is there to hear the answer. */
    fun dispose() {
        prompt?.cancel()
        prompt = null
        waiting = null
    }
}

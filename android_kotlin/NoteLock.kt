package io.github.ghostkrampus.gecko_bible

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import io.flutter.plugin.common.MethodChannel

/**
 * Lock my notes: asks for the phone's own fingerprint, face, PIN, pattern or
 * password before notes and prayers are shown (lib/device/note_lock.dart).
 * The app keeps no PIN of its own, so nothing here can be forgotten or leaked.
 */
class NoteLock(private val activity: Activity) {
    private var waiting: MethodChannel.Result? = null

    private val keyguard get() = activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager

    /** Whether the phone has a screen lock to ask for. */
    fun possible(): Boolean = keyguard.isDeviceSecure

    /** Answers true once the reader has proved it is them, false otherwise. */
    fun ask(title: String, subtitle: String, result: MethodChannel.Result) {
        if (!possible()) {
            result.success(false)
            return
        }
        if (waiting != null) {
            result.error("busy", "Another request is open", null)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            askByPrompt(title, subtitle, result)
        } else {
            @Suppress("DEPRECATION")
            val intent = keyguard.createConfirmDeviceCredentialIntent(title, subtitle)
            if (intent == null) {
                result.success(true)
                return
            }
            waiting = result
            activity.startActivityForResult(intent, CONFIRM)
        }
    }

    private fun askByPrompt(title: String, subtitle: String, result: MethodChannel.Result) {
        val builder = BiometricPrompt.Builder(activity)
            .setTitle(title)
            .setSubtitle(subtitle)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.setAllowedAuthenticators(
                BiometricManager.Authenticators.BIOMETRIC_WEAK or
                    BiometricManager.Authenticators.DEVICE_CREDENTIAL,
            )
        } else {
            @Suppress("DEPRECATION")
            builder.setDeviceCredentialAllowed(true)
        }
        var answered = false
        fun answer(ok: Boolean) {
            if (answered) return
            answered = true
            activity.runOnUiThread { result.success(ok) }
        }
        builder.build().authenticate(
            CancellationSignal(),
            activity.mainExecutor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(found: BiometricPrompt.AuthenticationResult?) =
                    answer(true)

                override fun onAuthenticationError(code: Int, message: CharSequence?) = answer(false)
                // A finger not recognised can try again, so that is not an answer.
            },
        )
    }

    fun onActivityResult(code: Int, resultCode: Int): Boolean {
        if (code != CONFIRM) return false
        val result = waiting ?: return true
        waiting = null
        result.success(resultCode == Activity.RESULT_OK)
        return true
    }

    private companion object {
        const val CONFIRM = 4111
    }
}

package io.github.ghostkrampus.gecko_bible

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller

/** Hears from Android's installer. Not exported: no other app can call it. */
class InstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
                context.startActivity(confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
            // The app is replaced, so there is nothing left to tell.
            PackageInstaller.STATUS_SUCCESS -> {}
            else -> onFailure?.invoke(status)
        }
    }

    companion object {
        var onFailure: ((Int) -> Unit)? = null
    }
}

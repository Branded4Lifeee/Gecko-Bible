package io.github.ghostkrampus.gecko_bible

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.telephony.TelephonyManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.util.Locale
import java.util.TimeZone
import kotlin.concurrent.thread

/** Sharing, files, the daily reminder and the note lock, for lib/device/device.dart. */
class DeviceChannel(private val activity: Activity) : MethodChannel.MethodCallHandler {
    // The one request waiting on another screen, and the text it is to save.
    private var waiting: MethodChannel.Result? = null
    private var toWrite: String? = null
    private val lock = NoteLock(activity)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "share" -> {
                val send = Intent(Intent.ACTION_SEND)
                    .setType("text/plain")
                    .putExtra(Intent.EXTRA_TEXT, call.argument<String>("text"))
                activity.startActivity(Intent.createChooser(send, null))
                result.success(null)
            }
            "region" -> result.success(region())
            "sharePicture" -> sharePicture(call.argument<String>("name"), result)
            "shareFile" -> shareFile(
                call.argument<String>("name"),
                call.argument<String>("type"),
                result,
            )
            "save" -> {
                val create = Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("application/json")
                    .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                if (ask(create, SAVE, result)) toWrite = call.argument<String>("text")
            }
            "open" -> {
                // Apps disagree about what kind of file a backup is, so offer all.
                val pick = Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("*/*")
                ask(pick, OPEN, result)
            }
            "canLock" -> result.success(lock.possible())
            "unlock" -> lock.ask(
                call.argument<String>("title") ?: "",
                call.argument<String>("subtitle") ?: "",
                result,
            )
            "allowNotifications" -> allowNotifications(result)
            "notificationSettings" -> {
                openNotificationSettings()
                result.success(null)
            }
            "reminder" -> {
                val minutes: Int? = call.argument<Int>("minutes")
                Reminder.set(activity.applicationContext, minutes)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // Where the phone seems to be, for lib/data/region.dart. None of these
    // needs a permission, and nothing leaves the phone.
    private fun region(): Map<String, String> {
        val phone = activity.getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
        // Some tablets without a mobile radio refuse these.
        val network = runCatching { phone?.networkCountryIso }.getOrNull()
        val sim = runCatching { phone?.simCountryIso }.getOrNull()
        return mapOf(
            "network" to network.orEmpty(),
            "sim" to sim.orEmpty(),
            "zone" to TimeZone.getDefault().id,
            "locale" to Locale.getDefault().country,
        )
    }

    private fun sharePicture(name: String?, result: MethodChannel.Result) {
        if (name == null || !java.io.File(ShareProvider.folder(activity), name).isFile) {
            result.error("file", "No picture to send", null)
            return
        }
        val uri = ShareProvider.address(activity, name)
        val send = Intent(Intent.ACTION_SEND)
            .setType("image/png")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        // Carries the permission through the list of apps.
        send.clipData = ClipData.newUri(activity.contentResolver, "Verse", uri)
        val chooser = Intent.createChooser(send, null)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        activity.startActivity(chooser)
        result.success(null)
    }

    // A study file or a PDF left in the same folder as the verse pictures.
    private fun shareFile(name: String?, type: String?, result: MethodChannel.Result) {
        if (name == null || type == null ||
            !java.io.File(ShareProvider.folder(activity), name).isFile
        ) {
            result.error("file", "No file to send", null)
            return
        }
        val uri = ShareProvider.address(activity, name)
        val send = Intent(Intent.ACTION_SEND)
            .setType(type)
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        send.clipData = ClipData.newUri(activity.contentResolver, name, uri)
        val chooser = Intent.createChooser(send, null)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        activity.startActivity(chooser)
        result.success(null)
    }

    private fun ask(intent: Intent, code: Int, result: MethodChannel.Result): Boolean {
        if (waiting != null) {
            result.error("busy", "Another request is open", null)
            return false
        }
        waiting = result
        return try {
            activity.startActivityForResult(intent, code)
            true
        } catch (error: ActivityNotFoundException) {
            waiting = null
            result.error("none", "No app on this phone can do that", null)
            false
        }
    }

    /** Returns false if the result is someone else's. */
    fun onActivityResult(code: Int, resultCode: Int, data: Intent?): Boolean {
        if (lock.onActivityResult(code, resultCode)) return true
        if (code != SAVE && code != OPEN) return false
        val result = waiting ?: return true
        val text = toWrite
        waiting = null
        toWrite = null
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            result.success(if (code == SAVE) false else null)
            return true
        }
        // A file kept online can be slow; stay off the main thread.
        thread {
            try {
                val answer: Any = if (code == SAVE) write(uri, text ?: "") else read(uri)
                activity.runOnUiThread { result.success(answer) }
            } catch (error: Exception) {
                activity.runOnUiThread { result.error("file", error.message, null) }
            }
        }
        return true
    }

    private fun write(uri: Uri, text: String): Boolean {
        val stream = activity.contentResolver.openOutputStream(uri, "wt")
            ?: throw IOException("Could not open the file")
        stream.use { it.write(text.toByteArray(Charsets.UTF_8)) }
        return true
    }

    private fun read(uri: Uri): String {
        val stream = activity.contentResolver.openInputStream(uri)
            ?: throw IOException("Could not open the file")
        val bytes = ByteArrayOutputStream()
        stream.use {
            val chunk = ByteArray(64 * 1024)
            while (true) {
                val count = it.read(chunk)
                if (count < 0) break
                bytes.write(chunk, 0, count)
                if (bytes.size() > LARGEST) throw IOException("Too large to be a backup")
            }
        }
        return bytes.toString("UTF-8")
    }

    private fun allowNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            if (waiting != null) {
                result.error("busy", "Another request is open", null)
                return
            }
            waiting = result
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFY)
        } else {
            val manager = activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            result.success(manager.areNotificationsEnabled())
        }
    }

    /** Returns false if the answer is someone else's. */
    fun onPermission(code: Int, grants: IntArray): Boolean {
        if (code != NOTIFY) return false
        val result = waiting ?: return true
        waiting = null
        result.success(grants.isNotEmpty() && grants[0] == PackageManager.PERMISSION_GRANTED)
        return true
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:${activity.packageName}"),
            )
        }
        activity.startActivity(intent)
    }

    private companion object {
        const val SAVE = 4101
        const val OPEN = 4102
        const val NOTIFY = 4103
        const val LARGEST = 5 * 1024 * 1024
    }
}

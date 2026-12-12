package io.github.ghostkrampus.gecko_bible

import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/**
 * Replaces the generated activity in builds (see .github/workflows/build.yml).
 * Adds four things: handing a downloaded update to Android's installer, which
 * asks the reader to confirm (Android refuses it unless it is signed with the
 * same key as this app); passing words and taps between the app and its home
 * screen widgets (Widgets.kt), its long-press shortcuts, the quick settings
 * tile (VerseTile.kt) and words shared from other apps; sharing, files and the daily reminder
 * (DeviceChannel.kt); and playing recordings and radio
 * (Playback.kt).
 */
class MainActivity : FlutterActivity() {
    private var widgets: MethodChannel? = null
    private val device = DeviceChannel(this)

    /** Whether the Dart side is up and has asked how it was started. */
    private var listening = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // A tap on a widget counts once, not again when Android rebuilds the app.
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY
        if (savedInstanceState != null || fromHistory != 0) {
            intent.removeExtra(Widgets.EXTRA_OPEN)
            if (intent.action == Intent.ACTION_SEND) intent.action = null
        }
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (listening) {
            takeTarget(intent)?.let { widgets?.invokeMethod("open", it) }
        } else {
            // Still starting: keep it until the app asks.
            setIntent(intent)
        }
    }

    /**
     * Where a widget, a shortcut or the quick tile asked to go, or the words
     * another app shared, read only once.
     */
    private fun takeTarget(intent: Intent): Map<String, Any>? {
        if (intent.action == Intent.ACTION_SEND) {
            val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            intent.action = null
            intent.removeExtra(Intent.EXTRA_TEXT)
            if (text.isNullOrBlank()) return null
            // Long pastes are cut: a reference is near the start.
            return mapOf("open" to "shared", "text" to text.take(4000))
        }
        val open = intent.getStringExtra(Widgets.EXTRA_OPEN) ?: return null
        intent.removeExtra(Widgets.EXTRA_OPEN)
        return mapOf(
            "open" to open,
            "book" to intent.getIntExtra(Widgets.EXTRA_BOOK, 0),
            "chapter" to intent.getIntExtra(Widgets.EXTRA_CHAPTER, 0),
            "verse" to intent.getIntExtra(Widgets.EXTRA_VERSE, 0),
        )
    }

    private fun connectWidgets(flutterEngine: FlutterEngine) {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gecko/widgets")
        widgets = channel
        channel.setMethodCallHandler { call, result ->
            // The words for the widgets, or which widget to add.
            val content = call.arguments as? String
            when {
                call.method == "update" && content != null -> {
                    Widgets.save(applicationContext, content)
                    result.success(null)
                }
                call.method == "ticks" -> result.success(Widgets.takeTicks(applicationContext))
                call.method == "pin" && content != null ->
                    result.success(Widgets.pin(applicationContext, content))
                call.method == "launch" -> {
                    listening = true
                    result.success(takeTarget(intent))
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun connectAudio(flutterEngine: FlutterEngine) {
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gecko/audio")
        channel.setMethodCallHandler(AudioChannel(applicationContext))
        Playback.onCommand = { command ->
            // A station's controls and the reading's are heard separately.
            // What is chosen in the car goes to its own listener.
            val (to, what) = when {
                command.startsWith("car:") -> "car" to command.removePrefix("car:")
                Playback.live -> "radio" to command
                else -> "command" to command
            }
            runOnUiThread { channel.invokeMethod(to, what) }
        }
    }

    override fun onDestroy() {
        // The app is closing for good, and its reading with it.
        if (isFinishing) {
            Playback.stop(applicationContext)
            Playback.onCommand = null
        }
        super.onDestroy()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!device.onActivityResult(requestCode, resultCode, data)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (!device.onPermission(requestCode, grantResults)) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        connectWidgets(flutterEngine)
        connectAudio(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gecko/device")
            .setMethodCallHandler(device)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gecko/update")
        InstallReceiver.onFailure = { status -> channel.invokeMethod("failed", status) }
        channel.setMethodCallHandler { call, result ->
            val path = call.argument<String>("path")
            if (call.method != "install" || path == null) {
                result.notImplemented()
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName"),
                    ),
                )
                result.success("permission")
            } else {
                // Copying the file takes a moment; keep it off the main thread.
                thread {
                    try {
                        install(File(path))
                        runOnUiThread { result.success("started") }
                    } catch (error: Exception) {
                        runOnUiThread { result.error("install", error.message, null) }
                    }
                }
            }
        }
    }

    private fun install(apk: File) {
        val installer = packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(packageName)
        val id = installer.createSession(params)
        try {
            installer.openSession(id).use { session ->
                session.openWrite("gecko-bible.apk", 0, apk.length()).use { out ->
                    apk.inputStream().use { it.copyTo(out) }
                    session.fsync(out)
                }
                // The installer adds its answer to the intent, so it must be mutable.
                var flags = PendingIntent.FLAG_UPDATE_CURRENT
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    flags = flags or PendingIntent.FLAG_MUTABLE
                }
                val answer = Intent(this, InstallReceiver::class.java)
                session.commit(PendingIntent.getBroadcast(this, id, answer, flags).intentSender)
            }
        } catch (error: Exception) {
            runCatching { installer.abandonSession(id) }
            throw error
        }
    }
}

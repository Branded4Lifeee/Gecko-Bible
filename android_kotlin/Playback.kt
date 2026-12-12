package io.github.ghostkrampus.gecko_bible

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import android.os.PowerManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** What lib/voice/audio.dart asks for. */
class AudioChannel(private val context: Context) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "load" -> Playback.load(
                    context,
                    call.argument<String>("path")!!,
                    call.argument<Int>("start")!!,
                    call.argument<Double>("speed")!!.toFloat(),
                    call.argument<String>("title")!!,
                    call.argument<String>("subtitle")!!,
                    call.argument<Boolean>("play")!!,
                )
                "play" -> Playback.play(context)
                "pause" -> Playback.pause(context)
                "seek" -> Playback.seek(context, call.argument<Int>("ms")!!)
                "speed" -> Playback.setSpeed(context, call.argument<Double>("speed")!!.toFloat())
                "stop" -> Playback.stop(context)
                "hold" -> Playback.hold(
                    context,
                    call.argument<String>("title")!!,
                    call.argument<String>("subtitle")!!,
                    call.argument<Boolean>("playing")!!,
                )
                "stream" -> Playback.stream(
                    context,
                    call.argument<String>("url")!!,
                    call.argument<String>("title")!!,
                    call.argument<String>("subtitle")!!,
                )
                "car" -> Car.save(
                    context,
                    call.argument<String>("items")!!,
                    call.argument<String>("closed")!!,
                )
                "state" -> {
                    result.success(Playback.state())
                    return
                }
                else -> {
                    result.notImplemented()
                    return
                }
            }
            result.success(null)
        } catch (error: Exception) {
            result.error("audio", error.message, null)
        }
    }
}

/**
 * The one sound being played. A recording or a radio station plays here; while
 * the phone's own voice reads, this only keeps the app awake and shows the
 * controls. Either way PlaybackService keeps Android from putting the app to
 * sleep.
 */
object Playback {
    /** Where button presses and the end of a chapter are reported. */
    var onCommand: ((String) -> Unit)? = null

    private var player: MediaPlayer? = null
    private var session: MediaSession? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focus: AudioFocusRequest? = null
    private var focused = false
    private var pausedForCall = false

    /** Set while the app is pausing because something else interrupted. */
    private var interrupting = false
    private var noisy: BroadcastReceiver? = null
    private var wifiLock: WifiManager.WifiLock? = null

    /** Whether what is, or was last, playing is a radio station. */
    var live = false
        private set

    /** Whether the service should be up, and the one that is. */
    var wanted = false
        private set
    var service: PlaybackService? = null

    private var title = ""
    private var subtitle = ""
    private var speed = 1f

    /** Whether sound should be coming out, by player or by the phone's voice. */
    private var playing = false

    private val speech = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private val music = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()

    fun load(
        context: Context,
        path: String,
        startMs: Int,
        newSpeed: Float,
        newTitle: String,
        newSubtitle: String,
        play: Boolean,
    ) {
        leaveRadio(context)
        release()
        title = newTitle
        subtitle = newSubtitle
        speed = newSpeed
        val next = MediaPlayer()
        try {
            next.setAudioAttributes(speech)
            next.setWakeMode(context.applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            next.setDataSource(path)
            // A file on the phone, so this takes only a moment.
            next.prepare()
        } catch (error: Exception) {
            next.release()
            throw error
        }
        next.setOnCompletionListener {
            playing = false
            onCommand?.invoke("ended")
        }
        player = next
        if (startMs > 0) seekTo(next, startMs)
        if (play) {
            play(context)
        } else {
            playing = false
            show(context)
        }
    }

    /**
     * Joins a station. It connects in the background and reports "playing",
     * "buffering", "error" or "ended" as it goes.
     */
    fun stream(context: Context, url: String, newTitle: String, newSubtitle: String) {
        release()
        // Focus asked for reading aloud is not the kind music wants.
        if (!live) giveBackFocus(context)
        live = true
        title = newTitle
        subtitle = newSubtitle
        speed = 1f
        val next = MediaPlayer()
        try {
            next.setAudioAttributes(music)
            next.setWakeMode(context.applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            next.setDataSource(url)
        } catch (error: Exception) {
            next.release()
            throw error
        }
        next.setOnPreparedListener {
            if (player === it && playing) {
                it.start()
                onCommand?.invoke("playing")
            }
        }
        next.setOnInfoListener { it, what, _ ->
            if (player === it) {
                when (what) {
                    MediaPlayer.MEDIA_INFO_BUFFERING_START -> onCommand?.invoke("buffering")
                    MediaPlayer.MEDIA_INFO_BUFFERING_END -> onCommand?.invoke("playing")
                }
            }
            false
        }
        next.setOnErrorListener { it, _, _ ->
            if (player === it) onCommand?.invoke("error")
            true
        }
        next.setOnCompletionListener {
            if (player === it) onCommand?.invoke("ended")
        }
        player = next
        playing = true
        takeFocus(context)
        holdWifi(context)
        next.prepareAsync()
        show(context)
    }

    /** Keeps Wi-Fi from dozing while a station plays with the screen off. */
    @Suppress("DEPRECATION")
    private fun holdWifi(context: Context) {
        runCatching {
            val manager = context.applicationContext
                .getSystemService(Context.WIFI_SERVICE) as WifiManager
            val lock = wifiLock
                ?: manager.createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "gecko:radio")
                    .also {
                        it.setReferenceCounted(false)
                        wifiLock = it
                    }
            lock.acquire()
        }
    }

    private fun releaseWifi() {
        wifiLock?.let { if (it.isHeld) it.release() }
    }

    private fun leaveRadio(context: Context) {
        if (!live) return
        live = false
        releaseWifi()
        giveBackFocus(context)
    }

    private fun seekTo(player: MediaPlayer, ms: Int) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            player.seekTo(ms.toLong(), MediaPlayer.SEEK_CLOSEST)
        } else {
            player.seekTo(ms)
        }
    }

    private fun applySpeed(player: MediaPlayer) {
        // Setting this also starts a paused player, so only while playing.
        runCatching { player.playbackParams = player.playbackParams.setSpeed(speed) }
    }

    fun play(context: Context) {
        // A station is joined afresh with stream().
        if (live) return
        val current = player ?: return
        takeFocus(context)
        current.start()
        applySpeed(current)
        playing = true
        show(context)
    }

    fun pause(context: Context) {
        if (live) {
            // A broadcast can't be held; hang up and save the data.
            release()
            releaseWifi()
        } else {
            player?.let { if (it.isPlaying) it.pause() }
        }
        playing = false
        // An interruption is still waited out; the listener's own pause is not.
        if (!interrupting) pausedForCall = false
        interrupting = false
        wakeLock?.let { if (it.isHeld) it.release() }
        if (wanted) show(context)
    }

    fun seek(context: Context, ms: Int) {
        if (live) return
        val current = player ?: return
        seekTo(current, ms)
        show(context, ms)
    }

    fun setSpeed(context: Context, value: Float) {
        speed = value
        if (live) return
        val current = player ?: return
        if (current.isPlaying) applySpeed(current)
        show(context)
    }

    fun hold(context: Context, newTitle: String, newSubtitle: String, nowPlaying: Boolean) {
        leaveRadio(context)
        release()
        interrupting = false
        title = newTitle
        subtitle = newSubtitle
        playing = nowPlaying
        if (nowPlaying) {
            takeFocus(context)
            val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            val lock = wakeLock
                ?: power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "gecko:reading")
                    .also { wakeLock = it }
            lock.setReferenceCounted(false)
            // Longer than any chapter; renewed as each one starts.
            lock.acquire(60 * 60 * 1000L)
        } else {
            wakeLock?.let { if (it.isHeld) it.release() }
        }
        show(context)
    }

    fun state(): Map<String, Any>? {
        if (live) return null
        val current = player ?: return null
        return mapOf(
            "position" to current.currentPosition,
            "duration" to current.duration,
            "playing" to current.isPlaying,
        )
    }

    private fun release() {
        player?.release()
        player = null
    }

    fun stop(context: Context) {
        release()
        releaseWifi()
        live = false
        playing = false
        wakeLock?.let { if (it.isHeld) it.release() }
        giveBackFocus(context)
        noisy?.let { context.applicationContext.unregisterReceiver(it) }
        noisy = null
        session?.release()
        session = null
        wanted = false
        // One still starting sees that it is no longer wanted, and goes.
        service?.quit()
    }

    /** A call or another app's sound pauses the reading; it resumes after. */
    private val focusChanged = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                focused = false
                onCommand?.invoke("pause")
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> if (playing) {
                pausedForCall = true
                interrupting = true
                onCommand?.invoke("pause")
            }
            AudioManager.AUDIOFOCUS_GAIN -> if (pausedForCall) {
                pausedForCall = false
                onCommand?.invoke("play")
            }
        }
    }

    private fun takeFocus(context: Context) {
        listenForUnplugging(context)
        if (focused) return
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        focused = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(if (live) music else speech)
                // Music can play on quietly under a notification; words can't.
                .setWillPauseWhenDucked(!live)
                .setOnAudioFocusChangeListener(focusChanged)
                .build()
            focus = request
            audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(
                focusChanged,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN,
            ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }
    }

    private fun giveBackFocus(context: Context) {
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let { audio.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            audio.abandonAudioFocus(focusChanged)
        }
        focus = null
        focused = false
        pausedForCall = false
        interrupting = false
    }

    /** Pulling out headphones should not start reading to the room. */
    private fun listenForUnplugging(context: Context) {
        if (noisy != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (playing) onCommand?.invoke("pause")
            }
        }
        context.applicationContext.registerReceiver(
            receiver,
            IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY),
        )
        noisy = receiver
    }

    /** The controls' session, for the car to show. */
    fun token(context: Context): MediaSession.Token = sessionFor(context).sessionToken

    private fun sessionFor(context: Context): MediaSession =
        session ?: MediaSession(context.applicationContext, "Branded 4 Life").also {
            it.setCallback(object : MediaSession.Callback() {
                override fun onPlay() {
                    onCommand?.invoke("play")
                }

                override fun onPause() {
                    onCommand?.invoke("pause")
                }

                override fun onSkipToNext() {
                    onCommand?.invoke("next")
                }

                override fun onSkipToPrevious() {
                    onCommand?.invoke("previous")
                }

                override fun onStop() {
                    onCommand?.invoke("stop")
                }

                override fun onPlayFromMediaId(mediaId: String?, extras: Bundle?) {
                    if (mediaId == null) return
                    val listener = onCommand
                    if (listener != null) {
                        listener("car:$mediaId")
                        return
                    }
                    // Nothing in the app is running to start it.
                    session?.setPlaybackState(
                        PlaybackState.Builder()
                            .setState(PlaybackState.STATE_ERROR, 0, 0f)
                            .setErrorMessage(Car.closed(context))
                            .build(),
                    )
                }

                override fun onSeekTo(pos: Long) {
                    if (live) return
                    player?.let { current -> seekTo(current, pos.toInt()) }
                }
            })
            it.isActive = true
            session = it
        }

    /** Brings the controls up to date, starting the service if need be. */
    private fun show(context: Context, at: Int? = null) {
        val current = sessionFor(context)
        // A station has no length, and asking one still connecting breaks it.
        val timed = if (live) null else player
        val position = (at ?: timed?.currentPosition)?.toLong()
            ?: PlaybackState.PLAYBACK_POSITION_UNKNOWN
        current.setPlaybackState(
            PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or
                        PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP or
                        PlaybackState.ACTION_SKIP_TO_NEXT or
                        PlaybackState.ACTION_SKIP_TO_PREVIOUS or
                        PlaybackState.ACTION_PLAY_FROM_MEDIA_ID or
                        (if (timed != null) PlaybackState.ACTION_SEEK_TO else 0L),
                )
                .setState(
                    if (playing) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                    position,
                    if (playing) speed else 0f,
                )
                .build(),
        )
        current.setMetadata(
            MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, title)
                .putString(MediaMetadata.METADATA_KEY_ARTIST, subtitle)
                .putLong(MediaMetadata.METADATA_KEY_DURATION, timed?.duration?.toLong() ?: -1L)
                .build(),
        )
        if (wanted && service != null) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(PlaybackService.ID, notification(context))
        } else {
            val start = Intent(context, PlaybackService::class.java)
            // Android refuses this from the background; the sound still plays.
            wanted = runCatching {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(start)
                } else {
                    context.startService(start)
                }
            }.isSuccess
        }
    }

    fun notification(context: Context): Notification {
        val channel = if (live) "radio" else "reading"
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(
                NotificationChannel(
                    channel,
                    if (live) "Christian radio" else "Reading aloud",
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
            Notification.Builder(context, channel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        fun button(icon: Int, label: String, command: String): Notification.Action {
            val press = Intent(context, PlaybackService::class.java).setAction(command)
            val pending = PendingIntent.getService(
                context,
                command.hashCode(),
                press,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            return Notification.Action.Builder(
                Icon.createWithResource(context, icon),
                label,
                pending,
            ).build()
        }

        val step = if (live) "station" else "chapter"
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
        builder
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(playing)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .addAction(button(android.R.drawable.ic_media_previous, "Previous $step", "previous"))
            .addAction(
                if (playing) {
                    button(android.R.drawable.ic_media_pause, "Pause", "pause")
                } else {
                    button(android.R.drawable.ic_media_play, "Play", "play")
                },
            )
            .addAction(button(android.R.drawable.ic_media_next, "Next $step", "next"))
            .addAction(button(android.R.drawable.ic_menu_close_clear_cancel, "Stop", "stop"))
            .setStyle(
                Notification.MediaStyle()
                    .setShowActionsInCompactView(0, 1, 2)
                    .also { style -> session?.let { style.setMediaSession(it.sessionToken) } },
            )
        if (open != null) {
            builder.setContentIntent(
                PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE),
            )
        }
        return builder.build()
    }
}

/** Only here so that Android lets the sound go on with the screen off. */
class PlaybackService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Android requires this promptly after every start.
        val notification = Playback.notification(this)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(ID, notification)
        }
        Playback.service = this
        if (!Playback.wanted) {
            quit()
            return START_NOT_STICKY
        }
        val command = intent?.action
        if (command != null) {
            val listener = Playback.onCommand
            // With the app gone there is nothing left to control.
            if (listener == null) stopSelf() else listener(command)
        }
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Swiping the app away ends the reading with it.
        Playback.stop(this)
        stopSelf()
    }

    fun quit() {
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        if (Playback.service === this) Playback.service = null
        super.onDestroy()
    }

    companion object {
        const val ID = 41
    }
}

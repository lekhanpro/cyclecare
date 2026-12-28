package com.lekhanpro.cyclecare.relax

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
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import com.lekhanpro.cyclecare.R
import com.lekhanpro.cyclecare.system.LauncherLooks

/**
 * Plays the Relax mix as a foreground service of type mediaPlayback, so it
 * goes on with the screen off and the app in the background.
 *
 * - A media notification and media session: pause, play and stop from the
 *   notification, the lock screen and headset buttons.
 * - Audio focus: a call or another app that plays sound pauses it. After a
 *   short interruption, such as a call, it plays on; when another app takes
 *   the sound for good, it stays paused. Headphones coming out pause it.
 * - The sleep timer fades it out in the engine, then the service stops.
 *
 * No permission is asked for. The notification of a media session needs no
 * notification permission (Android 13 and later exempt it), and the
 * foreground service permissions are granted at install.
 */
class RelaxService : Service(), AudioManager.OnAudioFocusChangeListener {
    companion object {
        private const val TAG = "RelaxService"
        const val ACTION_PLAY = "com.lekhanpro.cyclecare.relax.PLAY"
        const val ACTION_UPDATE = "com.lekhanpro.cyclecare.relax.UPDATE"
        const val ACTION_PAUSE = "com.lekhanpro.cyclecare.relax.PAUSE"
        const val ACTION_RESUME = "com.lekhanpro.cyclecare.relax.RESUME"
        const val ACTION_STOP = "com.lekhanpro.cyclecare.relax.STOP"
        private const val ACTION_LOOK = "com.lekhanpro.cyclecare.relax.LOOK"
        private const val CHANNEL_ID = "relax_playback"
        private const val NOTIFICATION_ID = 7301

        /** Told about every change, on the main thread. Set by RelaxChannel. */
        @Volatile var listener: ((Map<String, Any?>) -> Unit)? = null

        /** The last state reported, for a screen that opens later. */
        @Volatile var lastState: Map<String, Any?> = mapOf("playback" to "stopped")
            private set

        fun intent(context: Context, action: String): Intent =
            Intent(context, RelaxService::class.java).setAction(action)

        /** The app goes by another name now: what is on screen follows. */
        fun follow(context: Context) {
            if (lastState["playback"] == "stopped") return
            try {
                context.startService(intent(context, ACTION_LOOK))
            } catch (e: IllegalStateException) {
                // In the background. The next change of the sound shows it.
            }
        }
    }

    private enum class Playback { STOPPED, PLAYING, PAUSED }

    private val main = Handler(Looper.getMainLooper())
    private var engine: RelaxEngine? = null
    private var playback = Playback.STOPPED
    private var title = "Relax"
    private var session: MediaSession? = null
    private var focusRequest: AudioFocusRequest? = null
    private var resumeOnFocus = false
    private var noisyRegistered = false
    private var foreground = false
    private var wakeLock: PowerManager.WakeLock? = null

    private val audioManager by lazy { getSystemService(AUDIO_SERVICE) as AudioManager }

    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) pause("noisy")
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
        session = MediaSession(this, "CycleCareRelax").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() = resume("remote")
                override fun onPause() = pause("remote")
                override fun onStop() = stopAll("remote")
            })
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_PLAY -> play(intent)
            ACTION_UPDATE -> update(intent)
            ACTION_PAUSE -> pause(if (intent.getBooleanExtra("fromApp", false)) null else "remote")
            ACTION_RESUME -> resume(if (intent.getBooleanExtra("fromApp", false)) null else "remote")
            ACTION_STOP -> stopAll(if (intent.getBooleanExtra("fromApp", false)) null else "remote")
            else -> if (playback == Playback.STOPPED) stopSelf() else if (intent?.action == ACTION_LOOK) report(null)
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        release()
        session?.release()
        session = null
        super.onDestroy()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Swiping the app away while paused ends it; while playing it plays on.
        if (playback != Playback.PLAYING) stopAll(null)
        super.onTaskRemoved(rootIntent)
    }

    // ── Commands ──────────────────────────────────────────────────────────

    private fun layersOf(intent: Intent): List<LayerSpec> {
        val ids = intent.getStringArrayExtra("ids") ?: return emptyList()
        val paths = intent.getStringArrayExtra("paths") ?: return emptyList()
        val gains = intent.getFloatArrayExtra("gains") ?: return emptyList()
        val frames = intent.getIntArrayExtra("frames") ?: return emptyList()
        val pads = intent.getIntArrayExtra("pads") ?: return emptyList()
        return ids.indices.map { LayerSpec(ids[it], paths[it], gains[it], frames[it], pads[it]) }
    }

    private fun timerOf(intent: Intent, key: String): Long? =
        intent.getLongExtra(key, -1L).takeIf { it > 0 }

    private fun play(intent: Intent) {
        title = intent.getStringExtra("title") ?: "Relax"
        // A service started with startForegroundService must show its
        // notification at once, whatever happens next.
        playback = Playback.PLAYING
        goForeground()
        if (!requestFocus()) {
            stopAll("focus")
            return
        }
        val layers = layersOf(intent)
        if (layers.isEmpty()) {
            stopAll(null)
            return
        }
        val current = engine ?: RelaxEngine { main.post { stopAll("timer") } }.also { engine = it }
        current.start(layers, timerOf(intent, "timerMs"), timerOf(intent, "fadeMs"))
        holdWakeLock(timerOf(intent, "timerMs"))
        registerNoisy()
        session?.isActive = true
        report(null)
    }

    private fun update(intent: Intent) {
        val current = engine ?: return
        title = intent.getStringExtra("title") ?: title
        val layers = layersOf(intent)
        if (layers.isEmpty()) {
            stopAll(null)
            return
        }
        current.setLayers(layers)
        if (intent.getBooleanExtra("restartTimer", false)) {
            current.setTimer(timerOf(intent, "timerMs"), timerOf(intent, "fadeMs"))
            if (playback == Playback.PLAYING) holdWakeLock(timerOf(intent, "timerMs"))
        }
        report(null)
    }

    private fun pause(reason: String?) {
        if (playback != Playback.PLAYING) return
        engine?.pause()
        playback = Playback.PAUSED
        releaseWakeLock()
        unregisterNoisy()
        if (reason != "focus") {
            resumeOnFocus = false
            abandonFocus()
        }
        // Paused, the notification can be swiped away, which stops it.
        if (foreground) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_DETACH)
            } else {
                @Suppress("DEPRECATION") stopForeground(false)
            }
            foreground = false
        }
        report(reason)
    }

    private fun resume(reason: String?) {
        if (playback != Playback.PAUSED || engine == null) return
        if (!requestFocus()) {
            report("focus")
            return
        }
        playback = Playback.PLAYING
        goForeground()
        engine?.resume()
        holdWakeLock(engine?.remainingMs)
        registerNoisy()
        report(reason)
    }

    private fun stopAll(reason: String?) {
        playback = Playback.STOPPED
        release()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION") stopForeground(true)
        }
        foreground = false
        getSystemService(NotificationManager::class.java).cancel(NOTIFICATION_ID)
        report(reason)
        stopSelf()
    }

    private fun release() {
        engine?.release()
        engine = null
        releaseWakeLock()
        unregisterNoisy()
        resumeOnFocus = false
        abandonFocus()
        session?.isActive = false
    }

    // ── Audio focus ───────────────────────────────────────────────────────

    private fun requestFocus(): Boolean {
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build(),
                )
                .setWillPauseWhenDucked(false)
                .setOnAudioFocusChangeListener(this, main)
                .build()
                .also { focusRequest = it }
            audioManager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(this, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
        }
        return result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun abandonFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION") audioManager.abandonAudioFocus(this)
        }
    }

    override fun onAudioFocusChange(change: Int) {
        when (change) {
            // Another app plays sound for good: pause and stay paused.
            AudioManager.AUDIOFOCUS_LOSS -> {
                resumeOnFocus = false
                pause("focus")
                abandonFocus()
            }
            // A call, or a short sound: pause, and play on after it.
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                resumeOnFocus = playback == Playback.PLAYING
                pause("focus")
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> engine?.duck(0.3f)
            AudioManager.AUDIOFOCUS_GAIN -> {
                engine?.duck(1f)
                if (resumeOnFocus) {
                    resumeOnFocus = false
                    resume(null)
                }
            }
        }
    }

    private fun registerNoisy() {
        if (noisyRegistered) return
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(noisy, filter, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(noisy, filter)
        }
        noisyRegistered = true
    }

    private fun unregisterNoisy() {
        if (!noisyRegistered) return
        try {
            unregisterReceiver(noisy)
        } catch (_: IllegalArgumentException) {
        }
        noisyRegistered = false
    }

    // ── Keeping awake ─────────────────────────────────────────────────────

    /** Held while playing, never longer than the timer and a minute, or
     *  eight hours without a timer. */
    private fun holdWakeLock(timerMs: Long?) {
        releaseWakeLock()
        val power = getSystemService(POWER_SERVICE) as PowerManager
        wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "CycleCare:relax").apply {
            setReferenceCounted(false)
            acquire((timerMs ?: (8 * 60 * 60 * 1000L)) + 60_000L)
        }
    }

    private fun releaseWakeLock() {
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    // ── Notification and session ──────────────────────────────────────────

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Relax sounds", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Pause or stop the Relax sounds while they play."
                setShowBadge(false)
                setSound(null, null)
                enableVibration(false)
            },
        )
    }

    private fun pending(action: String, code: Int): PendingIntent = PendingIntent.getService(
        this, code, intent(this, action),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun buildNotification(): Notification {
        val playing = playback == Playback.PLAYING
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }
        val open = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(this, 1, it, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }
        @Suppress("DEPRECATION")
        val toggle = if (playing) {
            Notification.Action.Builder(android.R.drawable.ic_media_pause, "Pause", pending(ACTION_PAUSE, 2)).build()
        } else {
            Notification.Action.Builder(android.R.drawable.ic_media_play, "Play", pending(ACTION_RESUME, 3)).build()
        }
        @Suppress("DEPRECATION")
        val stop = Notification.Action.Builder(
            android.R.drawable.ic_menu_close_clear_cancel, "Stop", pending(ACTION_STOP, 4),
        ).build()
        return builder
            .setSmallIcon(LauncherLooks.current(this).statusIcon)
            .setContentTitle(title)
            .setContentText(if (playing) "Relax · playing" else "Relax · paused")
            .setContentIntent(open)
            .setDeleteIntent(pending(ACTION_STOP, 5))
            .setOngoing(playing)
            .setShowWhen(false)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_TRANSPORT)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(toggle)
            .addAction(stop)
            .setStyle(
                Notification.MediaStyle()
                    .setMediaSession(session?.sessionToken)
                    .setShowActionsInCompactView(0, 1),
            )
            .build()
    }

    private fun goForeground() {
        val notification = buildNotification()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            foreground = true
        } catch (e: Exception) {
            // Android 12 and later refuse a foreground start from the
            // background outside the allowed cases. It still plays while the
            // app is alive; the notification is posted as a plain one.
            Log.w(TAG, "Could not go to the foreground", e)
            getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, notification)
        }
    }

    private fun updateSession() {
        val playing = playback == Playback.PLAYING
        val look = LauncherLooks.current(this)
        val name = getString(look.label)
        session?.setMetadata(
            MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, title)
                .putString(MediaMetadata.METADATA_KEY_ARTIST, if (look.discreet) name else "$name Relax")
                .build(),
        )
        session?.setPlaybackState(
            PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or
                        PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP,
                )
                .setState(
                    when (playback) {
                        Playback.PLAYING -> PlaybackState.STATE_PLAYING
                        Playback.PAUSED -> PlaybackState.STATE_PAUSED
                        Playback.STOPPED -> PlaybackState.STATE_STOPPED
                    },
                    PlaybackState.PLAYBACK_POSITION_UNKNOWN,
                    if (playing) 1f else 0f,
                )
                .build(),
        )
    }

    private fun report(reason: String?) {
        updateSession()
        if (playback != Playback.STOPPED) {
            getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, buildNotification())
        }
        val state = mapOf(
            "playback" to when (playback) {
                Playback.PLAYING -> "playing"
                Playback.PAUSED -> "paused"
                Playback.STOPPED -> "stopped"
            },
            "reason" to reason,
            "remainingMs" to engine?.remainingMs,
        )
        lastState = state
        listener?.invoke(state)
    }
}

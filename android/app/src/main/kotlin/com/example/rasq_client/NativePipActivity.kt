package com.example.rasq_client

import android.app.Activity
import android.app.PictureInPictureParams
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Rational
import android.view.Gravity
import android.widget.FrameLayout
import android.widget.MediaController
import android.widget.VideoView
import io.flutter.FlutterInjector
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** A separate task lets RASQ return to its Flutter screen while the OS owns the video window. */
class NativePipActivity : Activity() {
    companion object {
        private val guides = setOf("android-notifications")
        private var serial = 0L
        private var pending: MethodChannel.Result? = null
        private val handler = Handler(Looper.getMainLooper())
        private val timeout = Runnable { complete(false) }

        private fun complete(success: Boolean) {
            handler.removeCallbacks(timeout)
            pending?.success(success)
            pending = null
        }

        fun handle(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
            if (call.method == "settings") {
                try {
                    val intent = if (Build.VERSION.SDK_INT >= 26) {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
                    } else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + activity.packageName))
                    activity.startActivity(intent)
                    result.success(true)
                } catch (_: RuntimeException) { result.success(false) }
                return
            }
            if (call.method != "start") { result.notImplemented(); return }
            val pip = call.argument<Boolean>("pip") ?: true
            if (pending != null || pip && (Build.VERSION.SDK_INT < 26 ||
                    !activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE))) {
                result.success(false); return
            }
            val guide = call.argument<String>("guide")
            val url = call.argument<String>("url")
            if (guide != null && guide !in guides || guide == null && Uri.parse(url ?: "").scheme !in setOf("http", "https")) {
                result.success(false); return
            }
            val intent = Intent(activity, NativePipActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                .putExtra("guide", guide).putExtra("url", url).putExtra("pip", pip)
                .putExtra("position", call.argument<Number>("position")?.toLong() ?: 0L)
                .putExtra("speed", call.argument<Number>("speed")?.toFloat() ?: 1f)
            intent.putExtra("request", ++serial)
            pending = result
            handler.postDelayed(timeout, 15000)
            try { activity.startActivity(intent) } catch (_: RuntimeException) { complete(false) }
        }
    }

    private fun finishRequest(success: Boolean) {
        if (intent.getLongExtra("request", -1) == serial) complete(success)
    }
    private var mediaSession: MediaSession? = null
    private lateinit var video: VideoView
    private lateinit var controls: MediaController
    private var ready = false
    private var shouldFloat = true
    private var position = 0L
    private var playing = true

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        shouldFloat = state?.getBoolean("float") ?: intent.getBooleanExtra("pip", true)
        position = state?.getLong("position") ?: intent.getLongExtra("position", 0)
        playing = state?.getBoolean("playing") ?: true
        val guide = intent.getStringExtra("guide")
        val uri = try {
            if (guide != null && guide in guides) {
                val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/settings_guides/$guide.mp4")
                val file = File(cacheDir, "rasq-guide-$guide.mp4")
                assets.open(key).use { input -> file.outputStream().use { input.copyTo(it) } }
                Uri.fromFile(file)
            } else Uri.parse(intent.getStringExtra("url"))
        } catch (_: Exception) { finishRequest(false); finish(); return }
        val frame = FrameLayout(this).apply { setBackgroundColor(android.graphics.Color.BLACK) }
        video = VideoView(this)
        frame.addView(video, FrameLayout.LayoutParams(-1, -1, Gravity.CENTER))
        setContentView(frame)
        controls = MediaController(this)
        video.setMediaController(controls)
        video.setOnErrorListener { _, _, _ -> finishRequest(false); finishAndRemoveTask(); true }
        mediaSession = MediaSession(this, "RASQ video").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() { video.start(); reportPlayback() }
                override fun onPause() { video.pause(); reportPlayback() }
                override fun onSeekTo(pos: Long) { video.seekTo(pos.coerceIn(0L, Int.MAX_VALUE.toLong()).toInt()); reportPlayback() }
            })
            isActive = true
        }
        video.setOnPreparedListener { player ->
            if (shouldFloat && (intent.getLongExtra("request", -1) != serial || pending == null)) {
                finishAndRemoveTask()
                return@setOnPreparedListener
            }
            ready = true
            if (position > 0) video.seekTo(position.coerceAtMost(Int.MAX_VALUE.toLong()).toInt())
            player.isLooping = true
            if (playing) video.start()
            if (Build.VERSION.SDK_INT >= 23 && playing) {
                try { player.playbackParams = player.playbackParams.setSpeed(intent.getFloatExtra("speed", 1f).coerceIn(0.5f, 2f)) }
                catch (_: RuntimeException) { /* Some codecs support normal speed only. */ }
            }
            reportPlayback()
            if (shouldFloat) video.post { enterVideoPip(player) } else finishRequest(true)
        }
        video.setVideoURI(uri)
    }

    private fun reportPlayback() {
        if (!ready) return
        val active = video.isPlaying
        mediaSession?.setPlaybackState(PlaybackState.Builder()
            .setActions(PlaybackState.ACTION_PLAY or PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_SEEK_TO)
            .setState(if (active) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                video.currentPosition.toLong(), if (active) intent.getFloatExtra("speed", 1f) else 0f).build())
    }

    private fun enterVideoPip(player: MediaPlayer) {
        if (isFinishing || isDestroyed) return
        if (Build.VERSION.SDK_INT < 26) { finishRequest(false); finish(); return }
        val ratio = player.videoWidth.toDouble() / player.videoHeight.coerceAtLeast(1)
        val aspect = Rational((ratio.coerceIn(1 / 2.39, 2.39) * 1000).toInt().coerceAtLeast(419), 1000)
        val entered = try { enterPictureInPictureMode(PictureInPictureParams.Builder().setAspectRatio(aspect).build()) }
                      catch (_: RuntimeException) { false }
        shouldFloat = false
        finishRequest(entered)
        if (!entered) finishAndRemoveTask()
    }

    override fun onPictureInPictureModeChanged(inPip: Boolean, config: Configuration) {
        super.onPictureInPictureModeChanged(inPip, config)
        if (::controls.isInitialized && inPip) controls.hide()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (ready && video.isPlaying && Build.VERSION.SDK_INT >= 26 && !isInPictureInPictureMode) {
            try { enterPictureInPictureMode(PictureInPictureParams.Builder().build()) } catch (_: RuntimeException) {}
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean("float", false)
        if (::video.isInitialized) {
            outState.putLong("position", video.currentPosition.toLong())
            outState.putBoolean("playing", video.isPlaying)
        }
    }

    override fun onStop() {
        super.onStop()
        if (::video.isInitialized && !isChangingConfigurations) video.pause()
    }

    override fun onDestroy() {
        mediaSession?.release()
        if (::video.isInitialized) video.stopPlayback()
        super.onDestroy()
    }
}

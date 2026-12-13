package io.rasq.frame_encoder

import android.graphics.Bitmap
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Handler
import android.os.Looper
import android.view.Surface
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.Executors

/** D-918: RGBA のフレームを MediaCodec(H.264、ハードウェア)+ MediaMuxer で mp4 に。 */
class RasqFrameEncoderPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private val encoders = HashMap<Int, FrameWriter>()
    private var nextId = 1
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "io.rasq/frame_encoder")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        worker.execute { encoders.values.forEach { it.cancel() }; encoders.clear() }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        worker.execute {
            try {
                val v = run(call)
                main.post { result.success(v) }
            } catch (e: Throwable) {
                main.post { result.error("encoder", e.message ?: e.toString(), null) }
            }
        }
    }

    private fun run(call: MethodCall): Any? = when (call.method) {
        "start" -> {
            val w = FrameWriter(
                call.argument<String>("path")!!,
                call.argument<Int>("width")!!,
                call.argument<Int>("height")!!,
                call.argument<Double>("fps")!!,
                call.argument<Int>("bitrate") ?: 12_000_000,
            )
            val id = nextId++
            encoders[id] = w
            id
        }
        "frame" -> {
            val w = encoders[call.argument<Int>("id")!!] ?: throw IllegalStateException("no encoder")
            w.append(call.argument<ByteArray>("rgba")!!, call.argument<Int>("index")!!)
            null
        }
        "finish" -> {
            val w = encoders.remove(call.argument<Int>("id")!!) ?: throw IllegalStateException("no encoder")
            w.finish()
            null
        }
        "cancel" -> {
            encoders.remove(call.argument<Int>("id"))?.cancel()
            null
        }
        else -> throw IllegalArgumentException("unknown method ${call.method}")
    }
}

private class FrameWriter(private val path: String, private val width: Int, private val height: Int, fps: Double, bitrate: Int) {
    private val codec: MediaCodec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
    private val muxer = MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    private val surface: Surface
    private val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    private val frameUs: Long = (1_000_000.0 / fps.coerceAtLeast(1.0)).toLong()
    private val info = MediaCodec.BufferInfo()
    private var track = -1
    private var started = false
    private var written = 0L

    init {
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
            setFloat(MediaFormat.KEY_FRAME_RATE, fps.toFloat())
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            // B フレームを使わない(出てきた順に時刻を振る)。
            setInteger(MediaFormat.KEY_MAX_B_FRAMES, 0)
        }
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        surface = codec.createInputSurface()
        codec.start()
    }

    fun append(rgba: ByteArray, index: Int) {
        // Bitmap の ARGB_8888 は、メモリ上は R, G, B, A の順(copyPixelsFromBuffer はそのまま写す)。
        bitmap.copyPixelsFromBuffer(ByteBuffer.wrap(rgba))
        val canvas = surface.lockHardwareCanvas()
        try {
            canvas.drawBitmap(bitmap, 0f, 0f, null)
        } finally {
            surface.unlockCanvasAndPost(canvas)
        }
        drain(false)
    }

    private fun drain(end: Boolean) {
        while (true) {
            val i = codec.dequeueOutputBuffer(info, if (end) 10_000 else 0)
            when {
                i == MediaCodec.INFO_TRY_AGAIN_LATER -> if (!end) return
                i == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    track = muxer.addTrack(codec.outputFormat)
                    muxer.start()
                    started = true
                }
                i >= 0 -> {
                    val buf = codec.getOutputBuffer(i)!!
                    if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) info.size = 0
                    if (info.size > 0 && started) {
                        // 描いた時刻ではなく、コマの順番から時刻を振る(Surface の時刻は描いた実時間)。
                        info.presentationTimeUs = written * frameUs
                        written++
                        buf.position(info.offset)
                        buf.limit(info.offset + info.size)
                        muxer.writeSampleData(track, buf, info)
                    }
                    codec.releaseOutputBuffer(i, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) return
                }
            }
        }
    }

    fun finish() {
        codec.signalEndOfInputStream()
        drain(true)
        release()
    }

    fun cancel() {
        try { release() } catch (_: Throwable) {}
        File(path).delete()
    }

    private fun release() {
        try { codec.stop() } catch (_: Throwable) {}
        codec.release()
        surface.release()
        bitmap.recycle()
        if (started) muxer.stop()
        muxer.release()
    }
}

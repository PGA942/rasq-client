package com.example.rasq_client

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * ほかのアプリからの共有 (D-698)。`ACTION_SEND` / `ACTION_SEND_MULTIPLE` の文字・画像・動画を受け、
 * ファイルはアプリのキャッシュ(`cache/share_in/`)へ写してから Dart へ渡す(`rasq/share_in`)。
 *
 * - Dart の準備ができる前(起動のもとになった共有)は持っておき、`take` で渡す。
 * - 受けるのは 10 個・1 個 200MB まで。読めないものは捨てる。
 * - 前の共有で写したファイルは、次の共有を受けたときに消す。
 */
class ShareInBridge(private val context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    companion object {
        private const val CHANNEL = "rasq/share_in"
        private const val MAX_FILES = 10
        private const val MAX_BYTES = 200L * 1024 * 1024
        private var current: ShareInBridge? = null
        private val pending = mutableListOf<Map<String, Any?>>()

        /** 共有の intent なら読んで(ファイルは別のスレッドで写して)渡す。読んだ intent からは中身を外す(作り直しで 2 度来ない)。 */
        fun take(context: Context, intent: Intent?) {
            val action = intent?.action ?: return
            if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return
            val text = listOfNotNull(intent.getStringExtra(Intent.EXTRA_SUBJECT), intent.getStringExtra(Intent.EXTRA_TEXT))
                .map { it.trim() }.filter { it.isNotEmpty() }.distinct().joinToString("\n")
            val uris = streams(intent)
            intent.action = null
            intent.removeExtra(Intent.EXTRA_TEXT)
            intent.removeExtra(Intent.EXTRA_STREAM)
            val app = context.applicationContext
            Thread {
                val files = copy(app, uris)
                val payload = mapOf("text" to text.ifEmpty { null }, "files" to files)
                if (text.isEmpty() && files.isEmpty()) return@Thread
                Handler(Looper.getMainLooper()).post { deliver(payload) }
            }.start()
        }

        @Suppress("DEPRECATION")
        private fun streams(intent: Intent): List<Uri> = when (intent.action) {
            Intent.ACTION_SEND -> listOfNotNull(
                if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java) else intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri,
            )
            else -> (if (Build.VERSION.SDK_INT >= 33) intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java) else intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)) ?: emptyList()
        }.take(MAX_FILES)

        private fun copy(context: Context, uris: List<Uri>): List<Map<String, Any?>> {
            if (uris.isEmpty()) return emptyList()
            val dir = File(context.cacheDir, "share_in")
            dir.deleteRecursively()
            dir.mkdirs()
            val out = mutableListOf<Map<String, Any?>>()
            uris.forEachIndexed { i, uri ->
                try {
                    val mime = context.contentResolver.getType(uri)
                    if (mime != null && !mime.startsWith("image/") && !mime.startsWith("video/")) return@forEachIndexed
                    val name = displayName(context, uri) ?: "shared_$i"
                    val safe = name.replace(Regex("[^A-Za-z0-9._-]"), "_").take(80)
                    val file = File(dir, "${i}_$safe")
                    var total = 0L
                    context.contentResolver.openInputStream(uri)?.use { input ->
                        file.outputStream().use { output ->
                            val buf = ByteArray(64 * 1024)
                            while (true) {
                                val n = input.read(buf)
                                if (n < 0) break
                                total += n
                                if (total > MAX_BYTES) throw IllegalStateException("too large")
                                output.write(buf, 0, n)
                            }
                        }
                    } ?: return@forEachIndexed
                    out.add(mapOf("path" to file.absolutePath, "mimeType" to mime, "name" to name))
                } catch (_: Exception) {
                    // 読めない / 大きすぎるものは捨てる。
                }
            }
            return out
        }

        private fun displayName(context: Context, uri: Uri): String? = try {
            context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0) else null
            }
        } catch (_: Exception) {
            null
        }

        private fun deliver(payload: Map<String, Any?>) {
            val bridge = current
            if (bridge?.ready == true) bridge.channel?.invokeMethod("shared", payload) else pending.add(payload)
        }
    }

    private var channel: MethodChannel? = MethodChannel(messenger, CHANNEL).also { it.setMethodCallHandler(this) }
    private var ready = false

    init {
        current = this
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        if (current === this) current = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "take" -> {
                ready = true
                result.success(pending.toList())
                pending.clear()
            }
            else -> result.notImplemented()
        }
    }
}

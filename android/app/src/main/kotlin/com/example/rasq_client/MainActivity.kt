package com.example.rasq_client

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var glimpse: ScreenGlimpseBridge? = null
    private var astellAudio: AstellAudioBridge? = null
    private var webSnapshot: WebSnapshotBridge? = null
    private var shareIn: ShareInBridge? = null
    private var deviceCalendar: DeviceCalendarBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rasq/native_pip")
            .setMethodCallHandler { call, result -> NativePipActivity.handle(this, call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rasq/launcher_icon").setMethodCallHandler { call, result ->
            val icons = listOf("default", "VerifiedPerson", "VerifiedCompany", "VerifiedGovernment")
            fun component(icon: String): ComponentName {
                val suffix = if (icon == "default") "Default" else icon
                return ComponentName(packageName, "com.example.rasq_client.Launcher$suffix")
            }
            fun active(icon: String): Boolean = when (packageManager.getComponentEnabledSetting(component(icon))) {
                PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> icon == "default"
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                else -> false
            }
            when (call.method) {
                "get" -> result.success(icons.firstOrNull(::active) ?: "default")
                "set" -> {
                    val icon = call.arguments as? String
                    if (icon == null || icon !in icons) result.error("unknown_icon", null, null)
                    else try {
                        val order = listOf(icon) + icons.filter { it != icon }
                        val changes = order.filter { active(it) != (it == icon) }.map {
                            component(it) to if (it == icon) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                        }
                        if (android.os.Build.VERSION.SDK_INT >= 33 && changes.isNotEmpty()) {
                            packageManager.setComponentEnabledSettings(changes.map { (name, state) ->
                                PackageManager.ComponentEnabledSetting(name, state, PackageManager.DONT_KILL_APP)
                            })
                        } else {
                            for ((name, state) in changes) packageManager.setComponentEnabledSetting(name, state, PackageManager.DONT_KILL_APP)
                        }
                        result.success(null)
                    } catch (e: RuntimeException) {
                        result.error("icon_change_failed", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        glimpse = ScreenGlimpseBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        // AsTell の通話 (D-455): マイク / Bluetooth の許可と、ルームにいる間の前面サービス。
        astellAudio = AstellAudioBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        // アプリの中のブラウザの「この画面を探す」(D-552): 見えている範囲の写し。
        webSnapshot = WebSnapshotBridge(flutterEngine)
        // ほかのアプリからの共有 (D-698)。
        shareIn = ShareInBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        deviceCalendar = DeviceCalendarBridge(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        glimpse?.detach()
        glimpse = null
        astellAudio?.detach()
        astellAudio = null
        webSnapshot?.detach()
        webSnapshot = null
        shareIn?.detach()
        shareIn = null
        deviceCalendar?.detach()
        deviceCalendar = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 「読み取りました」の通知から起動した (D-416)。作り直し(回転など)のときは同じ intent が来るので見ない。
        if (savedInstanceState == null) ScreenGlimpseBridge.takeOpenIntent(intent, deliver = false)
        if (savedInstanceState == null) ShareInBridge.take(this, intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        ScreenGlimpseBridge.takeOpenIntent(intent, deliver = true)
        ShareInBridge.take(this, intent)
    }

    // 画面の読み取りの同意 (D-416) はここで受ける。ほかはこれまでどおりプラグインへ。
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (glimpse?.onActivityResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (glimpse?.onRequestPermissionsResult(requestCode, grantResults) == true) return
        if (astellAudio?.onRequestPermissionsResult(requestCode) == true) return
        if (deviceCalendar?.onRequestPermissionsResult(requestCode) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}

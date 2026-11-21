import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // macOS の GUI アプリは、開けるファイル数の既定が 256。画像のキャッシュ / 通信 / 動画の書き出しが重なると尽きて
  // 「Too many open files」になり、AVFoundation が動画を開けなくなる(-11800)。起動時に上げておく。
  override func applicationWillFinishLaunching(_ notification: Notification) {
    var limit = rlimit()
    if getrlimit(RLIMIT_NOFILE, &limit) == 0 {
      let wanted: rlim_t = 8192
      limit.rlim_cur = min(wanted, limit.rlim_max)
      setrlimit(RLIMIT_NOFILE, &limit)
    }
    linkForwarder.window = { [weak self] in self?.mainFlutterWindow }
    addApplicationLifecycleDelegate(linkForwarder)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  // `rasq://` のリンク (D-621): macOS の Flutter はディープリンクをフレームワークへ渡さないので、iOS / Android と同じ
  // `flutter/navigation` の pushRouteInformation に載せて渡す([RasqLinkForwarder])。
  private let linkForwarder = RasqLinkForwarder()

}

/// `rasq://` のリンクを Dart へ (D-621)。Mastodon の連携の受領証 (`rasq://oauth?state&receipt`、D-593) は
/// `installOAuthReturnListener` がルーターより先に受け、ほかの `rasq://` はルーター(rasq_links.dart)へ行く。
/// 起動前に届いたものは、エンジンのチャンネルの貯め置きで Dart の受け口ができてから届く。
final class RasqLinkForwarder: NSObject, FlutterAppLifecycleDelegate {
  var window: () -> NSWindow? = { nil }

  func handleOpen(_ urls: [URL]) -> Bool {
    let links = urls.filter { $0.scheme == "rasq" }
    guard !links.isEmpty,
      let controller = window()?.contentViewController as? FlutterViewController
    else { return false }
    let navigation = FlutterMethodChannel(
      name: "flutter/navigation", binaryMessenger: controller.engine.binaryMessenger,
      codec: FlutterJSONMethodCodec.sharedInstance())
    for url in links {
      navigation.invokeMethod(
        "pushRouteInformation", arguments: ["location": url.absoluteString, "state": NSNull()])
    }
    NSApp.activate(ignoringOtherApps: true)
    return true
  }
}

import Flutter
import Photos
import AVFoundation
import ReplayKit
import UIKit
import UserNotifications

/// 画面の読み取り (D-417) の iOS 側の口(`rasq/screen_glimpse`、Android の `ScreenGlimpseBridge` と同じ形)。
///
/// - `start`: 通知の許可をたずねて(断られても続ける。RASQ に戻れば結果は出る)、端末の「画面の配信」のシートを出す。
///   拡張機能が始まったら `started`、シートを閉じたら / 2 分たっても始まらなければ `denied`。ブラウザは Dart が開く。
/// - 配信を止めると拡張機能が結果をキーチェーンに残す(`GlimpseStore`)。RASQ が前に来たとき / Darwin 通知で取り出して
///   `dir/<id>/frame_n.jpg` + `meta.json`(Android と同じ形)に書き、`done` → `open` を送る。
/// - Dart がまだ聞いていない(起動したばかり)ときは、`takeLaunchOpen` で渡す。
final class ScreenGlimpseBridge: NSObject {
  private let channel: FlutterMethodChannel
  private var running = false
  private var runID: String?
  private var liveTrack: BroadcastTrack?
  private var announcedMovies = Set<String>()
  private var pendingStart: FlutterResult?
  private var startWatch: Timer?
  private var dartReady = false
  private var launchOpen: String?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "rasq/screen_glimpse", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
    let center = CFNotificationCenterGetDarwinNotifyCenter()
    let me = Unmanaged.passUnretained(self).toOpaque()
    CFNotificationCenterAddObserver(center, me, { _, observer, name, _, _ in
      guard let observer, let name else { return }
      let bridge = Unmanaged<ScreenGlimpseBridge>.fromOpaque(observer).takeUnretainedValue()
      let n = name.rawValue as String
      DispatchQueue.main.async { n == GlimpseShared.started as String ? bridge.onStarted() : bridge.collect() }
    }, GlimpseShared.started, nil, .deliverImmediately)
    CFNotificationCenterAddObserver(center, me, { _, observer, _, _, _ in
      guard let observer else { return }
      let bridge = Unmanaged<ScreenGlimpseBridge>.fromOpaque(observer).takeUnretainedValue()
      DispatchQueue.main.async { bridge.collect() }
    }, GlimpseShared.finished, nil, .deliverImmediately)
    // 後ろにいるあいだの Darwin 通知は届かないことがあるので、前に来たときにも見る。
    NotificationCenter.default.addObserver(self, selector: #selector(becameActive), name: UIApplication.didBecomeActiveNotification, object: nil)
  }

  private static var dir: URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("screen_glimpse", isDirectory: true)
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "find", "hold", "record", "live", "endBroadcast", "takeMovie", "ackMovie":
      handleBroadcast(call, result)
    case "start": start(result)
    case "cancel":
      if running { GlimpseShared.post(GlimpseShared.cancel) }
      running = false
      finishStart("denied")
      result(nil)
    case "probeBroadcast":
      runID = nil
      announcedMovies.removeAll()
      becameActive()
      result(nil)
    case "state": result(running ? "running" : "idle")
    case "dir": result(Self.dir.path)
    case "takeLaunchOpen":
      dartReady = true
      becameActive()
      let id = launchOpen
      launchOpen = nil
      result(id)
    case "dismissDone":
      UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [GlimpseShared.doneNotificationId])
      result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func start(_ result: @escaping FlutterResult) {
    if running || pendingStart != nil {
      result(["status": "busy"])
      return
    }
    guard #available(iOS 12.0, *), let root = Self.rootViewController() else {
      result(["status": "unavailable"])
      return
    }
    pendingStart = result
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
      DispatchQueue.main.async { self.presentPicker(on: root) }
    }
  }

  /// 「画面の配信」のシート。RPSystemBroadcastPickerView のボタンを代わりに押す(見えないところに置く)。
  @available(iOS 12.0, *)
  private func presentPicker(on root: UIViewController) {
    let picker = RPSystemBroadcastPickerView(frame: CGRect(x: -100, y: -100, width: 44, height: 44))
    picker.preferredExtension = (Bundle.main.bundleIdentifier ?? "com.example.rasqClient") + ".ScreenGlimpseBroadcast"
    picker.showsMicrophoneButton = false
    root.view.addSubview(picker)
    guard let button = picker.subviews.compactMap({ $0 as? UIButton }).first else {
      picker.removeFromSuperview()
      finishStart("unavailable")
      return
    }
    button.sendActions(for: .touchUpInside)
    var seen = false
    var closedAt: Date?
    let began = Date()
    startWatch = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
      guard let self else { return }
      let showing = root.presentedViewController != nil
      if showing { seen = true; closedAt = nil }
      if seen, !showing, closedAt == nil { closedAt = Date() }
      // シートを閉じてから少し待つ(始まった知らせが遅れて届くことがある)。
      if let c = closedAt, Date().timeIntervalSince(c) > 2 { self.finishStart("denied") }
      if Date().timeIntervalSince(began) > 120 { self.finishStart("denied") }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { picker.removeFromSuperview() }
  }

  @objc private func becameActive() {
    collect()
    announceMovies()
    GlimpseShared.post(GlimpseShared.probe)
  }

  private func onStarted() {
    guard let id = BroadcastCommand.active, runID != id || !dartReady else { return }
    if dartReady { runID = id }
    running = true
    if pendingStart != nil { _ = BroadcastCommand(id: id, mode: "find").store() }
    finishStart("started")
    let mode = BroadcastCommand.load(for: id)?.mode
    if mode != "record" && mode != "live" { emit(["type": "armed", "id": id]) }
  }

  private func finishStart(_ status: String) {
    startWatch?.invalidate()
    startWatch = nil
    guard let r = pendingStart else { return }
    pendingStart = nil
    r(["status": status])
  }

  /// 拡張機能が残した結果を取り出す。
  @objc private func collect() {
    guard let (r, frames) = GlimpseStore.take() else { return }
    running = false
    runID = nil
    liveTrack?.close()
    liveTrack = nil
    if r.outcome == "recorded" { announceMovies() }
    guard r.outcome == "done", !frames.isEmpty, Self.isValidId(r.id) else {
      emit(["type": "stopped", "id": r.id, "reason": r.outcome])
      return
    }
    let dir = Self.dir.appendingPathComponent(r.id, isDirectory: true)
    do {
      try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      var names: [String] = []
      for (i, f) in frames.enumerated() {
        let name = "frame_\(i).jpg"
        try f.write(to: dir.appendingPathComponent(name))
        names.append(name)
      }
      let meta: [String: Any] = ["id": r.id, "capturedAt": Self.iso(r.capturedAtMillis), "width": r.width, "height": r.height, "frames": names]
      try JSONSerialization.data(withJSONObject: meta).write(to: dir.appendingPathComponent("meta.json"))
    } catch {
      NSLog("ScreenGlimpse: write %@", error.localizedDescription)
      try? FileManager.default.removeItem(at: dir)
      emit(["type": "stopped", "reason": "error"])
      return
    }
    if dartReady {
      emit(["type": "done", "id": r.id])
      emit(["type": "open", "id": r.id])
    } else {
      launchOpen = r.id
    }
  }

  private func announceMovies() {
    guard dartReady else { return }
    for id in GlimpseStore.movies().keys where announcedMovies.insert(id).inserted {
      emit(["type": "movie", "id": id])
    }
  }

  private func handleBroadcast(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    guard let id = args?["id"] as? String, Self.isValidId(id) else { result(false); return }
    if call.method == "ackMovie" { GlimpseStore.forgetMovie(id); announcedMovies.remove(id); result(nil); return }
    if call.method == "takeMovie" {
      guard let asset = GlimpseStore.movies()[id] else { result(nil); return }
      exportMovie(asset, id: id, maxBytes: args?["maxBytes"] as? Int ?? 32 * 1024 * 1024, result: result)
      return
    }
    guard BroadcastCommand.active == id else { result(false); return }
    switch call.method {
    case "find", "hold": result(BroadcastCommand(id: id, mode: call.method).store())
    case "record":
      PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
        DispatchQueue.main.async {
          result((status == .authorized || status == .limited) && BroadcastCommand(id: id, mode: "record").store())
        }
      }
    case "endBroadcast":
      GlimpseShared.post(GlimpseShared.cancel)
      liveTrack?.close()
      liveTrack = nil
      result(true)
    case "live":
      guard liveTrack == nil, let stream = args?["stream"] as? String,
            let track = BroadcastTrack(run: id, streamId: stream, lost: {
              if BroadcastCommand.active == id { GlimpseShared.post(GlimpseShared.cancel) }
            }) else { result(false); return }
      liveTrack = track
      track.start { result($0) }
    default: result(false)
    }
  }

  /// Export only the asset identified by the extension. Keep the original in Photos even if attachment fails.
  private func exportMovie(_ assetID: String, id: String, maxBytes: Int, result: @escaping FlutterResult) {
    guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject else { result(nil); return }
    let options = PHVideoRequestOptions()
    options.isNetworkAccessAllowed = true
    PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { input, _, _ in
      guard let input, let export = AVAssetExportSession(asset: input, presetName: AVAssetExportPresetMediumQuality) else {
        DispatchQueue.main.async { result(nil) }; return
      }
      let dir = Self.dir.appendingPathComponent(id, isDirectory: true)
      let file = dir.appendingPathComponent("recording.mp4")
      do {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
      } catch { DispatchQueue.main.async { result(nil) }; return }
      export.outputFileType = .mp4
      export.outputURL = file
      let limit = min(128 * 1024 * 1024, max(1, maxBytes))
      export.fileLengthLimit = Int64(limit)
      export.shouldOptimizeForNetworkUse = true
      export.exportAsynchronously {
        let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let ok = export.status == .completed && size > 0 && size <= limit
        if !ok { try? FileManager.default.removeItem(at: file) }
        DispatchQueue.main.async { result(ok ? file.path : nil) }
      }
    }
  }

  private func emit(_ e: [String: Any]) {
    guard dartReady else { return }
    channel.invokeMethod("event", arguments: e)
  }

  private static func isValidId(_ id: String) -> Bool {
    id.range(of: "^[a-z0-9-]{8,64}$", options: .regularExpression) != nil
  }

  private static func iso(_ millis: Int64) -> String {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f.string(from: Date(timeIntervalSince1970: Double(millis) / 1000))
  }

  private static func rootViewController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first { $0.isKeyWindow }
    var vc = window?.rootViewController
    while let p = vc?.presentedViewController { vc = p }
    return vc
  }
}

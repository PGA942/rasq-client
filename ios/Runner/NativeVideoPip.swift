import AVFoundation
import AVKit
import Flutter
import SafariServices
import UIKit

/// Owns the playback session until the system closes PiP or restores the player.
final class NativeVideoPip: NSObject, AVPictureInPictureControllerDelegate, AVPlayerViewControllerDelegate {
  private let channel: FlutterMethodChannel
  private let assetKey: (String) -> String
  private weak var presenter: UIViewController?
  private var player: AVPlayer?
  private var source: UIView?
  private var controller: AVPictureInPictureController?
  private var observation: NSKeyValueObservation?
  private var itemObservation: NSKeyValueObservation?
  private var repeatObserver: NSObjectProtocol?
  private var pending: FlutterResult?
  private var timeout: DispatchWorkItem?
  private var cachedCopy: URL?
  private var restoring = false
  private var starting = false
  private var rate: Float = 1

  init(registrar: FlutterPluginRegistrar) {
    channel = FlutterMethodChannel(name: "rasq/native_pip", binaryMessenger: registrar.messenger())
    assetKey = { registrar.lookupKey(forAsset: $0) }
    super.init()
    channel.setMethodCallHandler { [weak self] call, reply in
      guard let self else { reply(false); return }
      if call.method == "settings" { self.openSettings(call.arguments as? String, reply); return }
      guard call.method == "start", let args = call.arguments as? [String: Any] else { reply(FlutterMethodNotImplemented); return }
      self.start(args, reply)
    }
  }

  private func openSettings(_ guide: String?, _ reply: @escaping FlutterResult) {
    if guide == "ios-safari" {
      #if compiler(>=6.2)
      if #available(iOS 26.2, *) {
        let plugins = Bundle.main.builtInPlugInsURL
        let identifier = plugins.flatMap { Bundle(url: $0.appendingPathComponent("RasqRedirect.appex")) }?.bundleIdentifier
        if let identifier {
          SFSafariSettings.openExtensionsSettings(forIdentifiers: [identifier]) { error in reply(error == nil) }
          return
        }
      }
      #endif
      // Older iOS versions require navigation from the system Settings app.
      reply(false); return
    }
    let destination: String
    if #available(iOS 16.0, *) { destination = UIApplication.openNotificationSettingsURLString }
    else { destination = UIApplication.openSettingsURLString }
    guard let url = URL(string: destination) else { reply(false); return }
    UIApplication.shared.open(url, options: [:]) { reply($0) }
  }

  private func frontController() -> UIViewController? {
    var vc = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .first(where: { $0.activationState == .foregroundActive })?.windows.first(where: { $0.isKeyWindow })?.rootViewController
    while let shown = vc?.presentedViewController, !shown.isBeingDismissed { vc = shown }
    return vc
  }

  private func start(_ args: [String: Any], _ reply: @escaping FlutterResult) {
    guard pending == nil, controller?.isPictureInPictureActive != true, let host = frontController() else { reply(false); return }
    clear()
    let url: URL
    if let guide = args["guide"] as? String {
      guard ["ios-safari", "ios-notifications"].contains(guide),
            let path = Bundle.main.path(forResource: assetKey("assets/settings_guides/\(guide).mp4"), ofType: nil) else { reply(false); return }
      url = URL(fileURLWithPath: path)
    } else if let path = args["cachedFile"] as? String {
      // The Dart controller may own an ATS fallback file and remove it as it closes.
      let source = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
      let temp = FileManager.default.temporaryDirectory.standardizedFileURL.resolvingSymlinksInPath()
      guard source.path.hasPrefix(temp.path + (temp.path.hasSuffix("/") ? "" : "/") + "rasq_video") else { reply(false); return }
      let copy = temp.appendingPathComponent("pip-" + UUID().uuidString).appendingPathExtension(source.pathExtension)
      do { try FileManager.default.linkItem(at: source, to: copy) } catch { reply(false); return }
      cachedCopy = copy
      url = copy
    } else if let raw = args["url"] as? String, let remote = URL(string: raw),
              ["http", "https"].contains(remote.scheme?.lowercased() ?? ""), remote.host != nil {
      url = remote
    } else { reply(false); return }
    let pip = args["pip"] as? Bool ?? true
    guard !pip || AVPictureInPictureController.isPictureInPictureSupported() else { clear(); reply(false); return }
    let item = AVPlayerItem(url: url)
    let av = AVPlayer(playerItem: item)
    player = av
    presenter = host
    pending = reply
    rate = min(2, max(0.5, (args["speed"] as? NSNumber)?.floatValue ?? 1))
    let session = AVAudioSession.sharedInstance()
    do {
      if session.category != .playAndRecord { try session.setCategory(.playback, mode: .moviePlayback) }
      try session.setActive(true)
    } catch { finish(false); return }
    repeatObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self, weak av] _ in
      av?.seek(to: .zero) { _ in if let self, let av { av.playImmediately(atRate: self.rate) } }
    }
    let position = max(0, (args["position"] as? NSNumber)?.int64Value ?? 0)
    if position > 0 { av.seek(to: CMTime(value: position, timescale: 1000)) }
    if !pip {
      showPlayer(from: host) { [weak self] ok in self?.finish(ok) }
      return
    }
    let view = UIView(frame: CGRect(x: host.view.bounds.midX - 80, y: host.view.bounds.midY - 45, width: 160, height: 90))
    view.backgroundColor = .black
    view.isUserInteractionEnabled = false
    let layer = AVPlayerLayer(player: av)
    layer.frame = view.bounds
    view.layer.addSublayer(layer)
    host.view.addSubview(view)
    source = view
    guard let pc = AVPictureInPictureController(playerLayer: layer) else { finish(false); return }
    controller = pc
    pc.delegate = self
    let deadline = DispatchWorkItem { [weak self] in self?.finish(false) }
    timeout = deadline
    DispatchQueue.main.asyncAfter(deadline: .now() + 14, execute: deadline)
    itemObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
      if item.status == .failed { DispatchQueue.main.async { self?.finish(false) } }
    }
    observation = pc.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] pc, _ in
      DispatchQueue.main.async {
        guard let self, self.controller === pc, self.pending != nil, !self.starting, pc.isPictureInPicturePossible else { return }
        self.starting = true
        pc.startPictureInPicture()
      }
    }
    av.playImmediately(atRate: rate)
  }

  private func showPlayer(from host: UIViewController, completion: @escaping (Bool) -> Void) {
    guard let av = player, host.viewIfLoaded?.window != nil else { completion(false); return }
    let full = AVPlayerViewController()
    full.player = av
    full.delegate = self
    full.modalPresentationStyle = .fullScreen
    host.present(full, animated: true) { [weak self] in
      if let self { av.playImmediately(atRate: self.rate) }
      completion(true)
    }
  }

  func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
    source?.alpha = 0.01
    finish(true)
  }

  func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) { finish(false) }

  func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
    guard let host = frontController() ?? presenter else { completionHandler(false); return }
    restoring = true
    showPlayer(from: host) { [weak self] ok in
      self?.restoring = ok
      completionHandler(ok)
    }
  }

  func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
    if restoring {
      source?.removeFromSuperview()
      source = nil
      controller = nil
      restoring = false
    } else { clear() }
  }

  func playerViewController(_ playerViewController: AVPlayerViewController, willEndFullScreenPresentationWithAnimationCoordinator coordinator: UIViewControllerTransitionCoordinator) {
    let wasDismissed = playerViewController.isBeingDismissed
    coordinator.animate(alongsideTransition: nil) { [weak self] context in
      guard let self, self.player === playerViewController.player, !context.isCancelled,
            wasDismissed || playerViewController.presentingViewController == nil else { return }
      self.clear()
    }
  }

  private func finish(_ ok: Bool) {
    guard let reply = pending else { return }
    pending = nil
    timeout?.cancel()
    timeout = nil
    observation = nil
    itemObservation = nil
    if !ok { clear() }
    reply(ok)
  }

  private func clear() {
    timeout?.cancel()
    timeout = nil
    observation = nil
    itemObservation = nil
    if let token = repeatObserver { NotificationCenter.default.removeObserver(token) }
    repeatObserver = nil
    controller?.delegate = nil
    controller = nil
    source?.removeFromSuperview()
    source = nil
    player?.pause()
    player = nil
    if let cachedCopy { try? FileManager.default.removeItem(at: cachedCopy) }
    cachedCopy = nil
    starting = false
    restoring = false
  }
}

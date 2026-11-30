import CryptoKit
import EventKit
import Flutter
import Security
import UIKit
import UserNotifications
import Vision
import WebKit

#if canImport(webview_flutter_wkwebview)
  import webview_flutter_wkwebview
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var screenGlimpse: ScreenGlimpseBridge?
  private var webSnapshot: WebSnapshotBridge?
  // プラグインの Web カラムのログインの置き場 (D-635)。
  private var webStore: FlutterMethodChannel?
  // 画像の文字を端末の中で読む (D-640)。
  private var ocr: FlutterMethodChannel?
  private var nativeVideoPip: NativeVideoPip?
  private let deviceCalendar = RasqDeviceCalendar()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NativeVideoPip") {
      nativeVideoPip = NativeVideoPip(registrar: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RasqLauncherIcon") {
      let channel = FlutterMethodChannel(name: "rasq/launcher_icon", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        let icons = ["default", "VerifiedPerson", "VerifiedCompany", "VerifiedGovernment"]
        switch call.method {
        case "get": result(UIApplication.shared.alternateIconName ?? "default")
        case "set":
          guard let icon = call.arguments as? String, icons.contains(icon), UIApplication.shared.supportsAlternateIcons else {
            result(FlutterError(code: "icon_unavailable", message: nil, details: nil)); return
          }
          UIApplication.shared.setAlternateIconName(icon == "default" ? nil : icon) { error in
            DispatchQueue.main.async {
              if let error { result(FlutterError(code: "icon_change_failed", message: error.localizedDescription, details: nil)) }
              else { result(nil) }
            }
          }
        default: result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RasqDeviceCalendar") {
      let channel = FlutterMethodChannel(name: "rasq/device_calendar", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler(deviceCalendar.handle)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RasqSafariRedirect") {
      let channel = FlutterMethodChannel(name: "rasq/safari_redirect", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "setHosts", let hosts = call.arguments as? [String] else {
          result(FlutterMethodNotImplemented)
          return
        }
        let status = Self.storeSafariHosts(hosts)
        result(status == errSecSuccess ? nil : FlutterError(code: "safari_hosts", message: "Keychain status \(status)", details: nil))
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ScreenGlimpseBridge") {
      screenGlimpse = ScreenGlimpseBridge(messenger: registrar.messenger())
    }
    // アプリの中のブラウザの「この画面を探す」(D-552): 見えている範囲の写し。
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "WebSnapshotBridge") {
      webSnapshot = WebSnapshotBridge(registrar: registrar)
    }
    // プラグインの Web カラムのログインの置き場 (D-635): 次に作る WKWebView の置き場を予約する / 消す。
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RasqWebStore") {
      let channel = FlutterMethodChannel(name: "rasq/web_store", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        if !RasqWebStore.handle(call.method, call.arguments, { result($0) }) { result(FlutterMethodNotImplemented) }
      }
      webStore = channel
    }
    // 画像の文字を端末の中で読む (D-640、`ocr.read`): Apple Vision。画像も文字もどこにも送らない。
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RasqOcr") {
      let channel = FlutterMethodChannel(name: "rasq/ocr", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "read", let args = call.arguments as? [String: Any], let bytes = args["bytes"] as? FlutterStandardTypedData else {
          result(FlutterMethodNotImplemented)
          return
        }
        RasqOcr.read(bytes.data, langs: (args["langs"] as? [String]) ?? []) { blocks, error in
          result(error != nil ? ["error": error!] : ["engine": "vision", "blocks": blocks ?? []])
        }
      }
      ocr = channel
    }
  }

  private static func storeSafariHosts(_ hosts: [String]) -> OSStatus {
    guard let group = Bundle.main.object(forInfoDictionaryKey: "RASQSafariKeychainGroup") as? String,
          let data = try? JSONEncoder().encode(hosts) else { return errSecParam }
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrAccessGroup as String: group,
      kSecAttrService as String: "rasq.safari_redirect",
      kSecAttrAccount as String: "hosts",
    ]
    let values = [kSecValueData as String: data]
    let status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
    if status != errSecItemNotFound { return status }
    var item = query.merging(values) { _, updated in updated }
    item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(item as CFDictionary, nil)
  }
}

private final class RasqDeviceCalendar {
  private lazy var store = EKEventStore()

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard ["add", "update", "remove"].contains(call.method) else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let args = call.arguments as? [String: Any],
          let id = args["id"] as? String,
          id.range(of: "^[a-z0-9]{20}$", options: .regularExpression) != nil,
          let start = args["start"] as? NSNumber, let end = args["end"] as? NSNumber else {
      result(FlutterError(code: "calendar_unavailable", message: nil, details: nil))
      return
    }
    let eventStore = store
    let complete: (Bool, Error?) -> Void = { granted, _ in
      DispatchQueue.main.async {
        guard granted else {
          result(FlutterError(code: "calendar_permission", message: nil, details: nil))
          return
        }
        do {
          let marker = "RASQ plan: \(id)"
          let startDate = Date(timeIntervalSince1970: start.doubleValue / 1000)
          let endDate = Date(timeIntervalSince1970: end.doubleValue / 1000)
          func lookup() -> EKEvent? {
            let predicate = eventStore.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
            return eventStore.events(matching: predicate).first { $0.notes == marker }
          }
          let stored = (args["eventId"] as? String).flatMap(eventStore.event(withIdentifier:))
          if call.method == "remove" {
            if let event = stored?.notes == marker ? stored : lookup() {
              try eventStore.remove(event, span: .thisEvent, commit: true)
            }
            result(nil)
          } else if call.method == "update" {
            guard let event = stored, event.notes == marker, endDate > startDate else {
              result(FlutterError(code: "calendar_unavailable", message: nil, details: nil))
              return
            }
            event.title = args["title"] as? String
            event.startDate = startDate
            event.endDate = endDate
            try eventStore.save(event, span: .thisEvent, commit: true)
            result(event.eventIdentifier)
          } else if let existing = lookup() {
            result(existing.eventIdentifier)
          } else if let calendar = eventStore.defaultCalendarForNewEvents, calendar.allowsContentModifications {
            let event = EKEvent(eventStore: eventStore)
            event.calendar = calendar
            event.title = args["title"] as? String
            event.startDate = startDate
            event.endDate = endDate
            event.notes = marker
            event.url = (args["link"] as? String).flatMap { URL(string: $0) }
            try eventStore.save(event, span: .thisEvent, commit: true)
            result(event.eventIdentifier)
          } else {
            result(FlutterError(code: "calendar_unavailable", message: nil, details: nil))
          }
        } catch {
          result(FlutterError(code: "calendar_unavailable", message: nil, details: nil))
        }
      }
    }
    if #available(iOS 17.0, *) {
      if EKEventStore.authorizationStatus(for: .event) == .fullAccess { complete(true, nil) }
      else { store.requestFullAccessToEvents(completion: complete) }
    } else {
      if EKEventStore.authorizationStatus(for: .event) == .authorized { complete(true, nil) }
      else { store.requestAccess(to: .event, completion: complete) }
    }
  }
}

/// アプリの中のブラウザの「この画面を探す」(D-552): WKWebView の**いま見えている範囲**を JPEG で返す。
/// ページ全体の写しは、Dart がスクロールしながらこれを何度か呼んでつなぐ(`web_snapshot.dart`)。
/// 撮った画像はどこにも保存しない(Dart に返すだけ)。
final class WebSnapshotBridge {
  private let channel: FlutterMethodChannel

  init(registrar: FlutterPluginRegistrar) {
    channel = FlutterMethodChannel(name: "rasq/web_snapshot", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "captureVisible" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let args = call.arguments as? [String: Any]
      guard let id = (args?["id"] as? NSNumber)?.int64Value,
        let web = FWFWebViewFlutterWKWebViewExternalAPI.webView(
          forIdentifier: id, withPluginRegistrar: registrar),
        web.bounds.width > 0, web.bounds.height > 0
      else {
        result(nil)
        return
      }
      // 幅を最大 maxWidth 画素に縮める(長いページを何枚もつなぐので、メモリを抑える)。
      let maxWidth = CGFloat((args?["maxWidth"] as? NSNumber)?.doubleValue ?? 720)
      let scale = web.window?.screen.scale ?? UIScreen.main.scale
      let config = WKSnapshotConfiguration()
      config.snapshotWidth = NSNumber(value: Double(min(web.bounds.width, maxWidth / scale)))
      web.takeSnapshot(with: config) { image, error in
        if let data = image?.jpegData(compressionQuality: 0.88) {
          result(FlutterStandardTypedData(bytes: data))
        } else {
          result(
            FlutterError(code: "capture_failed", message: error?.localizedDescription, details: nil))
        }
      }
    }
  }
}

/// プラグインの Web カラムのログインの置き場 (D-635、`rasq/web_store`)。
/// iOS 17 / macOS 14 の `WKWebsiteDataStore(forIdentifier:)` で、置き場の名前ごとに別の Cookie / ストレージを持つ。
/// webview_flutter は置き場を選ぶ口を持たないので、Dart が WebView を作る**直前**に `prepare` を呼び、次に作られる
/// WKWebView の構成にだけ置き場を差し込む(5 秒で切れる 1 回きりの予約)。`prepare` を呼ぶまで差し込みの仕組みは入れない
/// (アプリの中のブラウザなど、ほかの WebView はいつもの置き場のまま)。置き場はこの端末の中だけ。
enum RasqWebStore {
  /// 予約: 名前の置き場(UUID)か、使い捨て(埋め込み、D-638)。
  private static var pending: (id: UUID?, until: Date)?
  private static var swizzled = false

  static var supported: Bool {
    if #available(iOS 17.0, macOS 14.0, *) { return true }
    return false
  }

  /// 置き場の名前 → いつも同じ UUID(SHA-256 の先頭 16 バイトに UUID の版と変種の印)。
  static func uuid(for name: String) -> UUID {
    var d = [UInt8](SHA256.hash(data: Data("rasq.web.\(name)".utf8)))
    d[6] = (d[6] & 0x0F) | 0x50
    d[8] = (d[8] & 0x3F) | 0x80
    return UUID(uuid: (d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8], d[9], d[10], d[11], d[12], d[13], d[14], d[15]))
  }

  static func handle(_ method: String, _ arguments: Any?, _ result: @escaping (Any?) -> Void) -> Bool {
    let name = ((arguments as? [String: Any])?["id"] as? String) ?? ""
    switch method {
    case "supported":
      result(supported)
    case "prepare":
      result(!name.isEmpty && prepare(name))
    case "remove":
      remove(name) { result(nil) }
    default:
      return false
    }
    return true
  }

  static func prepare(_ name: String) -> Bool {
    // 使い捨て(Cookie もストレージも残さない)はどの版でも作れる。
    if name == "ephemeral" {
      installSwizzle()
      pending = (nil, Date().addingTimeInterval(5))
      return true
    }
    guard supported else { return false }
    installSwizzle()
    pending = (uuid(for: name), Date().addingTimeInterval(5))
    return true
  }

  /// 予約があれば、作られる WKWebView の構成に置き場を差し込む(1 回きり)。
  static func apply(to configuration: WKWebViewConfiguration) {
    guard let p = pending else { return }
    pending = nil
    guard p.until > Date() else { return }
    guard let id = p.id else {
      configuration.websiteDataStore = WKWebsiteDataStore.nonPersistent()
      return
    }
    if #available(iOS 17.0, macOS 14.0, *) {
      configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: id)
    }
  }

  static func remove(_ name: String, done: @escaping () -> Void) {
    guard !name.isEmpty else { return done() }
    if #available(iOS 17.0, macOS 14.0, *) {
      WKWebsiteDataStore.remove(forIdentifier: uuid(for: name)) { _ in done() }
    } else {
      done()
    }
  }

  private static func installSwizzle() {
    guard !swizzled else { return }
    swizzled = true
    guard
      let original = class_getInstanceMethod(WKWebView.self, #selector(WKWebView.init(frame:configuration:))),
      let replacement = class_getInstanceMethod(WKWebView.self, #selector(WKWebView.rasqStoreInit(frame:configuration:)))
    else { return }
    method_exchangeImplementations(original, replacement)
  }
}

extension WKWebView {
  /// `initWithFrame:configuration:` と入れ替える(init の族の名前にして、ARC の数え方を合わせる)。
  @objc(initRasqStoreWithFrame:configuration:)
  func rasqStoreInit(frame: CGRect, configuration: WKWebViewConfiguration) -> WKWebView {
    RasqWebStore.apply(to: configuration)
    return rasqStoreInit(frame: frame, configuration: configuration)
  }
}

/// 画像の文字を端末の中で読む (D-640、契約 v0.27 §2.16 `ocr.read`、`rasq/ocr`)。Apple Vision の `VNRecognizeTextRequest`。
/// 画像も文字もどこにも送らず、保存しない。答えの `rect` は画像の画素(左上が原点)。
enum RasqOcr {
  /// BCP 47 → Vision の言語。知らないものは捨てる。
  static func visionLanguages(_ langs: [String]) -> [String] {
    var out: [String] = []
    for l in langs {
      let v: String?
      switch l.lowercased() {
      case "ja", "ja-jp": v = "ja-JP"
      case "en", "en-us": v = "en-US"
      case "ko", "ko-kr": v = "ko-KR"
      case "zh", "zh-hans", "zh-cn": v = "zh-Hans"
      case "zh-hant", "zh-tw", "zh_hant": v = "zh-Hant"
      default: v = nil
      }
      if let v = v, !out.contains(v) { out.append(v) }
    }
    return out.isEmpty ? ["ja-JP", "en-US"] : out
  }

  /// 読む。`done(blocks, errorCode)` はメインスレッドで呼ぶ。
  static func read(_ data: Data, langs: [String], done: @escaping ([[String: Any]]?, String?) -> Void) {
    guard data.count <= 20 * 1024 * 1024, let src = CGImageSourceCreateWithData(data as CFData, nil),
      let image = CGImageSourceCreateImageAtIndex(src, 0, nil)
    else {
      return done(nil, "D01")
    }
    let w = CGFloat(image.width), h = CGFloat(image.height)
    let request = VNRecognizeTextRequest { req, _ in
      let obs = (req.results as? [VNRecognizedTextObservation]) ?? []
      let blocks: [[String: Any]] = obs.compactMap { o in
        guard let c = o.topCandidates(1).first else { return nil }
        let b = o.boundingBox
        return [
          "text": c.string, "confidence": Double(c.confidence),
          "rect": ["x": Double(b.minX * w), "y": Double((1 - b.maxY) * h), "width": Double(b.width * w), "height": Double(b.height * h)],
        ]
      }
      DispatchQueue.main.async { done(blocks, nil) }
    }
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = visionLanguages(langs)
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
      } catch {
        DispatchQueue.main.async { done(nil, "F00") }
      }
    }
  }
}

import UIKit
import UniformTypeIdentifiers

/// ほかのアプリからの共有 (D-698): 共有シートの「RASQ」。共有された文字と URL を `rasq://share#text=…` にして
/// RASQ を開き、アプリはその文字を入れたコンポーザーを開く(lib/app/share_in.dart)。
///
/// - 画像・動画は、まだ受けない(拡張とアプリのあいだでファイルを渡すには App Group が要る。Android は受ける)。
/// - 文字は # のあと(サーバーへ送られない部分)に入れ、長すぎる分は切る。
/// - 拡張から本体のアプリを開く公の API は無いので、応答のつながりの中の UIApplication に `openURL:options:completionHandler:` を
///   送る(コンパイル時の「拡張では使えない」を避けるため、セレクターで呼ぶ)。
final class ShareViewController: UIViewController {
  private static let maxLength = 8000

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    Task { await collectAndOpen() }
  }

  private func collectAndOpen() async {
    var parts: [String] = []
    let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
    for item in items {
      if let t = item.attributedContentText?.string.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty, !parts.contains(t) {
        parts.append(t)
      }
      for provider in item.attachments ?? [] {
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
           let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL,
           url.scheme == "https" || url.scheme == "http" {
          let s = url.absoluteString
          if !parts.contains(where: { $0.contains(s) }) { parts.append(s) }
        } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                  let t = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
          let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
          if !s.isEmpty && !parts.contains(s) { parts.append(s) }
        }
      }
    }
    var text = parts.joined(separator: "\n")
    if text.count > Self.maxLength { text = String(text.prefix(Self.maxLength)) }
    var c = URLComponents()
    c.scheme = "rasq"
    c.host = "share"
    c.percentEncodedFragment = "text=" + (text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
    if let url = c.url { openHostApp(url) }
    extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
  }

  private func openHostApp(_ url: URL) {
    let sel = NSSelectorFromString("openURL:options:completionHandler:")
    var responder: UIResponder? = self
    while let r = responder {
      if r is UIApplication, r.responds(to: sel), let imp = r.method(for: sel) {
        typealias Open = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
        unsafeBitCast(imp, to: Open.self)(r, sel, url as NSURL, NSDictionary(), nil)
        return
      }
      responder = r.next
    }
  }
}

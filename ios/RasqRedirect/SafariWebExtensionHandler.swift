import Foundation

/// RASQ オートリダイレクトの Safari 拡張 (D-606)。中身は Resources/(rasq-browser-extension の Safari 用の書き出し、
/// tool/safari_extension/sync.sh で取り直す)。拡張はアプリへ伝言を送らない(`browser.runtime.sendNativeMessage` を使わない)ので、
/// 受けたら空で返すだけ。
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        context.completeRequest(returningItems: [NSExtensionItem()], completionHandler: nil)
    }
}

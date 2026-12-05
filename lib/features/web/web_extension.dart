import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../app/providers.dart' show overlayManagerProvider;
import '../../app/rasq_links.dart';
import '../../app/rasq_open_link.dart' show openLinkHost;
import '../../app/router.dart';
import '../../l10n/l10n.dart';

/// **アプリの中の WebView でも RASQ の Safari 拡張を動かす** (D-800、`rasq/web_extension`)。
///
/// - iOS / iPadOS 18.4 以降: アプリに入っている Safari 拡張(`ios/RasqRedirect`)を WKWebExtension でそのまま読み、
///   アプリの中の WebView(Web カラム・埋め込み・登録・発見のブラウザ)を拡張の「タブ」にする(ネイティブは AppDelegate.swift の
///   `RasqWebExtensions`)。拡張が動けるサイトは、Safari と同じく RASQ でログイン中の SNS のサイトだけ。
/// - それより前の iOS・macOS・Android・Web では何もしない(できること・できないことは docs/WEB_EXTENSION_IN_APP_2026-12-05.md)。
/// - 拡張が RASQ へ飛ばす(`tabs.update` で `rasq://…`)と、ネイティブが [_channel] の `open` で知らせてくる → アプリの中の画面へ。
/// - ページ自身の `rasq://` のリンク(拡張の帯の「RASQ で開く」など。ページが作ったものと見分けられない)は、
///   [confirmWebPageAppLink] で**アプリの確かめの画面**を出してから開く(Safari が「RASQ で開きますか?」と聞くのと同じ)。
const _channel = MethodChannel('rasq/web_extension');

/// この端末で拡張を差し込めるか(iOS のときだけ聞きに行く。答えの細かいところはネイティブの `status`)。
bool get webExtensionPlatform => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// 作った WebView を拡張のタブとして名指しする(作ったすぐ後に 1 回。WebView が消えるとネイティブがタブを閉じる)。
Future<void> attachWebExtension(WebViewController controller) async {
  if (!webExtensionPlatform) return;
  final platform = controller.platform;
  if (platform is! WebKitWebViewController) return;
  try {
    await _channel.invokeMethod<bool>('attach', {'id': platform.webViewIdentifier});
  } on PlatformException catch (_) {
  } on MissingPluginException catch (_) {}
}

/// ネイティブの様子(確かめ用): `{available, loaded, error, tabs, hosts}`。iOS 以外は null。
Future<Map<String, Object?>?> webExtensionStatus() async {
  if (!webExtensionPlatform) return null;
  try {
    return (await _channel.invokeMethod<Map<Object?, Object?>>('status'))?.cast<String, Object?>();
  } on MissingPluginException catch (_) {
    return null;
  }
}

/// WebView から来た `rasq://` のうち、アプリの中で開いてよいもの → 場所。
/// 拡張が作るのは RASQ アカウント(`rasq://account/<handle>`)と共有リンク(`rasq://open#…`)だけなので、ほかの host
/// (連携の戻り・共有の受け取り・RAi への文字・チャイルドセーフなど)は WebView からは開かない。
String? webViewAppLinkLocation(Uri url) {
  if (!url.isScheme(rasqLinkScheme) || !const {accountLinkHost, openLinkHost}.contains(url.host)) return null;
  final location = rasqDeepLinkLocation(url);
  return location == null || location == Routes.home ? null : location;
}

/// 拡張からの `open`(拡張が決めた行き先。ページは触れない)を受ける。アプリの起動時に 1 回 watch する。
final webExtensionOpenListenerProvider = Provider<void>((ref) {
  if (!webExtensionPlatform) return;
  _channel.setMethodCallHandler((call) async {
    if (call.method != 'open') return null;
    final url = Uri.tryParse('${(call.arguments as Map?)?['url'] ?? ''}');
    final location = url == null ? null : webViewAppLinkLocation(url);
    if (location != null) unawaited(ref.read(routerProvider).push(location));
    return null;
  });
  ref.onDispose(() => _channel.setMethodCallHandler(null));
});

/// ページの中のリンクが `rasq://…` へ移ろうとした: 開いてよい形なら、アプリの確かめの画面を出し、「開く」でアプリの中の画面へ。
/// WebView の移動そのものはいつも止める(呼び出し元は [NavigationDecision.prevent] を返す)。開いたら true。
Future<bool> confirmWebPageAppLink(ProviderContainer container, Uri url) async {
  final location = webViewAppLinkLocation(url);
  if (location == null) return false;
  final OverlayManager overlay = container.read(overlayManagerProvider);
  final ok = await overlay.showAlert(
    id: 'web.appLink.confirm',
    title: appL10n.webAppLinkConfirmTitle,
    message: appL10n.webAppLinkConfirmMessage('$url'),
    confirmText: appL10n.webAppLinkConfirmOpen,
    cancelText: appL10n.webAppLinkConfirmCancel,
  );
  if (!ok) return false;
  unawaited(container.read(routerProvider).push(location));
  return true;
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plugin_runtime/plugin_runtime.dart' show webUrlPermitted;
import 'package:webview_flutter/webview_flutter.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart' show RasqPageHeader;
import '../../shell/third_column.dart' show PaneScope, thirdColumnProvider;
import '../onboarding/server_signup.dart' show inAppSignupWebViewSupported;
import 'web_login_store.dart';

/// プラグインが開く **Web カラム** (D-634、契約 v0.27 rasq-sdk-sample docs/slots.md §2.15)。
///
/// - 決まった URL(X の Web Intent など)を開く。幅の広い画面は第3カラム、狭い画面は全画面([openWebColumn])。
/// - ページはユーザーのログインのまま開く(置き場は [WebLoginStore]、D-635)。**プラグインはページの中身にも URL にも触れない**。
///   プラグインへ届くのは [WebColumnSession.onEvent] の `loaded`(宣言したドメインのページを読み終わった)/
///   `left`(宣言の外へ移った)/ `closed`(利用者が閉じた)だけ。
/// - ヘッダーに今のドメインと鍵の印、その下に帯「〇〇(プラグイン名)が開いたページ」とログインの置き場。宣言の外では帯の色と文が変わる。
/// - 移るのは https(と about:)だけ。ほかのスキーム(アプリを開くリンクなど)は止める。

/// 1 つの Web カラム(プラグインごとに 1 つ)。画面がカラムを移っても、これは残る(WebView もこれが持つ)。
class WebColumnSession extends ChangeNotifier {
  WebColumnSession({required this.pluginId, required this.pluginName, required this.surface, required this.hosts, required this.initialUrl, required this.store, this.title, this.onEvent});

  final String pluginId;
  final String pluginName;
  final String surface;

  /// マニフェストの `web.hosts`(実効のもの)。
  final Set<String> hosts;
  final Uri initialUrl;
  final WebLoginStore store;

  /// プラグインが添えた短い説明(帯に出す)。
  final String? title;

  /// プラグインへの知らせ(`web.event` の type)。
  void Function(String type)? onEvent;

  Uri? _current;
  Uri? get currentUrl => _current;

  /// 今のページが宣言のドメインか(読み始めは宣言の内側)。
  bool _inside = true;
  bool get inside => _inside;

  /// 置き場を実際に分けられたか(分けられない端末ではアプリ全体の置き場)。null = まだ作っていない。
  bool? _isolated;
  bool? get isolated => _isolated;

  WebViewController? _controller;
  Future<WebViewController>? _creating;
  bool _closed = false;
  bool get closed => _closed;

  /// 閉じてほしい(プラグインの `web.close`、差し替え)。画面が見て自分を閉じる。
  bool _closeRequested = false;
  bool get closeRequested => _closeRequested;

  int _attached = 0;
  Timer? _detachTimer;

  /// WebView を作る(初めの 1 回)。作る直前にログインの置き場を用意する。
  Future<WebViewController> controller(WebLoginStoreBackend backend, {WebViewController Function()? create}) => _creating ??= () async {
        final isolated = await backend.prepare(store);
        _isolated = store.isApp || isolated;
        final c = (create ?? WebViewController.new)();
        await c.setJavaScriptMode(JavaScriptMode.unrestricted);
        await c.setNavigationDelegate(NavigationDelegate(
          onNavigationRequest: (r) => webColumnNavigationAllowed(r.url) ? NavigationDecision.navigate : NavigationDecision.prevent,
          onPageFinished: (url) => pageFinished(Uri.tryParse(url)),
        ));
        await c.loadRequest(initialUrl);
        _controller = c;
        notifyListeners();
        return c;
      }();

  /// 読み終わったページ。宣言の内か外かを決めて、変わったときだけ知らせる。
  @visibleForTesting
  void pageFinished(Uri? url) {
    if (url == null || url.scheme == 'about') return;
    _current = url;
    final inside = webUrlPermitted('$url', hosts) != null;
    final was = _inside;
    _inside = inside;
    notifyListeners();
    if (inside) {
      onEvent?.call('loaded');
    } else if (was) {
      onEvent?.call('left');
    }
  }

  /// プラグインの `web.navigate`(URL はランタイムで確かめ済み。ここでも確かめる)。
  Future<void> navigate(Uri url) async {
    if (_closed || webUrlPermitted('$url', hosts) == null) return;
    await _controller?.loadRequest(url);
  }

  /// プラグインの `web.close` / 差し替え。知らせは出さない(閉じたのはプラグイン)。
  void requestClose() {
    if (_closed) return;
    _closeRequested = true;
    _finish(notify: false);
    notifyListeners();
  }

  /// 画面が付いた / 外れた。外れたまま少し待っても付き直さなければ、利用者が閉じた(カラムを移るときは付き直す)。
  void attach() {
    _attached++;
    _detachTimer?.cancel();
  }

  void detach() {
    _attached = (_attached - 1).clamp(0, 1 << 20);
    if (_attached > 0 || _closed) return;
    _detachTimer?.cancel();
    _detachTimer = Timer(const Duration(milliseconds: 600), () {
      if (_attached == 0) _finish(notify: true);
    });
  }

  void _finish({required bool notify}) {
    if (_closed) return;
    _closed = true;
    _detachTimer?.cancel();
    if (notify) onEvent?.call('closed');
  }

  @override
  void dispose() {
    _detachTimer?.cancel();
    super.dispose();
  }
}

/// Web カラムの中で移ってよいか: https と about: だけ。
bool webColumnNavigationAllowed(String url) {
  final u = Uri.tryParse(url);
  return u != null && (u.isScheme('https') || u.isScheme('about'));
}

/// Web カラムを開く(呼び出し元の context で。幅の広い画面のタブの中は第3カラム、ほかは全画面)。
typedef WebColumnOpener = void Function(WebColumnSession session);

/// この端末でアプリの中に WebView を出せるか(テストは偽にして、WebView を作らずに画面と帯だけ見る)。
final webColumnWebViewSupportedProvider = Provider<bool>((ref) => inAppSignupWebViewSupported);

/// Web カラムの画面。
class WebColumnScreen extends ConsumerStatefulWidget {
  const WebColumnScreen({super.key, required this.session});
  final WebColumnSession session;

  @override
  ConsumerState<WebColumnScreen> createState() => _WebColumnScreenState();
}

class _WebColumnScreenState extends ConsumerState<WebColumnScreen> {
  WebColumnSession get s => widget.session;
  WebViewController? _c;

  @override
  void initState() {
    super.initState();
    s.attach();
    s.addListener(_changed);
    if (ref.read(webColumnWebViewSupportedProvider)) {
      s.controller(ref.read(webLoginStoreBackendProvider)).then((c) {
        if (mounted) setState(() => _c = c);
      });
    }
  }

  void _changed() {
    if (!mounted) return;
    if (s.closeRequested) {
      _closeSelf();
      return;
    }
    setState(() {});
  }

  void _closeSelf() {
    final pane = PaneScope.maybeOf(context)?.entry;
    if (pane != null) {
      ref.read(thirdColumnProvider.notifier).close(pane.id);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    s.removeListener(_changed);
    s.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final host = s.currentUrl?.host ?? s.initialUrl.host;
    final store = switch ((s.store.scope, s.isolated)) {
      (WebLoginScope.app, _) => l.webColumnLoginApp,
      (_, false) => l.webColumnLoginNotIsolated,
      (WebLoginScope.account, _) => l.webColumnLoginAccount,
      (WebLoginScope.plugin, _) => l.webColumnLoginPlugin,
    };
    final band = s.inside ? l.webColumnBandOpenedBy(s.pluginName) : l.webColumnBandOutside(s.pluginName);
    return Scaffold(
      appBar: RasqPageHeader(
        title: host,
        showMore: false,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(40),
          child: Container(
            key: const ValueKey('webColumn.band'),
            width: double.infinity,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            color: s.inside ? scheme.secondaryContainer : scheme.errorContainer,
            child: Row(children: [
              Icon(s.inside ? Icons.lock_outline : Icons.warning_amber_rounded, size: 16, color: s.inside ? scheme.onSecondaryContainer : scheme.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text('$band · $store', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: s.inside ? scheme.onSecondaryContainer : scheme.onErrorContainer)),
              ),
            ]),
          ),
        ),
      ),
      body: !ref.watch(webColumnWebViewSupportedProvider)
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l.webColumnUnsupported, textAlign: TextAlign.center)))
          : _c == null
              ? const Center(child: CircularProgressIndicator())
              : WebViewWidget(key: ValueKey('webColumn.${s.surface}'), controller: _c!),
    );
  }
}

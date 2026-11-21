import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plugin_runtime/plugin_runtime.dart' show webUrlPermitted;
import 'package:webview_flutter/webview_flutter.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart' show RasqPageHeader;
import '../../shell/third_column.dart' show PaneScope, thirdColumnProvider;
import '../onboarding/server_signup.dart' show inAppSignupWebViewSupported;
import '../onboarding/sns_discover_screen.dart' show webJsString;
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
  WebColumnSession({required this.pluginId, required this.pluginName, required this.surface, required this.hosts, required this.initialUrl, required this.store, this.title, this.onEvent, this.readText, this.runFill});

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

  /// 読む口 (D-641): 今の頼み(帯に出す)。null = 頼まれていない。
  ({String pluginName, String prompt})? _pendingRead;
  ({String pluginName, String prompt})? get pendingRead => _pendingRead;
  Completer<String?>? _readAnswer;

  /// 「このページでは聞かない」にしたドメイン。
  final Set<String> _neverAskHosts = {};

  /// 画面の文字を読む(テストは差し替える)。ページの文字(`innerText`)だけで、入力欄の値・パスワード欄・hidden は入らない。20,000 字まで。
  final Future<String> Function()? readText;
  static const _readScript = "(function(){var t=(document.body&&document.body.innerText)||'';return t.slice(0,20000);})()";

  /// プラグインの `web.read`: 帯を出して利用者に聞く。許されたら文字、断られた / 宣言の外 / 聞かないにしたページなら null。
  /// 前の頼みが残っていれば、それは断ったことにする。
  Future<String?> requestRead(String pluginName, String prompt) {
    final host = (_current ?? initialUrl).host;
    if (_closed || !_inside || _neverAskHosts.contains(host)) return Future.value(null);
    _readAnswer?.complete(null);
    final c = Completer<String?>();
    _readAnswer = c;
    _pendingRead = (pluginName: pluginName, prompt: prompt.runes.length > 160 ? String.fromCharCodes(prompt.runes.take(160)) : prompt);
    notifyListeners();
    return c.future;
  }

  /// 帯の答え。[allow] = 読ませる、[never] = このページ(ドメイン)では聞かない(断る)。
  Future<void> answerRead({required bool allow, bool never = false}) async {
    final c = _readAnswer;
    _readAnswer = null;
    _pendingRead = null;
    if (never) _neverAskHosts.add((_current ?? initialUrl).host);
    notifyListeners();
    if (c == null) return;
    if (!allow || !_inside) return c.complete(null);
    try {
      final reader = readText ?? () async => webJsString(await _controller!.runJavaScriptReturningResult(_readScript));
      final t = await reader();
      c.complete(t.length > 20000 ? t.substring(0, 20000) : t);
    } catch (_) {
      c.complete(null);
    }
  }

  /// 書き込みの知らせ(帯に出す。数秒で消える)。
  ({String pluginName, int count})? _fillNotice;
  ({String pluginName, int count})? get fillNotice => _fillNotice;
  Timer? _fillNoticeTimer;

  /// 値を入れるスクリプト(テストは差し替える)。戻り = 入った数。
  final Future<int> Function(List<({String selector, String value})> fields)? runFill;

  /// 決まったスクリプト: input / textarea / contenteditable に値を入れ、input / change を出し、一瞬光らせるだけ。
  /// type=password / hidden / file、autocomplete が cc-* / one-time-code / current-password / new-password、form は断る。送信・クリックはしない。
  /// (macOS の WKWebView で、書き込む欄と断る欄を確かめた。)
  static const fillScript = r'''(function(fields){var n=0;var badType=/^(password|hidden|file)$/i;var badAc=/(^|\s)(cc-[a-z-]+|one-time-code|current-password|new-password)(\s|$)/i;fields.forEach(function(f){var el=null;try{el=document.querySelector(f.selector);}catch(e){return;}if(!el||el.tagName==='FORM'||el.closest('form[data-rasq-never]'))return;if(badAc.test(el.getAttribute('autocomplete')||''))return;if(el.tagName==='INPUT'){if(badType.test(el.type||''))return;Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set.call(el,f.value);}else if(el.tagName==='TEXTAREA'){Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype,'value').set.call(el,f.value);}else if(el.isContentEditable){el.focus();var r=document.createRange();r.selectNodeContents(el);var s=window.getSelection();s.removeAllRanges();s.addRange(r);if(!document.execCommand('insertText',false,f.value)){el.textContent=f.value;}}else return;el.dispatchEvent(new Event('input',{bubbles:true}));el.dispatchEvent(new Event('change',{bubbles:true}));var o=el.style.outline;el.style.outline='3px solid #7c4dff';setTimeout(function(){el.style.outline=o;},900);n++;});return n;})''';

  /// プラグインの `web.fill` (D-642): 今のページが [fillHosts] のドメインなら値を入れて、入った数。外 / 閉じた / 失敗は null。
  Future<int?> fill(String pluginName, Set<String> fillHosts, List<({String selector, String value})> fields) async {
    final here = _current ?? initialUrl;
    if (_closed || webUrlPermitted('$here', fillHosts) == null) return null;
    int n;
    try {
      n = runFill != null
          ? await runFill!(fields)
          : int.tryParse(webJsString(await _controller!.runJavaScriptReturningResult('($fillScript)(${jsonEncode([for (final f in fields) {'selector': f.selector, 'value': f.value}])})'))) ?? 0;
    } catch (_) {
      return null;
    }
    _fillNotice = n > 0 ? (pluginName: pluginName, count: n) : null;
    _fillNoticeTimer?.cancel();
    if (n > 0) {
      _fillNoticeTimer = Timer(const Duration(seconds: 4), () {
        _fillNotice = null;
        notifyListeners();
      });
    }
    notifyListeners();
    return n;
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
    _readAnswer?.complete(null);
    _readAnswer = null;
    _pendingRead = null;
    _detachTimer?.cancel();
    if (notify) onEvent?.call('closed');
  }

  @override
  void dispose() {
    _detachTimer?.cancel();
    _fillNoticeTimer?.cancel();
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
    final fill = s.fillNotice;
    final band = fill != null
        ? l.webFillDone(fill.pluginName, fill.count)
        : s.inside
            ? l.webColumnBandOpenedBy(s.pluginName)
            : l.webColumnBandOutside(s.pluginName);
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
      body: Column(children: [
        Expanded(
          child: !ref.watch(webColumnWebViewSupportedProvider)
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l.webColumnUnsupported, textAlign: TextAlign.center)))
              : _c == null
                  ? const Center(child: CircularProgressIndicator())
                  : WebViewWidget(key: ValueKey('webColumn.${s.surface}'), controller: _c!),
        ),
        if (s.pendingRead case final r?) _ReadBar(pluginName: r.pluginName, prompt: r.prompt, onAnswer: (allow, never) => s.answerRead(allow: allow, never: never)),
      ]),
    );
  }
}

/// 読む口の帯 (D-641): 「〇〇 がこの画面の文字を読みたがっています: 『理由』」と [読ませる] [断る] [このページでは聞かない]。
class _ReadBar extends StatelessWidget {
  const _ReadBar({required this.pluginName, required this.prompt, required this.onAnswer});
  final String pluginName;
  final String prompt;
  final void Function(bool allow, bool never) onAnswer;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: const ValueKey('webColumn.readBar'),
      color: scheme.tertiaryContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(l.webReadAsk(pluginName, prompt), style: TextStyle(color: scheme.onTertiaryContainer)),
            const SizedBox(height: 4),
            Text(l.webReadNote, style: TextStyle(fontSize: 12, color: scheme.onTertiaryContainer)),
            Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
              TextButton(key: const ValueKey('webColumn.read.never'), onPressed: () => onAnswer(false, true), child: Text(l.webReadNeverHere)),
              TextButton(key: const ValueKey('webColumn.read.deny'), onPressed: () => onAnswer(false, false), child: Text(l.webReadDeny)),
              FilledButton(key: const ValueKey('webColumn.read.allow'), onPressed: () => onAnswer(true, false), child: Text(l.webReadAllow)),
            ]),
          ]),
        ),
      ),
    );
  }
}

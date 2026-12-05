import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show RasqHostFns;
import 'package:rasq_design/rasq_design.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../l10n/l10n.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../plugins/slot_plugins.dart';
import '../settings/settings_dsl.dart';
import 'web_column.dart' show webColumnWebViewSupportedProvider;
import 'web_extension.dart' show attachWebExtension;
import 'web_login_store.dart';

/// **埋め込み** (D-637〜D-639、契約 v0.27 rasq-sdk-sample docs/slots.md §2.15、docs/PLUGIN_WEB_2026-11-21.md §4.3)。
///
/// - 投稿の本文の URL が埋め込みの宣言(プラグインの `embeds`、または同梱の公式の宣言 [officialEmbedDecls])の `match` に合えば、
///   本文の下に**埋め込みのカード**を出す。取りに行くのも描くのもホスト(プラグインは表示のたびに呼ばれない)。
/// - oEmbed は**端末から直接**取る(答えは端末のメモリに 1 日)。
/// - まず**動かないカード**(サービス名・投稿者・本文の文字)。**スレッドページ**、または TL で**スクロールが止まって**画面に
///   入っているとき(0.4 秒)に、**動く埋め込み**(WebView)に変わる。押してもすぐ変わる。同時に動かすのは 2 つまで(古いものからカードに戻す)。
/// - 動く埋め込みの枠: Cookie を持たない使い捨ての置き場(iOS / macOS = `rasq/web_store` の `ephemeral`)、元は RASQ が決めた空の場所
///   `https://embed.rasq.invalid/`、読んでよいのは `frameHosts` だけ(Content-Security-Policy で縛る。`html` の `<script>` も
///   そのホストのものだけ残す)。枠の中のリンクは外のブラウザで開く。高さはホストが入れた 1 本のチャンネルで数字だけ受ける(120〜900)。
/// - 見守り中の端末はカードだけ(動かさない)。CW の投稿は本文と一緒に CW の中に入る。
/// - **明暗** (D-696): テーマが当たった背景の明るさで `light` / `dark` を決め、埋め込みに渡す(文書の `color-scheme`・
///   `<html data-rasq-color-scheme>`・X の `data-theme`・Bluesky の `data-bluesky-embed-color-mode`、宣言の `themeParam` があれば
///   oEmbed のその引数)。テーマが変わると、動いている埋め込みはその明暗で描き直す。測った高さは URL と明暗ごとに覚えておき、
///   もう一度動かすときはその高さから始める(枠が跳ねない)。

/// 1 種類の埋め込み(oEmbed の口 1 つ)。
@immutable
class EmbedDecl {
  const EmbedDecl({required this.match, required this.oembed, this.params = const {}, required this.frameHosts, this.label, this.source = 'official', this.themeParam});
  final List<String> match;
  final Uri oembed;
  final Map<String, String> params;
  final Set<String> frameHosts;
  final String? label;

  /// 明暗を渡す oEmbed の引数の名前 (D-696)。値は `light` / `dark`(X なら `theme`)。無ければ文書の印だけ。
  final String? themeParam;

  /// どこからの宣言か(`official` = 同梱、ほかはプラグインの id)。
  final String source;

  static EmbedDecl? fromJson(Object? j, {required String source}) {
    if (j is! Map) return null;
    final oembed = Uri.tryParse('${j['oembed'] ?? ''}');
    final match = [for (final m in (j['match'] as List? ?? const [])) if (m is String && m.startsWith('https://')) m];
    final hosts = {for (final h in (j['frameHosts'] as List? ?? const [])) if (h is String && h.isNotEmpty && h != '*') h.toLowerCase()};
    if (oembed == null || !oembed.isScheme('https') || oembed.hasQuery || match.isEmpty || hosts.isEmpty) return null;
    return EmbedDecl(
      match: match,
      oembed: oembed,
      params: {for (final e in ((j['params'] as Map?) ?? const {}).entries) if (e.value is String && e.key != 'url' && e.key != 'format') '${e.key}': e.value as String},
      frameHosts: hosts,
      label: j['label'] as String?,
      source: source,
      themeParam: j['themeParam'] is String && !const {'', 'url', 'format'}.contains(j['themeParam']) ? j['themeParam'] as String : null,
    );
  }

  /// [url] がこの宣言のどれかの `match` に合うか。
  bool matches(Uri url) => match.any((m) => embedPatternMatches(m, url));
}

/// `https://<ホスト>/<パス>` の形と URL を比べる(クエリと # は比べない)。`*` は `/` をまたがない 1 区切り、ホストの頭の `*.` はサブドメイン。
bool embedPatternMatches(String pattern, Uri url) {
  if (!url.isScheme('https') || !pattern.startsWith('https://')) return false;
  final rest = pattern.substring('https://'.length);
  final slash = rest.indexOf('/');
  final host = (slash < 0 ? rest : rest.substring(0, slash)).toLowerCase();
  final path = slash < 0 ? '/' : rest.substring(slash);
  final h = url.host.toLowerCase();
  final hostOk = host.startsWith('*.') ? (h.length > host.length - 1 && h.endsWith(host.substring(1))) : h == host;
  if (!hostOk) return false;
  final want = [for (final s in path.split('/')) if (s.isNotEmpty) s];
  final got = [for (final s in url.path.split('/')) if (s.isNotEmpty) s];
  if (want.length != got.length) return false;
  for (var i = 0; i < want.length; i++) {
    if (want[i] != '*' && want[i] != got[i]) return false;
  }
  return true;
}

/// 同梱の公式の宣言(X・YouTube・Bluesky)。設定「埋め込み」でオフにできる。Mastodon はサーバーごとに口が違うので、まだ入れていない。
final officialEmbedDecls = <EmbedDecl>[
  EmbedDecl(
    match: const ['https://x.com/*/status/*', 'https://twitter.com/*/status/*', 'https://mobile.twitter.com/*/status/*'],
    oembed: Uri.parse('https://publish.twitter.com/oembed'),
    params: const {'omit_script': '1', 'dnt': 'true', 'hide_thread': 'true'},
    themeParam: 'theme',
    frameHosts: const {'platform.twitter.com', 'syndication.twitter.com', 'cdn.syndication.twimg.com', 'pbs.twimg.com', 'abs.twimg.com', 'video.twimg.com'},
    label: 'X',
  ),
  EmbedDecl(
    match: const ['https://www.youtube.com/watch', 'https://youtu.be/*', 'https://www.youtube.com/shorts/*'],
    oembed: Uri.parse('https://www.youtube.com/oembed'),
    frameHosts: const {'www.youtube.com', 'www.youtube-nocookie.com', 'i.ytimg.com', 'www.google.com'},
    label: 'YouTube',
  ),
  EmbedDecl(
    match: const ['https://bsky.app/profile/*/post/*'],
    oembed: Uri.parse('https://embed.bsky.app/oembed'),
    frameHosts: const {'embed.bsky.app', 'cdn.bsky.app', 'video.bsky.app'},
    label: 'Bluesky',
  ),
];

/// 設定(`plugins.web` の `officialEmbeds`、既定 = オン)。
const embedsOfficialKey = 'officialEmbeds';

/// 使える埋め込みの宣言: 同梱(設定でオンなら)+ 動いているプラグインの `embeds`(権限 `web.embed`、制限モードは読まない)。
final embedDeclsProvider = Provider<List<EmbedDecl>>((ref) {
  final settings = ref.watch(settingsAreaProvider(webLoginSettingsArea)).value ?? const <String, Object?>{};
  ref.watch(slotPluginsProvider);
  final gate = ref.watch(childGateProvider);
  return [
    if (settings[embedsOfficialKey] != false) ...officialEmbedDecls,
    for (final p in ref.read(slotPluginsProvider.notifier).active())
      // 制限モード (D-308) は Web の口を閉じるので、埋め込みの宣言も読まない。
      if (p.manifest.embeds.isNotEmpty && !p.capabilities.blockedHostFns.contains(RasqHostFns.webOpen) && gate.pluginAllowed(p.id, 'embeds', text: p.examplePieces)) ...p.manifest.embeds,
  ];
});

final _urlInBody = RegExp(r'''https://[^\s<>"'）」』】]+''');

/// 本文の中で最初に宣言に合う URL と、その宣言。
({EmbedDecl decl, Uri url})? embedLinkIn(String body, List<EmbedDecl> decls) {
  if (decls.isEmpty) return null;
  for (final m in _urlInBody.allMatches(body)) {
    final u = Uri.tryParse(m.group(0)!.replaceFirst(RegExp(r'[.,!?。、]+$'), ''));
    if (u == null) continue;
    for (final d in decls) {
      if (d.matches(u)) return (decl: d, url: u);
    }
  }
  return null;
}

/// oEmbed の答え(使うところだけ)。
@immutable
class OEmbed {
  const OEmbed({required this.html, this.authorName, this.providerName, this.title, this.height, this.text = ''});
  final String html;
  final String? authorName;
  final String? providerName;
  final String? title;
  final double? height;

  /// `html` から取り出した文字(動かないカードに出す)。
  final String text;

  static OEmbed? fromJson(Object? j) {
    if (j is! Map || j['html'] is! String) return null;
    final html = j['html'] as String;
    return OEmbed(
      html: html,
      authorName: j['author_name'] as String?,
      providerName: j['provider_name'] as String?,
      title: j['title'] as String?,
      height: (j['height'] as num?)?.toDouble(),
      text: embedHtmlText(html),
    );
  }
}

/// `html` の文字だけ(タグを外し、よく出る文字参照を戻す。script / style の中身は捨てる)。
String embedHtmlText(String html) {
  var s = html.replaceAll(RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ');
  s = s.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n').replaceAll(RegExp(r'</p>', caseSensitive: false), '\n');
  s = s.replaceAll(RegExp(r'<[^>]+>'), '');
  s = s.replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&#39;', "'").replaceAll('&nbsp;', ' ');
  return s.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).join('\n');
}

/// 埋め込みの明暗 (D-696): テーマが当たった背景([background])の明るさから。
Brightness embedBrightnessFor(Color background) => ThemeData.estimateBrightnessForColor(background);

/// 動く埋め込みの文書: CSP で `frameHosts` だけに縛り、`<script>` は `frameHosts` の `src` のものだけ残し、高さを知らせる 1 本を足す。
/// [brightness] は背景の明暗 (D-696): 文書の `color-scheme` と、X / Bluesky の明暗の印に。
String embedDocument(OEmbed o, EmbedDecl d, {Brightness brightness = Brightness.light}) {
  final scheme = brightness == Brightness.dark ? 'dark' : 'light';
  final hosts = [for (final h in d.frameHosts) 'https://$h'].join(' ');
  final kept = o.html.replaceAllMapped(RegExp(r'<script\b[^>]*>[\s\S]*?</script>', caseSensitive: false), (m) {
    final src = RegExp(r'''src\s*=\s*["']([^"']+)["']''', caseSensitive: false).firstMatch(m.group(0)!)?.group(1);
    final u = src == null ? null : Uri.tryParse(src);
    return u != null && u.isScheme('https') && d.frameHosts.contains(u.host.toLowerCase()) ? '<script async src="${const HtmlEscape(HtmlEscapeMode.attribute).convert('$u')}"></script>' : '';
  }).replaceAllMapped(RegExp(r'<blockquote\b([^>]*)>', caseSensitive: false), (m) {
    // 明暗の印 (D-696): X は data-theme、Bluesky は data-bluesky-embed-color-mode。答えに印があれば、こちらの明暗で上書きする。
    var attrs = m.group(1)!;
    final cls = RegExp(r'''class\s*=\s*["']([^"']*)["']''', caseSensitive: false).firstMatch(attrs)?.group(1) ?? '';
    String put(String a, String name) => '${a.replaceAll(RegExp('\\s$name\\s*=\\s*("[^"]*"|\'[^\']*\'|\\S+)', caseSensitive: false), '')} $name="$scheme"';
    if (cls.contains('twitter-tweet')) attrs = put(attrs, 'data-theme');
    if (cls.contains('bluesky-embed') || attrs.contains('data-bluesky-uri')) attrs = put(attrs, 'data-bluesky-embed-color-mode');
    return '<blockquote$attrs>';
  });
  // X は omit_script で答えを小さくしているので、描くためのスクリプトはこちらで足す(frameHosts にあるときだけ)。
  final xWidgets = d.frameHosts.contains('platform.twitter.com') && !kept.contains('widgets.js') ? '<script async src="https://platform.twitter.com/widgets.js"></script>' : '';
  return '''<!doctype html><html data-rasq-color-scheme="$scheme"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="$scheme">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src $hosts 'nonce-rasq'; style-src 'unsafe-inline' $hosts; img-src https: data:; media-src $hosts; frame-src $hosts; connect-src $hosts; font-src $hosts">
<style>:root{color-scheme:$scheme}html,body{margin:0;padding:0;background:transparent}</style></head><body>$kept$xWidgets
<script nonce="rasq">(function(){var last=0;function send(){var h=Math.ceil(document.documentElement.scrollHeight||document.body.scrollHeight||0);if(h&&h!==last&&window.RasqEmbedHeight){last=h;RasqEmbedHeight.postMessage(String(h));}}new ResizeObserver(send).observe(document.body);setInterval(send,800);send();})();</script>
</body></html>''';
}

/// oEmbed を取る(端末から直接。答えはメモリに 1 日)。テストは差し替える。
class OEmbedClient {
  OEmbedClient(this._http);
  final http.Client _http;
  final _cache = <String, ({OEmbed? value, DateTime at})>{};
  static const ttl = Duration(days: 1);

  Future<OEmbed?> fetch(EmbedDecl d, Uri url, {Brightness brightness = Brightness.light}) async {
    // 明暗を引数で渡す宣言 (D-696) は、明暗ごとに別の答え。
    final theme = d.themeParam == null ? null : (brightness == Brightness.dark ? 'dark' : 'light');
    final key = '${d.oembed}|$url|${theme ?? ''}';
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.at) < ttl) return hit.value;
    OEmbed? v;
    try {
      final res = await _http.get(d.oembed.replace(queryParameters: {...d.params, 'url': '$url', 'format': 'json', d.themeParam ?? '': ?theme})).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) v = OEmbed.fromJson(jsonDecode(utf8.decode(res.bodyBytes)));
    } catch (_) {
      v = null;
    }
    if (_cache.length > 200) _cache.remove(_cache.keys.first);
    _cache[key] = (value: v, at: DateTime.now());
    return v;
  }
}

final oembedClientProvider = Provider<OEmbedClient>((ref) => OEmbedClient(http.Client()));

/// 測った埋め込みの高さ (D-696): URL と明暗ごと。もう一度動かすときはこの高さから始める。
final embedHeightCache = <String, double>{};

String _heightKey(Uri url, Brightness b) => '$url|${b.name}';

/// 同時に動かす埋め込みの数を数える(古いものからカードに戻す)。
class EmbedLiveSlots extends ChangeNotifier {
  static const limit = 2;
  final List<Object> _live = [];
  bool isLive(Object who) => _live.contains(who);

  void acquire(Object who) {
    if (_live.contains(who)) return;
    _live.add(who);
    while (_live.length > limit) {
      _live.removeAt(0);
    }
    notifyListeners();
  }

  void release(Object who) {
    if (_live.remove(who)) notifyListeners();
  }
}

final embedLiveSlotsProvider = Provider<EmbedLiveSlots>((ref) {
  final s = EmbedLiveSlots();
  ref.onDispose(s.dispose);
  return s;
});

/// 本文の下の埋め込みのカード。[liveFromStart] = スレッドページの投稿(最初から動く)。
class EmbedCard extends ConsumerStatefulWidget {
  const EmbedCard({super.key, required this.decl, required this.url, this.liveFromStart = false});
  final EmbedDecl decl;
  final Uri url;
  final bool liveFromStart;

  @override
  ConsumerState<EmbedCard> createState() => _EmbedCardState();
}

class _EmbedCardState extends ConsumerState<EmbedCard> {
  OEmbed? _o;
  bool _loaded = false;
  Brightness? _brightness;
  Timer? _dwell;
  ValueListenable<bool>? _scrolling;
  final _token = Object();
  /// dispose では ref を使えないので、先に持っておく。
  late final EmbedLiveSlots _slots;

  @override
  void initState() {
    super.initState();
    _slots = ref.read(embedLiveSlotsProvider);
  }

  /// 明暗が決まった / 変わったら取り直す (D-696)。明暗を引数で渡さない宣言は、答えのキャッシュがそのまま使われる。
  void _load(Brightness b) {
    ref.read(oembedClientProvider).fetch(widget.decl, widget.url, brightness: b).then((o) {
      if (!mounted || _brightness != b) return;
      final first = !_loaded;
      setState(() {
        _o = o;
        _loaded = true;
      });
      if (first && widget.liveFromStart) _goLive();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final b = embedBrightnessFor(Theme.of(context).colorScheme.surface);
    if (b != _brightness) {
      _brightness = b;
      _load(b);
    }
    final s = Scrollable.maybeOf(context)?.position.isScrollingNotifier;
    if (s != _scrolling) {
      _scrolling?.removeListener(_onScroll);
      _scrolling = s;
      s?.addListener(_onScroll);
      _onScroll();
    }
  }

  /// スクロールが止まって 0.4 秒たったら動かす。
  void _onScroll() {
    _dwell?.cancel();
    if (widget.liveFromStart || _scrolling?.value == true) return;
    _dwell = Timer(const Duration(milliseconds: 400), () {
      if (mounted && _o != null) _goLive();
    });
  }

  bool get _mayLive => !ref.read(childGateProvider).supervised && ref.read(webColumnWebViewSupportedProvider) && _o != null;

  void _goLive() {
    if (_mayLive) ref.read(embedLiveSlotsProvider).acquire(_token);
  }

  @override
  void dispose() {
    _dwell?.cancel();
    _scrolling?.removeListener(_onScroll);
    _slots.release(_token);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: ref.watch(embedLiveSlotsProvider), builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final live = ref.read(embedLiveSlotsProvider).isLive(_token) && _o != null;
    final o = _o;
    final scheme = Theme.of(context).colorScheme;
    final provider = widget.decl.label ?? o?.providerName ?? widget.url.host;
    return Padding(
      padding: const EdgeInsets.only(top: RasqSpacing.sm),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(12)),
          child: live
              // 明暗が変わったら描き直す (D-696: キーに明暗を入れる)。
              ? _EmbedFrame(key: ValueKey('embed.live.${widget.url}.${_brightness!.name}'), decl: widget.decl, oembed: o!, url: widget.url, brightness: _brightness!, initialHeight: embedHeightCache[_heightKey(widget.url, _brightness!)] ?? o.height)
              : InkWell(
                  key: ValueKey('embed.card.${widget.url}'),
                  onTap: _loaded && o != null && _mayLive ? () => ref.read(embedLiveSlotsProvider).acquire(_token) : () => launchUrl(widget.url, mode: LaunchMode.externalApplication),
                  child: Padding(
                    padding: const EdgeInsets.all(RasqSpacing.md),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Icon(Icons.public, size: 14, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(child: Text([provider, ?o?.authorName].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
                      ]),
                      const SizedBox(height: 4),
                      Text(
                        !_loaded ? context.l10n.webEmbedLoading : (o == null ? '${widget.url}' : (o.text.isNotEmpty ? o.text : (o.title ?? '${widget.url}'))),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: RasqTypography.bodySmall,
                      ),
                    ]),
                  ),
                ),
        ),
      ),
    );
  }
}

/// 動く埋め込みの枠。Cookie を持たない置き場、CSP で `frameHosts` だけ、リンクは外のブラウザ、高さは数字だけ受ける。
class _EmbedFrame extends ConsumerStatefulWidget {
  const _EmbedFrame({super.key, required this.decl, required this.oembed, required this.url, required this.brightness, this.initialHeight});
  final EmbedDecl decl;
  final OEmbed oembed;
  final Uri url;
  final Brightness brightness;
  final double? initialHeight;

  @override
  ConsumerState<_EmbedFrame> createState() => _EmbedFrameState();
}

class _EmbedFrameState extends ConsumerState<_EmbedFrame> {
  static final _base = Uri.parse('https://embed.rasq.invalid/');
  WebViewController? _c;
  late double _height = (widget.initialHeight ?? 240).clamp(120, RasqSizes.inlineEmbedMaxHeight);

  @override
  void initState() {
    super.initState();
    _create();
  }

  Future<void> _create() async {
    await ref.read(webLoginStoreBackendProvider).prepare(WebLoginStore.ephemeral);
    final c = WebViewController();
    await c.setJavaScriptMode(JavaScriptMode.unrestricted);
    await c.addJavaScriptChannel('RasqEmbedHeight', onMessageReceived: (m) {
      final h = double.tryParse(m.message);
      if (h == null || !mounted) return;
      embedHeightCache[_heightKey(widget.url, widget.brightness)] = h;
      if (embedHeightCache.length > 300) embedHeightCache.remove(embedHeightCache.keys.first);
      setState(() => _height = h.clamp(120, RasqSizes.inlineEmbedMaxHeight));
    });
    await c.setNavigationDelegate(NavigationDelegate(onNavigationRequest: (r) {
      final u = Uri.tryParse(r.url);
      if (u == null || r.url == '$_base' || u.scheme == 'about') return NavigationDecision.navigate;
      // 枠の中のスクリプトが中で移るのは frameHosts だけ。押したリンクなど、それ以外は外のブラウザへ。
      if (u.isScheme('https') && widget.decl.frameHosts.contains(u.host.toLowerCase()) && !r.isMainFrame) return NavigationDecision.navigate;
      if (u.isScheme('https') || u.isScheme('http')) unawaited(launchUrl(u, mode: LaunchMode.externalApplication));
      return NavigationDecision.prevent;
    }));
    await c.loadHtmlString(embedDocument(widget.oembed, widget.decl, brightness: widget.brightness), baseUrl: '$_base');
    unawaited(attachWebExtension(c)); // D-800
    if (mounted) setState(() => _c = c);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return SizedBox(height: _height, child: c == null ? const Center(child: CircularProgressIndicator(strokeWidth: 2)) : WebViewWidget(controller: c));
  }
}

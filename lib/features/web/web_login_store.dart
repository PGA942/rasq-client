import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../session/session_providers.dart' show currentAccountProvider;
import '../../backend/rasq_account.dart' show orgateAccountProvider;
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../settings/settings_dsl.dart';

/// Web カラムのログイン(Cookie / ストレージ)の置き場 (D-635、docs/PLUGIN_WEB_2026-11-21.md §3.2 / §3.3)。
///
/// - 設定「Web ページのログイン」([webLoginSettingsArea]): 分け方 [WebLoginScope](既定 = RASQ アカウントごと)と **セーフモード**。
/// - **セーフモード**のとき・見守り中の端末・強い権限(`web.read` / `web.fill`)を持つプラグインは、設定に関係なく**プラグインごと**。
/// - 作りは「通知専用のアクセストークン」(D-239 / Central S-014)の延長: 根 = RASQ アカウントの置き場、配下 = プラグインごとの置き場で、
///   使えるのはそのプラグインの `web.hosts` のドメインだけ。根を消すと配下も消える。発行した置き場は一覧にして、1 つずつ消せる。
///   置き場は端末の中だけ(サーバーには何も作らない)。
/// - 実際に分けるのはネイティブ(`rasq/web_store`): iOS 17 / macOS 14 の `WKWebsiteDataStore(forIdentifier:)`、
///   Android の WebView の Profile。分けられない端末では**アプリ全体の 1 つ**に戻し、Web カラムの帯にそう出す。

/// 設定の領域。キー: `scope`(plugin / account / app)、`safeMode`(bool)、`stores`(発行した置き場の一覧)。
const webLoginSettingsArea = 'plugins.web';

/// 発行できる置き場の数(通知トークンの「有効 16 個まで」に揃えた)。
const webLoginStoreLimit = 16;

enum WebLoginScope {
  plugin,
  account,
  app;

  static WebLoginScope parse(Object? v) => WebLoginScope.values.firstWhere((s) => s.name == v, orElse: () => WebLoginScope.account);
}

/// 1 つの置き場。[id] はネイティブに渡す名前(`app` = アプリ全体の既定の置き場)。
@immutable
class WebLoginStore {
  const WebLoginStore({required this.id, required this.scope, this.pluginId, this.accountKey});
  static const app = WebLoginStore(id: 'app', scope: WebLoginScope.app);

  /// 埋め込み (D-638) の使い捨ての置き場(Cookie もストレージも残さない)。
  static const ephemeral = WebLoginStore(id: 'ephemeral', scope: WebLoginScope.plugin);

  final String id;
  final WebLoginScope scope;
  final String? pluginId;
  final String? accountKey;

  bool get isApp => id == app.id;

  Map<String, Object?> toJson() => {'id': id, 'scope': scope.name, 'pluginId': ?pluginId, 'accountKey': ?accountKey};

  @override
  bool operator ==(Object other) => other is WebLoginStore && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

/// 置き場を決める。[strong] = 強い権限(`web.read` / `web.fill`)を持つ。[safeMode] / [supervised] のどれかでプラグインごと。
/// [accountKey] = いまの RASQ アカウント(無ければ SNS のアカウント、それも無ければ `local`)。
WebLoginStore resolveWebLoginStore({required String pluginId, required String accountKey, required WebLoginScope scope, required bool safeMode, required bool supervised, required bool strong}) {
  final effective = (safeMode || supervised || strong) ? WebLoginScope.plugin : scope;
  return switch (effective) {
    WebLoginScope.app => WebLoginStore.app,
    WebLoginScope.account => WebLoginStore(id: 'acct:$accountKey', scope: effective, accountKey: accountKey),
    WebLoginScope.plugin => WebLoginStore(id: 'plugin:$accountKey:$pluginId', scope: effective, pluginId: pluginId, accountKey: accountKey),
  };
}

/// いまの設定・端末の状態で、[pluginId] の Web カラムが使う置き場。
WebLoginStore webLoginStoreFor(Ref ref, {required String pluginId, required bool strong}) {
  final m = ref.read(settingsAreaProvider(webLoginSettingsArea)).value ?? const <String, Object?>{};
  final rasq = ref.read(orgateAccountProvider).value;
  final accountKey = rasq != null ? 'rasq:${rasq.handle}' : (ref.read(currentAccountProvider)?.key ?? 'local');
  return resolveWebLoginStore(
    pluginId: pluginId,
    accountKey: accountKey,
    scope: WebLoginScope.parse(m['scope']),
    safeMode: m['safeMode'] == true,
    supervised: ref.read(childGateProvider).supervised,
    strong: strong,
  );
}

/// 発行した置き場の控え(一覧に出す。中身はネイティブにしか無い)。
@immutable
class IssuedWebLoginStore {
  const IssuedWebLoginStore({required this.store, this.hosts = const [], required this.lastUsed, this.pluginName});
  final WebLoginStore store;
  final List<String> hosts;
  final DateTime lastUsed;
  final String? pluginName;

  Map<String, Object?> toJson() => {...store.toJson(), 'hosts': hosts, 'lastUsed': lastUsed.toIso8601String(), 'pluginName': ?pluginName};

  static IssuedWebLoginStore? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    return IssuedWebLoginStore(
      store: WebLoginStore(id: j['id'] as String, scope: WebLoginScope.parse(j['scope']), pluginId: j['pluginId'] as String?, accountKey: j['accountKey'] as String?),
      hosts: [for (final h in (j['hosts'] as List? ?? const [])) if (h is String) h],
      lastUsed: DateTime.tryParse('${j['lastUsed']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
      pluginName: j['pluginName'] as String?,
    );
  }
}

/// 控えの一覧に [issued] を足す(同じ id は上書き)。[limit] を超えたら、最後に使った日が古いものから外す。
/// 戻り = (新しい一覧, 外したもの)。
(List<IssuedWebLoginStore>, List<IssuedWebLoginStore>) addIssuedWebLoginStore(List<IssuedWebLoginStore> list, IssuedWebLoginStore issued, {int limit = webLoginStoreLimit}) {
  final next = [for (final s in list) if (s.store != issued.store) s, issued]..sort((a, b) => b.lastUsed.compareTo(a.lastUsed));
  if (next.length <= limit) return (next, const []);
  return (next.sublist(0, limit), next.sublist(limit));
}

/// 根(アカウント)を消したときに一緒に消えるもの: そのアカウントの置き場と、その配下のプラグインごとの置き場。
List<IssuedWebLoginStore> webLoginStoresUnder(List<IssuedWebLoginStore> list, String accountKey) => [for (final s in list) if (s.store.accountKey == accountKey) s];

/// ネイティブの置き場(`rasq/web_store`)。テストは差し替える。
abstract interface class WebLoginStoreBackend {
  /// この端末で置き場を分けられるか。
  Future<bool> supported();

  /// 次に作る WebView を [store] の置き場にする(作る直前に呼ぶ)。分けられなければ false(アプリ全体の置き場で作る)。
  Future<bool> prepare(WebLoginStore store);

  /// 置き場を消す(ログインも消える)。
  Future<void> remove(WebLoginStore store);
}

class MethodChannelWebLoginStoreBackend implements WebLoginStoreBackend {
  const MethodChannelWebLoginStoreBackend();
  static const _channel = MethodChannel('rasq/web_store');

  @override
  Future<bool> supported() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('supported') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> prepare(WebLoginStore store) async {
    if (kIsWeb || store.isApp) return store.isApp;
    try {
      return await _channel.invokeMethod<bool>('prepare', {'id': store.id}) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> remove(WebLoginStore store) async {
    if (kIsWeb || store.isApp) return;
    try {
      await _channel.invokeMethod<void>('remove', {'id': store.id});
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}

final webLoginStoreBackendProvider = Provider<WebLoginStoreBackend>((ref) => const MethodChannelWebLoginStoreBackend());

/// 控えの一覧(設定の `stores`)を読む / 書く。
List<IssuedWebLoginStore> issuedWebLoginStores(Map<String, Object?> settings) => [
      for (final j in (settings['stores'] as List? ?? const []))
        ?IssuedWebLoginStore.fromJson(j),
    ];

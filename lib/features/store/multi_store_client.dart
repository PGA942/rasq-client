import 'dart:async';
import 'dart:typed_data';

import 'store_client.dart';
import 'store_models.dart';

/// **公式のストアと、公式でないストアをいくつも同時に** (D-963、ユーザー指定 2026-12-17「pluginstore-osp で各自で
/// プラグインを配信できるように & 同時に複数の URL 経由でプラグインを入れられるように」)。
///
/// - 一覧(ホーム / 検索)は公式の答えに、それぞれのストアの答えを足す(同じ id は公式 → 先に並べたストアの順で先のものだけ)。
///   公式でないストアがつながらない / 遅い(8 秒)ときは、そのストアのぶんを黙って落とす(公式の一覧は出す)。
/// - プラグインごとの口(詳細 / マニフェスト / 配布物 / レビュー…)は、**その id を最初に持っていたストア**へ。調べる順は公式が先
///   (公式にある id を、公式でないストアが同じ id で差し替えられない)。いちど決めた先は、このクライアントの間は覚える。
/// - ブックマーク・購入・ポイントは公式だけ(公式でないストアには RASQ アカウントのトークンを送らない、D-934)。
class MultiStoreClient implements StoreClient {
  MultiStoreClient(this.official, this.others, {this.timeout = const Duration(seconds: 8)});

  /// 公式(Central、または同梱)。
  final StoreClient official;

  /// 公式でないストア(起点 → クライアント、並べた順)。
  final Map<Uri, StoreClient> others;
  final Duration timeout;

  final _routes = <String, Uri?>{};

  /// [id] を出しているストアの起点。公式なら null(どこにも無くても null = 公式に聞く)。
  Future<Uri?> sourceOf(String id) async {
    if (_routes.containsKey(id)) return _routes[id];
    Uri? found;
    if (!await _has(official, id)) {
      for (final e in others.entries) {
        if (await _has(e.value, id)) {
          found = e.key;
          break;
        }
      }
    }
    _routes[id] = found;
    return found;
  }

  Future<bool> _has(StoreClient c, String id) async {
    try {
      final d = await (identical(c, official) ? c.plugin(id) : c.plugin(id).timeout(timeout));
      return d != null && d.version.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<StoreClient> _for(String id) async {
    final src = await sourceOf(id);
    return src == null ? official : others[src] ?? official;
  }

  /// 公式でないストアの答え(つながらなければ空)。
  Future<List<T>> _soft<T>(Future<List<T>> Function(StoreClient c) call) async {
    final parts = await Future.wait([
      for (final c in others.values) call(c).timeout(timeout).catchError((Object _) => <T>[]),
    ]);
    return [for (final p in parts) ...p];
  }

  List<StorePluginCard> _merge(List<StorePluginCard> first, Iterable<StorePluginCard> rest, Set<String> seen) {
    final out = <StorePluginCard>[];
    for (final c in [...first, ...rest]) {
      if (seen.add(c.id)) out.add(c);
    }
    return out;
  }

  @override
  Future<StoreHomeSections> home() async {
    final h = await official.home();
    if (others.isEmpty) return h;
    final extra = await _soft((c) async {
      final o = await c.home();
      return [...o.trending, ...o.recent];
    });
    final seen = {for (final c in [...h.trending, ...h.bookmarks, ...h.recent]) c.id};
    return (trending: h.trending, bookmarks: h.bookmarks, recent: [...h.recent, ..._merge(const [], extra, seen)]);
  }

  @override
  Future<List<StorePluginCard>> search(String q, {Set<StoreFilter> filters = const {}}) async {
    final found = await official.search(q, filters: filters);
    if (others.isEmpty) return found;
    final extra = await _soft((c) => c.search(q, filters: filters));
    return _merge(found, extra, <String>{});
  }

  @override
  Future<StorePluginDetail?> plugin(String id) async => (await _for(id)).plugin(id);

  @override
  Future<InstallManifest?> manifest(String id, {String? version}) async => (await _for(id)).manifest(id, version: version);

  @override
  Future<Uint8List> downloadArtifact(String pluginId, String artifactId, {String? version}) async =>
      (await _for(pluginId)).downloadArtifact(pluginId, artifactId, version: version);

  @override
  Future<Uint8List> sessionPackage(String pluginId, String sessionId, {String? version}) async =>
      (await _for(pluginId)).sessionPackage(pluginId, sessionId, version: version);

  @override
  Future<List<StoreReview>> reviews(String id, {ReviewSort sort = ReviewSort.helpful}) async => (await _for(id)).reviews(id, sort: sort);

  @override
  Future<List<ReleaseNote>> releases(String id) async => (await _for(id)).releases(id);

  @override
  Future<StoreReview> createReview(String pluginId, {required int rating, String title = '', String body = '', String? usedVersion}) async =>
      (await _for(pluginId)).createReview(pluginId, rating: rating, title: title, body: body, usedVersion: usedVersion);

  @override
  Future<void> voteReview(String pluginId, String reviewId, ReviewVote vote) async => (await _for(pluginId)).voteReview(pluginId, reviewId, vote);

  @override
  Future<void> setBookmark(String pluginId, bool bookmarked) => official.setBookmark(pluginId, bookmarked);

  @override
  Future<List<StorePluginCard>> bookmarks() => official.bookmarks();

  @override
  Future<StorePurchaseResult> purchase(String pluginId) => official.purchase(pluginId);

  @override
  Future<StorePoints> points() => official.points();
}

/// [c] で [pluginId] を出しているストア(公式でないストアの起点)。公式 / ストアが 1 つなら null。
Future<Uri?> storeSourceOfPlugin(StoreClient c, String pluginId) async => c is MultiStoreClient ? c.sourceOf(pluginId) : null;

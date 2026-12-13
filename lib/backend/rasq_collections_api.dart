import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import 'orgate_client.dart';
import 'rasq_account_page_api.dart' show RasqAccountPost, rasqPostInstance;
import '../l10n/l10n.dart';

/// RASQ リスト / RASQ クリップ (D-343/D-344、Central S-042)。SNS を跨いだ人のリスト(`list`)と投稿の束(`clip`)。
/// 中身は Central が、資格のある人(作った人 / 条件に合うフォロワー)が見たときに、その人の AsTell のトークン
/// (S-027 で預けた SNS のトークン)で取り直す。アプリはスナップショットを読むだけ。
enum RasqCollectionKind {
  list('list'),
  clip('clip');

  const RasqCollectionKind(this.wire);
  final String wire;

  /// 表示の名前(表示の言語)。
  String get label => switch (this) { list => appL10n.backendCollectionList, clip => appL10n.backendCollectionClip };
  static RasqCollectionKind fromWire(Object? w) => values.where((k) => k.wire == w).firstOrNull ?? list;
}

/// コレクションの見出しの画像 (D-900)。
enum RasqCollectionImage {
  icon('icon'),
  banner('banner');

  const RasqCollectionImage(this.wire);
  final String wire;
}

@immutable
class RasqCollectionOwner {
  const RasqCollectionOwner({required this.id, required this.handle, required this.displayName, this.avatarUrl});
  final String id;
  final String handle;
  final String displayName;
  final Uri? avatarUrl;

  factory RasqCollectionOwner.fromJson(Map<String, Object?> j) => RasqCollectionOwner(
        id: '${j['id'] ?? ''}',
        handle: '${j['handle'] ?? ''}',
        displayName: '${j['displayName'] ?? j['handle'] ?? ''}',
        avatarUrl: _httpUri(j['avatarUrl']),
      );
}

/// 概要(`CollectionSummary`)。
@immutable
class RasqCollection {
  const RasqCollection({
    required this.id,
    required this.kind,
    required this.name,
    required this.owner,
    this.code,
    this.description,
    this.isPublic = false,
    this.itemCount = 0,
    this.followerCount = 0,
    this.instances = const [],
    this.refreshedAt,
    this.updatedAt,
    this.createdAt,
    this.iconUrl,
    this.bannerUrl,
    this.url,
    this.canFetch,
    this.canFetchChecked = true,
    this.following = false,
    this.isOwner = false,
  });

  final String id;
  final String? code;
  final RasqCollectionKind kind;
  final String name;
  final String? description;
  final bool isPublic;
  final RasqCollectionOwner owner;
  final int itemCount;
  final int followerCount;

  /// 項目が属するサーバー(サーバー情報タイル D-345 に使う)。
  final List<String> instances;
  final DateTime? refreshedAt;
  final DateTime? updatedAt;

  /// 作った日時 (Central S-155、D-900。見出しの「作成」)。古いサーバーでは null。
  final DateTime? createdAt;

  /// アイコン / バナー (S-155、D-900)。ユーザーのプロフィールと同じ見出しに出す。無ければ null。
  final Uri? iconUrl;
  final Uri? bannerUrl;

  /// 共有 URL(`…/@handle/lists/<code>`)。投稿に貼るとタイルになる。
  final String? url;

  /// 見ている人が、リスト内の人の情報を取れるか (S-044)。null = 分からない(未ログイン / 古いサーバー)。
  /// タイムラインの取り込み元に選べるのは true のときだけ (D-346)。
  final bool? canFetch;

  /// 一覧では「入っている人をフォローしている」をネットワークで確かめない (S-044)。false = まだ確かめていない(詳細を開くと分かる)。
  final bool canFetchChecked;
  final bool following;
  final bool isOwner;

  /// 詳細で分かった、見ている人との関係を載せる。
  RasqCollection withViewer({required bool canFetch, required bool following, required bool isOwner}) => RasqCollection(
        id: id,
        code: code,
        kind: kind,
        name: name,
        description: description,
        isPublic: isPublic,
        owner: owner,
        itemCount: itemCount,
        followerCount: followerCount,
        instances: instances,
        refreshedAt: refreshedAt,
        updatedAt: updatedAt,
        createdAt: createdAt,
        iconUrl: iconUrl,
        bannerUrl: bannerUrl,
        url: url,
        canFetch: canFetch,
        following: following,
        isOwner: isOwner,
      );

  factory RasqCollection.fromJson(Map<String, Object?> j) => RasqCollection(
        id: '${j['id']}',
        code: j['code'] as String?,
        kind: RasqCollectionKind.fromWire(j['kind']),
        name: '${j['name'] ?? ''}',
        description: (j['description'] as String?)?.trim().isEmpty ?? true ? null : j['description'] as String,
        isPublic: j['visibility'] == 'public',
        owner: RasqCollectionOwner.fromJson((j['owner'] as Map? ?? const {}).cast<String, Object?>()),
        itemCount: (j['itemCount'] as num?)?.toInt() ?? 0,
        followerCount: (j['followerCount'] as num?)?.toInt() ?? 0,
        instances: [for (final h in j['instances'] as List? ?? const []) '$h'],
        refreshedAt: DateTime.tryParse('${j['refreshedAt']}'),
        updatedAt: DateTime.tryParse('${j['updatedAt']}'),
        createdAt: DateTime.tryParse('${j['createdAt']}'),
        iconUrl: _httpUri(j['iconUrl']),
        bannerUrl: _httpUri(j['bannerUrl']),
        url: _httpUri(j['url'])?.toString(),
        canFetch: (j['viewer'] as Map?)?['canFetch'] as bool?,
        canFetchChecked: (j['viewer'] as Map?)?['canFetchChecked'] != false,
        following: (j['viewer'] as Map?)?['following'] == true,
        isOwner: (j['viewer'] as Map?)?['isOwner'] == true,
      );
}

enum RasqItemState { ok, pending, gone }

/// 項目(`CollectionItem`)。リスト = 人、クリップ = 投稿。
@immutable
class RasqCollectionItem {
  const RasqCollectionItem({required this.key, required this.kind, required this.instance, required this.refId, this.handle, this.url, this.state = RasqItemState.ok, this.snapshot});
  final String key;
  final String kind;
  final String instance;
  final String refId;
  final String? handle;
  final String? url;
  final RasqItemState state;
  final Map<String, Object?>? snapshot;

  AccountId get account =>
      isRasq ? AccountId(kind: SnsKind.other, instance: rasqPostInstance, handle: handle ?? refId) : AccountId(kind: SnsKind.values.asNameMap()[kind] ?? SnsKind.other, instance: instance, handle: handle ?? refId);

  /// RASQ アカウント / RASQ の投稿の項目 (Central S-158、D-903)。
  bool get isRasq => kind == rasqItemKind;

  /// その人のサーバー(`user@host` の host、無ければ項目のサーバー)。RASQ の項目は null(サーバーのタブに出さない、D-903)。
  String? get homeHost {
    if (isRasq) return null;
    final h = (handle ?? '').replaceFirst(RegExp('^@'), '');
    final at = h.indexOf('@');
    return (at >= 0 ? h.substring(at + 1) : instance).toLowerCase();
  }

  /// リストのメンバー(スナップショットが無ければ最小限)。
  UserSummary get user {
    final s = snapshot;
    if (isRasq) {
      return UserSummary(
        id: 'rasq:$refId',
        account: account,
        displayName: '${s?['displayName'] ?? handle ?? refId}',
        avatarUrl: _httpUri(s?['avatarUrl']),
      );
    }
    if (s == null) return UserSummary(id: refId, account: account, displayName: handle ?? refId);
    return SnsWire.userFrom({...s, 'kind': s['kind'] ?? kind, 'instance': s['instance'] ?? instance});
  }

  /// クリップの投稿(`gone` / 本文を見せない `pending` は null)。[viewer] = 見ている人の同じサーバーのアカウント(あれば操作できる)。
  Post? post({AccountId? viewer, Uri? central}) {
    final s = snapshot;
    if (s == null || state != RasqItemState.ok) return null;
    if (isRasq) return RasqAccountPost.fromJson(s).toPost(central: central);
    return SnsWire.postFrom(s, account: viewer ?? account);
  }

  factory RasqCollectionItem.fromJson(Map<String, Object?> j) => RasqCollectionItem(
        key: '${j['key']}',
        kind: '${j['kind'] ?? ''}',
        instance: '${j['instance'] ?? ''}',
        refId: '${j['refId'] ?? ''}',
        handle: j['handle'] as String?,
        url: j['url'] as String?,
        state: RasqItemState.values.asNameMap()['${j['state']}'] ?? RasqItemState.ok,
        snapshot: (j['snapshot'] as Map?)?.cast<String, Object?>(),
      );

  /// 送る形(`PUT …/items`)。
  Map<String, Object?> toJson() => {'kind': kind, 'instance': instance, 'refId': refId, 'handle': ?handle, 'url': ?url, 'snapshot': ?snapshot};

  /// リストに RASQ アカウントを足すときの項目 (Central S-158、D-903)。SNS のアカウントへ引き直さず、そのまま入れる。
  factory RasqCollectionItem.rasqMember({required String id, required String handle, required String displayName, Uri? avatarUrl}) => RasqCollectionItem(
        key: '$rasqItemKind:$rasqItemKind:$id',
        kind: rasqItemKind,
        instance: rasqItemKind,
        refId: id,
        handle: handle,
        snapshot: {'kind': rasqItemKind, 'id': id, 'handle': handle, 'displayName': displayName, 'avatarUrl': ?avatarUrl?.toString()},
      );

  /// クリップに RASQ の投稿を足すときの項目 (D-903)。[wire] = `GET /accounts/{handle}/posts` の投稿の形。
  factory RasqCollectionItem.rasqPost(String postId, Map<String, Object?> wire) =>
      RasqCollectionItem(key: '$rasqItemKind:$rasqItemKind:$postId', kind: rasqItemKind, instance: rasqItemKind, refId: postId, snapshot: wire);

  /// リストに人を足すときの項目。[user] は**足したアカウントから見た**ユーザー(id はそのサーバーのもの)。
  factory RasqCollectionItem.member(UserSummary user, {required AccountId via}) {
    final remote = user.account.instance.isNotEmpty && user.account.instance != via.instance;
    return RasqCollectionItem(
      key: '${via.kind.name}:${via.instance}:${user.id}',
      kind: via.kind.name,
      instance: via.instance,
      refId: user.id,
      handle: remote ? '${user.account.handle}@${user.account.instance}' : user.account.handle,
      snapshot: SnsWire.user(user),
    );
  }
}

/// リストの投稿(Central のスナップショット)。
@immutable
class RasqCollectionPost {
  const RasqCollectionPost({required this.key, required this.memberKey, required this.wire, this.createdAt});
  final String key;
  final String memberKey;
  final Map<String, Object?> wire;
  final DateTime? createdAt;

  Post toPost(RasqCollectionItem? member, {AccountId? viewer, Uri? central}) {
    // RASQ アカウントのメンバーの投稿は、RASQ の投稿の形のまま届く (Central S-158)。
    if (memberKey.startsWith('$rasqItemKind:')) return RasqAccountPost.fromJson(wire).toPost(central: central);
    final parts = memberKey.split(':');
    final fallback = AccountId(kind: SnsKind.values.asNameMap()[parts.first] ?? SnsKind.other, instance: parts.length > 1 ? parts[1] : '-', handle: member?.handle ?? '-');
    return SnsWire.postFrom(wire, account: viewer ?? member?.account ?? fallback);
  }

  factory RasqCollectionPost.fromJson(Map<String, Object?> j) => RasqCollectionPost(
        key: '${j['key']}',
        memberKey: '${j['memberKey'] ?? ''}',
        wire: (j['post'] as Map? ?? const {}).cast<String, Object?>(),
        createdAt: DateTime.tryParse('${j['createdAt']}'),
      );
}

/// 詳細(`GET /rasq-collections/{idOrCode}`)。
@immutable
class RasqCollectionDetail {
  const RasqCollectionDetail({required this.collection, this.items = const [], this.posts = const [], this.isOwner = false, this.following = false, this.eligible = false, this.canFetch = false, this.refresh});
  final RasqCollection collection;
  final List<RasqCollectionItem> items;
  final List<RasqCollectionPost> posts;
  final bool isOwner;
  final bool following;

  /// 見たときに取り直せる人か(作った人 / 条件に合うフォロワー)。
  final bool eligible;

  /// リスト内の人の情報を取れるか (S-044)。タイムラインに取り込めるのは true のときだけ。
  final bool canFetch;

  /// `done` / `fresh` / `not_eligible` / `failed`。
  final String? refresh;

  RasqCollectionItem? memberOf(String key) => items.where((i) => i.key == key).firstOrNull;

  /// 概要 + 見ている人との関係。
  RasqCollection get summary => collection.withViewer(canFetch: canFetch, following: following, isOwner: isOwner);

  factory RasqCollectionDetail.fromJson(Map<String, Object?> j) {
    final viewer = (j['viewer'] as Map? ?? const {}).cast<String, Object?>();
    return RasqCollectionDetail(
      collection: RasqCollection.fromJson((j['collection'] as Map? ?? const {}).cast<String, Object?>()),
      items: [for (final i in j['items'] as List? ?? const []) if (i is Map) RasqCollectionItem.fromJson(i.cast<String, Object?>())],
      posts: [for (final p in j['posts'] as List? ?? const []) if (p is Map && p['post'] is Map) RasqCollectionPost.fromJson(p.cast<String, Object?>())],
      isOwner: viewer['isOwner'] == true,
      following: viewer['following'] == true,
      eligible: viewer['eligible'] == true,
      canFetch: viewer['canFetch'] == true || viewer['isOwner'] == true,
      refresh: j['refresh'] as String?,
    );
  }
}

class RasqCollectionsApi {
  RasqCollectionsApi(this.client);
  final OrgateClient client;

  Future<List<RasqCollection>> mine(RasqCollectionKind kind) async =>
      [for (final e in await client.getList('/me/rasq-collections', {'kind': kind.wire})) RasqCollection.fromJson((e as Map).cast<String, Object?>())];

  Future<List<RasqCollection>> following() async =>
      [for (final e in await client.getList('/me/rasq-collections/following')) RasqCollection.fromJson((e as Map).cast<String, Object?>())];

  Future<List<RasqCollection>> ofAccount(String handle, RasqCollectionKind kind) async => [
        for (final e in await client.getList('/accounts/${Uri.encodeComponent(handle)}/rasq-collections', {'kind': kind.wire}))
          RasqCollection.fromJson((e as Map).cast<String, Object?>()),
      ];

  Future<RasqCollection> create(RasqCollectionKind kind, String name, {String? description, bool? isPublic}) async => RasqCollection.fromJson(await client.postJson('/me/rasq-collections', {
        'kind': kind.wire,
        'name': name,
        'description': ?description,
        'visibility': ?(isPublic == null ? null : (isPublic ? 'public' : 'private')),
      }));

  Future<RasqCollection> update(String id, {String? name, String? description, bool? isPublic}) async => RasqCollection.fromJson(await client.patchJson('/me/rasq-collections/$id', {
        'name': ?name,
        'description': ?description,
        'visibility': ?(isPublic == null ? null : (isPublic ? 'public' : 'private')),
      }));

  Future<void> delete(String id) => client.delete('/me/rasq-collections/$id');

  /// 見出しの画像を差し替える / 外す (Central S-155、D-900)。[image] = null で外す。戻り = 新しい概要。
  Future<RasqCollection> setImage(String id, RasqCollectionImage which, ({List<int> bytes, String contentType})? image) async {
    final path = '/me/rasq-collections/$id/${which.wire}';
    if (image != null) return RasqCollection.fromJson(await client.putBytes(path, image.bytes, contentType: image.contentType));
    await client.delete(path);
    return (await get(id, refresh: false)).collection;
  }

  /// 並びごと置き換える。
  Future<RasqCollectionDetail> putItems(String id, List<Map<String, Object?>> items) async =>
      RasqCollectionDetail.fromJson(await client.putJson('/me/rasq-collections/$id/items', {'items': items}));

  /// [refresh] = false: 取り直さずにスナップショットだけ(TL のタイル / 読んで書き換えるとき)。
  Future<RasqCollectionDetail> get(String idOrCode, {bool refresh = true}) async =>
      RasqCollectionDetail.fromJson(await client.getJson('/rasq-collections/${Uri.encodeComponent(idOrCode)}', {'refresh': refresh ? null : 'false'}));

  /// 公開コレクションを探す (S-044)。`q` は名前 / 説明 / `@handle` / 共有 URL・コード。空 = 人気。
  Future<List<RasqCollection>> search(String q, {RasqCollectionKind kind = RasqCollectionKind.list, int limit = 20}) async => [
        for (final e in await client.getList('/rasq-collections/search', {'q': q.trim(), 'kind': kind.wire, 'limit': '$limit'}))
          RasqCollection.fromJson((e as Map).cast<String, Object?>()),
      ];

  /// タイムライン用の投稿の列 (S-044)。`until` = 前のページの `next`。
  Future<RasqListTimelinePage> timeline(String idOrCode, {String? until, int limit = 40}) async =>
      RasqListTimelinePage.fromJson(await client.getJson('/rasq-collections/${Uri.encodeComponent(idOrCode)}/timeline', {'until': until, 'limit': '$limit'}));

  Future<RasqCollectionDetail> refresh(String idOrCode) async => RasqCollectionDetail.fromJson(await client.postJson('/rasq-collections/${Uri.encodeComponent(idOrCode)}/refresh', const {}));

  /// 入れられたコレクションから抜ける (Central S-158、D-904)。自分 / 連携した SNS のアカウント / 自分の投稿の項目が外れ、入れ直せなくなる。
  Future<int> leave(String idOrCode) async {
    final j = await client.deleteJson('/rasq-collections/${Uri.encodeComponent(idOrCode)}/membership');
    return (j['removed'] as num?)?.toInt() ?? 0;
  }

  /// 自分を RASQ リスト / クリップに入れてよい人 (S-158)。
  Future<RasqCollectionAddPolicy> addPolicy() async => RasqCollectionAddPolicy.fromJson(await client.getJson('/me/collection-add-policy'));

  Future<RasqCollectionAddPolicy> setAddPolicy(RasqAddPolicy policy, {List<String>? allowedHandles}) async =>
      RasqCollectionAddPolicy.fromJson(await client.putJson('/me/collection-add-policy', {'policy': policy.wire, 'allowedHandles': ?allowedHandles}));

  Future<void> follow(String id, {required bool on}) async {
    if (on) {
      await client.putJson('/rasq-collections/$id/follow', const {});
    } else {
      await client.delete('/rasq-collections/$id/follow');
    }
  }
}

/// RASQ のアカウント / 投稿の項目の `kind` と `instance` (Central S-158)。
const rasqItemKind = 'rasq';

/// 自分を RASQ リスト / クリップに入れてよい人 (Central S-158、D-904)。
enum RasqAddPolicy {
  everyone('everyone'),

  /// 制限あり(いまは処置中でない人。のちに EmoM の判定)。
  restricted('restricted'),

  /// 自分がフォローしている人だけ。
  followees('followees'),

  /// 指定した人だけ。
  allowed('allowed'),

  /// 自分だけ。
  none('none');

  const RasqAddPolicy(this.wire);
  final String wire;
  static RasqAddPolicy fromWire(Object? w) => values.where((p) => p.wire == w).firstOrNull ?? everyone;
}

@immutable
class RasqCollectionAddPolicy {
  const RasqCollectionAddPolicy({this.policy = RasqAddPolicy.everyone, this.allowed = const []});
  final RasqAddPolicy policy;
  final List<RasqCollectionOwner> allowed;

  factory RasqCollectionAddPolicy.fromJson(Map<String, Object?> j) => RasqCollectionAddPolicy(
        policy: RasqAddPolicy.fromWire(j['policy']),
        allowed: [for (final a in j['allowed'] as List? ?? const []) if (a is Map) RasqCollectionOwner.fromJson(a.cast<String, Object?>())],
      );
}

/// リストのタイムラインの 1 ページ (S-044)。
@immutable
class RasqListTimelinePage {
  const RasqListTimelinePage({this.posts = const [], this.members = const [], this.next});
  final List<RasqCollectionPost> posts;
  final List<RasqCollectionItem> members;
  final String? next;

  RasqCollectionItem? memberOf(String key) => members.where((i) => i.key == key).firstOrNull;

  factory RasqListTimelinePage.fromJson(Map<String, Object?> j) => RasqListTimelinePage(
        posts: [for (final p in j['posts'] as List? ?? const []) if (p is Map && p['post'] is Map) RasqCollectionPost.fromJson(p.cast<String, Object?>())],
        members: [for (final i in j['members'] as List? ?? const []) if (i is Map) RasqCollectionItem.fromJson(i.cast<String, Object?>())],
        next: j['next'] as String?,
      );
}

final rasqCollectionsApiProvider = Provider<RasqCollectionsApi?>((ref) {
  final client = ref.watch(centralClientProvider);
  return client == null ? null : RasqCollectionsApi(client);
});

/// 共有 URL(`https://…/@handle/lists/<code>` / `/clips/<code>`)。投稿の本文から拾う(タイル D-345)。
final _collectionLink = RegExp(r'https?://[^\s/]+/@[A-Za-z0-9_.-]{1,64}/(lists|clips)/([1-9A-HJ-NP-Za-km-z]{16,22}|[0-9a-fA-F-]{36})(?![/A-Za-z0-9])');

/// 本文に含まれる最初のコレクション(種類, id かコード)。
({RasqCollectionKind kind, String ref})? rasqCollectionLinkIn(String text) {
  final m = _collectionLink.firstMatch(text);
  if (m == null) return null;
  return (kind: m.group(1) == 'clips' ? RasqCollectionKind.clip : RasqCollectionKind.list, ref: m.group(2)!);
}

Uri? _httpUri(Object? v) {
  if (v is! String) return null;
  final u = Uri.tryParse(v);
  return u != null && (u.scheme == 'http' || u.scheme == 'https') ? u : null;
}

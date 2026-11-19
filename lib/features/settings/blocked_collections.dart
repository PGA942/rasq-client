import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings_dsl.dart' show settingsAreaProvider;

/// ブロックしたリスト / クリップ (D-616)。RASQ のリスト / クリップと、SNS のリスト / クリップ。
///
/// - 端末に持つ(設定の領域 `block` の `collections`)。ブロックしたものは一覧(アカウントページのタブ・フォロー中のリスト・
///   ユーザーページのクリップ・自分のリスト / クリップ)に出さず、開いたときは「ブロック中」と解除の口だけを出す。
/// - SNS への同期は、その SNS にリスト / クリップのブロックの機能があるときだけ。Misskey / Mastodon / Bluesky には無いので、
///   いまはどれも端末だけ。
enum BlockedCollectionKind { rasqList, rasqClip, snsList, snsClip }

@immutable
class BlockedCollection {
  const BlockedCollection({required this.kind, required this.id, required this.title, this.scope});

  final BlockedCollectionKind kind;
  final String id;

  /// 一覧に出す名前(ブロックしたときの名前)。
  final String title;

  /// SNS のもの: そのサーバー(id はサーバーの中でだけ通じる)。RASQ のものは null。
  final String? scope;

  String get key => blockedCollectionKey(kind, id, scope: scope);

  Map<String, Object?> toJson() => {'kind': kind.name, 'id': id, 'title': title, 'scope': ?scope};

  static BlockedCollection? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = BlockedCollectionKind.values.where((k) => k.name == j['kind']).firstOrNull;
    final id = j['id'];
    if (kind == null || id is! String || id.isEmpty) return null;
    return BlockedCollection(kind: kind, id: id, title: j['title'] is String ? j['title'] as String : id, scope: j['scope'] is String ? j['scope'] as String : null);
  }
}

String blockedCollectionKey(BlockedCollectionKind kind, String id, {String? scope}) => '${kind.name}:${scope ?? ''}:$id';

const blockedCollectionsArea = 'block';
const blockedCollectionsKey = 'collections';

final blockedCollectionsProvider = Provider<List<BlockedCollection>>((ref) {
  final raw = ref.watch(settingsAreaProvider(blockedCollectionsArea)).value?[blockedCollectionsKey];
  return [for (final e in raw is List ? raw : const []) ?BlockedCollection.fromJson(e)];
});

/// ブロックしたもののキーの集まり([blockedCollectionKey])。
final blockedCollectionKeysProvider = Provider<Set<String>>((ref) => {for (final c in ref.watch(blockedCollectionsProvider)) c.key});

/// [items] から、ブロックしたものを外す。
List<T> withoutBlockedCollections<T>(Set<String> blocked, List<T> items, {required BlockedCollectionKind kind, required String Function(T) idOf, String? scope}) =>
    blocked.isEmpty ? items : [for (final x in items) if (!blocked.contains(blockedCollectionKey(kind, idOf(x), scope: scope))) x];

class BlockedCollections {
  BlockedCollections(this.ref);
  final Ref ref;

  Future<List<BlockedCollection>> _current() async {
    final raw = (await ref.read(settingsAreaProvider(blockedCollectionsArea).future))[blockedCollectionsKey];
    return [for (final e in raw is List ? raw : const []) ?BlockedCollection.fromJson(e)];
  }

  Future<void> _save(List<BlockedCollection> list) => ref.read(settingsAreaProvider(blockedCollectionsArea).notifier).set(blockedCollectionsKey, [for (final c in list) c.toJson()]);

  Future<void> block(BlockedCollection c) async {
    final cur = await _current();
    if (cur.any((x) => x.key == c.key)) return;
    await _save([...cur, c]);
  }

  Future<void> unblock(String key) async => _save([for (final x in await _current()) if (x.key != key) x]);
}

final blockedCollectionsActionsProvider = Provider<BlockedCollections>(BlockedCollections.new);

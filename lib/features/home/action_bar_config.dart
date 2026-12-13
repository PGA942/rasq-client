import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../session/session_providers.dart';

/// アクションリスト(2026-08-25 ワイヤー「アクションリスト化」):
/// 複数アクションを 1 ボタンに束ねる名前付きリスト。バーではリストが
/// 1 ボタンとして出て、タップでメンバーのドロップダウンが開く。
@immutable
class ActionListDef {
  const ActionListDef({required this.id, required this.name, required this.memberIds, this.icon});

  /// 同じ id を 2 回入れない (D-211: 重複キーで設定 FOW が壊れた)。
  static List<String> uniq(Iterable<String> ids) {
    final seen = <String>{};
    return [for (final id in ids) if (seen.add(id)) id];
  }

  final String id;
  final String name;
  final List<String> memberIds;

  /// バンドルのアイコン (D-210): `member:<actionId>`(バンドル内のアイコンを使い回す)/ `material:<name>`
  /// (Material Icon の名前)/ `file:<path>`(写真)。null = 既定(apps)。
  final String? icon;

  ActionListDef copyWith({String? name, List<String>? memberIds, String? icon, bool clearIcon = false}) =>
      ActionListDef(id: id, name: name ?? this.name, memberIds: uniq(memberIds ?? this.memberIds), icon: clearIcon ? null : (icon ?? this.icon));

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'memberIds': memberIds, if (icon != null) 'icon': icon};

  factory ActionListDef.fromJson(Map<String, Object?> json) => ActionListDef(
        id: json['id'] as String,
        name: json['name'] as String,
        memberIds: uniq([for (final m in (json['memberIds'] as List? ?? const [])) m as String]),
        icon: json['icon'] as String?,
      );
}

/// バーの 1 枠: 単体アクション or アクションリスト。
sealed class ActionBarEntry {
  const ActionBarEntry();
}

class SingleActionEntry extends ActionBarEntry {
  const SingleActionEntry(this.action);
  final ActionDescriptor action;
}

class ActionListEntry extends ActionBarEntry {
  const ActionListEntry(this.list, this.members);
  final ActionListDef list;
  final List<ActionDescriptor> members;
}

/// アクションバーのユーザー構成。
///
/// プラグインが登録した `ActionDescriptor` はそのままに、**ホスト側の構成**
/// として並び順・表示/非表示・リスト束ねを持つ(プラグイン無変更)。
/// [order] にはアクション id と `list:{listId}` が並ぶ。永続化はホストの
/// ストレージ(v1 は投稿タイル面のみ・全アカウント共通)。
@immutable
class ActionBarConfig {
  const ActionBarConfig({this.order = const [], this.hidden = const {}, this.lists = const []});

  final List<String> order;
  final Set<String> hidden;
  final List<ActionListDef> lists;

  bool get dirty => order.isNotEmpty || lists.isNotEmpty;

  static String listKey(String listId) => 'list:$listId';

  /// リストに入っているアクション id。
  Set<String> get listedIds => {for (final l in lists) ...l.memberIds};

  /// 構成を適用: リスト束ね + 並び替え。[hidden] は**バーから外したボタン** (D-215: SNS のボタンも削除 /
  /// 追加できる。初期構成は全部出す。プラグインボタンの有効 / 無効はスロット設定側)。
  List<ActionBarEntry> apply(List<ActionDescriptor> actions) {
    final byId = {for (final a in actions) if (!hidden.contains(a.id)) a.id: a};
    final listById = {for (final l in lists) l.id: l};
    final consumed = <String>{...listedIds};

    ActionBarEntry? entryFor(String key) {
      if (key.startsWith('list:')) {
        final list = listById[key.substring(5)];
        if (list == null) return null;
        final members = [for (final id in list.memberIds) if (byId.containsKey(id)) byId[id]!];
        return members.isEmpty ? null : ActionListEntry(list, members);
      }
      final a = byId[key];
      return a == null || consumed.contains(key) ? null : SingleActionEntry(a);
    }

    final out = <ActionBarEntry>[];
    final placed = <String>{};
    for (final key in order) {
      final e = entryFor(key);
      if (e != null && placed.add(key)) out.add(e);
    }
    // order に無いリスト → 末尾へ。
    for (final l in lists) {
      final key = listKey(l.id);
      if (!placed.contains(key)) {
        final e = entryFor(key);
        if (e != null && placed.add(key)) out.add(e);
      }
    }
    // order に無い単体アクション(登録順)。外したものは出さない。
    for (final a in actions) {
      if (!placed.contains(a.id) && !consumed.contains(a.id) && !hidden.contains(a.id)) {
        out.add(SingleActionEntry(a));
        placed.add(a.id);
      }
    }
    return out;
  }

  /// 増設アクションバー (D-906): 並び / バンドルに入れたボタンだけを出す(既定は空。編集の (+) で足す)。
  List<ActionBarEntry> applyPlacedOnly(List<ActionDescriptor> actions) {
    final placed = {...order, ...listedIds};
    return copyWith(hidden: {...hidden, for (final a in actions) if (!placed.contains(a.id)) a.id}).apply(actions);
  }

  ActionBarConfig copyWith({List<String>? order, Set<String>? hidden, List<ActionListDef>? lists}) =>
      ActionBarConfig(order: order ?? this.order, hidden: hidden ?? this.hidden, lists: lists ?? this.lists);

  Map<String, Object?> toJson() => {
        'order': order,
        'hidden': hidden.toList(),
        'lists': [for (final l in lists) l.toJson()],
      };

  factory ActionBarConfig.fromJson(Map<String, Object?> json) => ActionBarConfig(
        order: [for (final o in (json['order'] as List? ?? const [])) o as String],
        hidden: {for (final h in (json['hidden'] as List? ?? const [])) h as String},
        lists: [for (final l in (json['lists'] as List? ?? const [])) ActionListDef.fromJson((l as Map).cast<String, Object?>())],
      );
}

/// 投稿タイル面の構成。ホストのストレージに **アカウントごと** に永続化 (D-200: キー `actionBar.post.v1.<accountKey>`。
/// 旧来の共通キー `actionBar.post.v1` は初回の復元で引き継ぐ)。複数サービスの投稿が 1 本の TL に流れるときは、
/// 投稿が流れてきたアカウントの構成でバーを出す。
class ActionBarConfigStore extends Notifier<ActionBarConfig> {
  ActionBarConfigStore(this.arg);
  static const storageKey = 'actionBar.post.v1';

  /// アカウントの key('' = 旧来の共通構成)。
  final String arg;
  bool _loaded = false;

  /// 全画面ビューワーのバー (D-210) は `viewer:<accountKey>`、加工画面の下段バー (D-249) は `editor:image` / `editor:video`、
  /// AsTell のルームの下段 (D-324) は `astell:room` で別の構成を持つ。
  String get _key => arg.isEmpty ? storageKey : '$storageKey.$arg';

  static String viewerKey(String accountKey) => 'viewer:$accountKey';

  /// 増設アクションバー (D-906): タイムラインでは投稿の … の左、スレッドのページではヘッダーの … の左に詰めて出すバー。
  static String extraKey(String accountKey) => 'extra:$accountKey';
  static bool isExtraKey(String key) => key.startsWith('extra:');

  /// 保存が無いときの構成 (D-447): RASQ の全画面アクションバー(Swing の上、`rasq:viewer`)は**何も入っていない**(編集の (+) で足す)。
  /// SNS の投稿のバーでは Misskey の「お気に入り」(☆)を初めは外しておく。
  /// SNS の全画面アクションバー(`viewer:<accountKey>`)は**投稿まわりのアクションを初めは外す** (D-569): 投稿へのアクションは
  /// 下側の「投稿アクションバー付き FOW」(実物のバー)でする。上のバーは全画面表示プラグインのトグルなど、全画面の操作だけ。
  /// 編集の (+) で足せば、これまでどおり上にも並ぶ(保存した構成はそのまま)。
  static ActionBarConfig defaultFor(String arg) => switch (arg) {
        'rasq:viewer' => const ActionBarConfig(hidden: {'rasq.reply', 'rasq.rebroad', 'rasq.queue'}),
        _ when arg.startsWith('viewer:') => const ActionBarConfig(hidden: viewerDefaultHiddenActions),
        _ when arg.startsWith('editor:') || arg.startsWith('astell:') || arg.startsWith('rasq:') || arg.startsWith('extra:') => const ActionBarConfig(),
        _ => const ActionBarConfig(hidden: {'favorite'}),
      };

  @override
  ActionBarConfig build() {
    _restore();
    return defaultFor(arg);
  }

  Future<void> _restore() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final storage = ref.read(sessionStorageProvider);
      final raw = await storage.read(_key) ?? (arg.isEmpty || arg.startsWith('viewer:') || arg.startsWith('editor:') || arg.startsWith('astell:') || arg.startsWith('extra:') ? null : await storage.read(storageKey));
      if (raw != null) state = ActionBarConfig.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      // 壊れた保存値は既定にフォールバック(次の set で上書きされる)。
    }
  }

  void set(ActionBarConfig next) {
    state = next;
    ref.read(sessionStorageProvider).write(_key, jsonEncode(next.toJson()));
  }

  void reset() => set(defaultFor(arg));
}

/// 全画面アクションバーの既定で外す、SNS の投稿まわりのアクション (D-569)。同梱 / サンプルの SNS プラグインの id
/// (Misskey: reply / renote / reaction / favorite、Mastodon: reply / reblog / favourite / bookmark、Bluesky / mixi2: reply / repost /
/// favorite / quote)。ほかの SNS プラグインの独自の id は既定のまま出る(編集で外せる)。
const viewerDefaultHiddenActions = <String>{'reply', 'renote', 'reaction', 'favorite', 'favourite', 'reblog', 'repost', 'quote', 'bookmark', 'like'};

/// アカウント(`AccountId.key`)ごとの構成。'' は旧来の共通構成。
final actionBarConfigProvider = NotifierProvider.family<ActionBarConfigStore, ActionBarConfig, String>(ActionBarConfigStore.new);

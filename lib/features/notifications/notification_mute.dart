import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../settings/blocked_words.dart' show BlockedWordMatcher;
import '../settings/settings_dsl.dart' show settingsAreaProvider;

/// **通知のミュート** (D-725、ユーザー指定 2026-11-27「通知ミュート(ユーザーとワード)をクライアント側に」)。
///
/// - 端末に持つ(設定の領域 `notifications.mute`: `users` = `handle@サーバー`(小文字、アカウントをまたいで同じ人)、
///   `words` = ブロックしたワードと同じ書き方: 空白で区切った語は「全部を含む」、`/…/` は正規表現)。
/// - 通知の一覧から外すだけ(TL の投稿は外さない。投稿も外すならブロックしたワード / SNS のミュート)。
/// - 人: 通知のすべての人がミュートなら外す(何人かのリアクションをまとめた通知は、ほかの人がいれば残す)。
/// - 言葉: 通知の投稿(本文・注釈・投票・引用)と、システム通知の見出し・本文が当たれば外す。
const notificationMuteArea = 'notifications.mute';

/// 人の印(アカウントをまたいで同じ人)。
String notificationMuteUserKey(UserSummary u) => '${u.account.handle}@${u.account.instance}'.toLowerCase();

@immutable
class NotificationMute {
  NotificationMute({this.users = const {}, this.words = const []}) : _matcher = BlockedWordMatcher(words);

  final Set<String> users;
  final List<String> words;
  final BlockedWordMatcher _matcher;

  bool get isEmpty => users.isEmpty && words.isEmpty;

  bool mutesUser(UserSummary u) => users.contains(notificationMuteUserKey(u));

  bool mutes(NotificationItem n) {
    if (users.isNotEmpty && n.actors.isNotEmpty && n.actors.every(mutesUser)) return true;
    if (_matcher.isEmpty) return false;
    if (n.post != null && _matcher.blocks(n.post!)) return true;
    return _matcher.matchesText(n.title) || _matcher.matchesText(n.body);
  }

  List<NotificationItem> filter(List<NotificationItem> items) => isEmpty ? items : [for (final n in items) if (!mutes(n)) n];
}

final notificationMuteProvider = Provider<NotificationMute>((ref) {
  final v = ref.watch(settingsAreaProvider(notificationMuteArea)).value ?? const <String, Object?>{};
  return NotificationMute(
    users: {for (final u in (v['users'] as List? ?? const [])) if (u is String && u.isNotEmpty) u.toLowerCase()},
    words: [for (final w in (v['words'] as List? ?? const [])) if (w is String && w.trim().isNotEmpty) w.trim()],
  );
});

/// 通知のミュートの読み書き。
class NotificationMuteActions {
  NotificationMuteActions(this._ref);
  final Ref _ref;

  Future<Map<String, Object?>> _read() async => await _ref.read(settingsAreaProvider(notificationMuteArea).future);

  Future<void> _write(String key, List<String> values) => _ref.read(settingsAreaProvider(notificationMuteArea).notifier).set(key, values);

  Future<void> setUser(UserSummary u, bool muted) async {
    final key = notificationMuteUserKey(u);
    final list = [for (final x in ((await _read())['users'] as List? ?? const [])) if (x is String && x != key) x];
    if (muted) list.add(key);
    await _write('users', list);
  }

  Future<void> removeUserKey(String key) async {
    final list = [for (final x in ((await _read())['users'] as List? ?? const [])) if (x is String && x != key) x];
    await _write('users', list);
  }

  /// 言葉を足す(同じものは足さない)。足したら true。
  Future<bool> addWord(String word) async {
    final w = word.trim();
    if (w.isEmpty) return false;
    final list = [for (final x in ((await _read())['words'] as List? ?? const [])) if (x is String) x];
    if (list.contains(w)) return false;
    await _write('words', [...list, w]);
    return true;
  }

  Future<void> removeWord(String word) async {
    final list = [for (final x in ((await _read())['words'] as List? ?? const [])) if (x is String && x != word) x];
    await _write('words', list);
  }
}

final notificationMuteActionsProvider = Provider<NotificationMuteActions>(NotificationMuteActions.new);

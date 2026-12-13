import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../session/session_providers.dart';

/// 通知を「どこまで見たか」(D-557)。SNS アカウントごとに、見た通知のうちいちばん新しい時刻を端末に持つ。
///
/// Misskey は通知ごとの既読(`isRead`)を返さなくなった(通知が Redis に移った版から)ので、通知の `read` だけを見ると
/// ずっと未読(青いハイライト)のままになっていた。いまは **`read` が true か、見たところより前**なら既読とする。
@immutable
class NotificationSeenState {
  const NotificationSeenState({this.ready = false, this.byAccount = const {}, this.ids = const {}});

  /// 端末から読み終えたか(読み終える前は、見たところが無いのか分からない)。
  final bool ready;

  /// アカウントのキー(`AccountId.key`)→ 見たところ。
  final Map<String, DateTime> byAccount;

  /// 見たところより新しいが、画面に出た(見た)通知の id (D-908)。アカウントのキー → id。
  final Map<String, Set<String>> ids;

  DateTime? of(String accountKey) => byAccount[accountKey];
  Set<String> idsOf(String accountKey) => ids[accountKey] ?? const {};

  /// [n] が未読か(見たところ + 画面に出た通知)。
  bool unread(NotificationItem n) => isNotificationUnread(n, of(n.account.key), seenIds: idsOf(n.account.key));
}

/// 未読か: SNS が既読と言っていなくて、見たところより新しく、画面に出ていない (D-908)。
bool isNotificationUnread(NotificationItem n, DateTime? seen, {Set<String> seenIds = const {}}) => !n.read && (seen == null || n.createdAt.isAfter(seen)) && !seenIds.contains(n.id);

/// 画面に出た通知を覚えたあとの見たところ (D-908): 古い順に、見た(か SNS が既読と言う)通知が続くところまで進める。
/// 新しい通知だけを見て古い通知がまだなら進めない(古い通知は未読のまま)。戻り値の ids は、新しい見たところより新しいものだけ。
({DateTime? watermark, Set<String> ids}) advanceNotificationWatermark(DateTime? watermark, Set<String> ids, Iterable<NotificationItem> loaded) {
  final newer = [for (final n in loaded) if (watermark == null || n.createdAt.isAfter(watermark)) n]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  var wm = watermark;
  for (final n in newer) {
    if (!n.read && !ids.contains(n.id)) break;
    wm = n.createdAt;
  }
  final times = {for (final n in loaded) n.id: n.createdAt};
  final keep = {for (final id in ids) if (times[id] == null ? wm == watermark : (wm == null || times[id]!.isAfter(wm))) id};
  // 覚えておく数には上限(古いものから捨てる心配は要らない: 見たところが進めば消える)。
  return (watermark: wm, ids: keep.length > _maxSeenIds ? keep.skip(keep.length - _maxSeenIds).toSet() : keep);
}

const _maxSeenIds = 500;

class NotificationSeen extends Notifier<NotificationSeenState> {
  static const storageKey = 'notifications.seen.v1';

  /// 画面に出た通知の id (D-908)。
  static const idsStorageKey = 'notifications.seenIds.v1';

  @override
  NotificationSeenState build() {
    _restore();
    return const NotificationSeenState();
  }

  Future<void> _restore() async {
    var map = <String, DateTime>{};
    try {
      final raw = await ref.read(sessionStorageProvider).read(storageKey);
      if (raw != null) {
        final j = jsonDecode(raw);
        if (j is Map) {
          for (final e in j.entries) {
            final at = DateTime.tryParse('${e.value}');
            if (at != null) map['${e.key}'] = at;
          }
        }
      }
    } catch (e) {
      debugPrint('notification seen: $e');
    }
    final ids = <String, Set<String>>{};
    try {
      final raw = await ref.read(sessionStorageProvider).read(idsStorageKey);
      if (raw != null) {
        final j = jsonDecode(raw);
        if (j is Map) {
          for (final e in j.entries) {
            if (e.value is List) ids['${e.key}'] = {for (final x in e.value as List) '$x'};
          }
        }
      }
    } catch (e) {
      debugPrint('notification seen ids: $e');
    }
    for (final e in state.ids.entries) {
      ids[e.key] = {...?ids[e.key], ...e.value};
    }
    // 読んでいる間に見たところを進めていたら、新しい方を残す。
    for (final e in state.byAccount.entries) {
      final old = map[e.key];
      if (old == null || e.value.isAfter(old)) map[e.key] = e.value;
    }
    state = NotificationSeenState(ready: true, byAccount: map, ids: ids);
  }

  /// 画面に出た (D-908): [n] を見たことにして、[loaded](同じ並びに読み込んである通知)で見たところを進められるだけ進める。
  Future<void> markItemSeen(NotificationItem n, Iterable<NotificationItem> loaded) async {
    final key = n.account.key;
    if (!state.unread(n)) return;
    final mine = [for (final x in loaded) if (x.account.key == key) x];
    final next = advanceNotificationWatermark(state.of(key), {...state.idsOf(key), n.id}, mine);
    final byAccount = {...state.byAccount, if (next.watermark != null) key: next.watermark!};
    final ids = {...state.ids, key: next.ids};
    state = NotificationSeenState(ready: state.ready, byAccount: byAccount, ids: ids);
    try {
      final storage = ref.read(sessionStorageProvider);
      await storage.write(storageKey, jsonEncode({for (final e in byAccount.entries) e.key: e.value.toUtc().toIso8601String()}));
      await storage.write(idsStorageKey, jsonEncode({for (final e in ids.entries) if (e.value.isNotEmpty) e.key: e.value.toList()}));
    } catch (e) {
      debugPrint('notification seen: $e');
    }
  }

  /// [accountKey] の通知を [at] まで見た(前より新しいときだけ進める)。
  Future<void> markSeen(String accountKey, DateTime at) async {
    final old = state.byAccount[accountKey];
    if (old != null && !at.isAfter(old)) return;
    final next = {...state.byAccount, accountKey: at};
    // 見たところより古い id は要らない(全部既読のときに使う)。
    state = NotificationSeenState(ready: state.ready, byAccount: next, ids: {...state.ids}..remove(accountKey));
    try {
      await ref.read(sessionStorageProvider).write(storageKey, jsonEncode({for (final e in next.entries) e.key: e.value.toUtc().toIso8601String()}));
    } catch (e) {
      debugPrint('notification seen: $e');
    }
  }
}

final notificationSeenProvider = NotifierProvider<NotificationSeen, NotificationSeenState>(NotificationSeen.new);

/// いちばん新しい通知の時刻(無ければ null)。
DateTime? newestNotificationAt(Iterable<NotificationItem> items) {
  DateTime? out;
  for (final n in items) {
    if (out == null || n.createdAt.isAfter(out)) out = n.createdAt;
  }
  return out;
}

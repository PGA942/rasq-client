import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_dsl.dart' show settingsAreaProvider;

/// ホームの「タブを一時的にしまう」(ユーザー指定 2026-11-26「今開いている TL を無効化する機能で、設定でミュート解除タイミング
/// (時間制限かアプリ終了までか永続的か)を変更」)。しまった TL はホームのタブに出さず、読みにも行かない。
///
/// 戻すときは設定(`appearance.timeline` の `tabHideUntil`): `hour` = 1 時間 / `session` = アプリを閉じるまで(端末に残さない)/
/// `forever` = 「タブを再表示」まで(端末に残す)。
const tabHideArea = 'home.hiddenTabs';

/// いまホームで開いている TL の id(ホームのタブを動かすたびに)。
final currentHomeTimelineId = ValueNotifier<String?>(null);

class HiddenTimelines extends Notifier<Map<String, DateTime?>> {
  Timer? _expiry;

  @override
  Map<String, DateTime?> build() {
    ref.onDispose(() => _expiry?.cancel());
    // 端末に残したもの(1 時間 / ずっと)。
    final saved = ref.watch(settingsAreaProvider(tabHideArea)).value?['tabs'];
    final now = DateTime.now();
    final out = <String, DateTime?>{};
    if (saved is Map) {
      for (final e in saved.entries) {
        final v = e.value;
        if (v == 'forever') {
          out['${e.key}'] = null;
        } else if (v is String) {
          final at = DateTime.tryParse(v);
          if (at != null && at.isAfter(now)) out['${e.key}'] = at;
        }
      }
    }
    _schedule(out);
    return {..._session, ...out};
  }

  /// アプリを閉じるまでのもの(端末に残さない)。
  static final _session = <String, DateTime?>{};

  void _schedule(Map<String, DateTime?> m) {
    _expiry?.cancel();
    final times = m.values.whereType<DateTime>().toList()..sort();
    if (times.isEmpty) return;
    final wait = times.first.difference(DateTime.now());
    _expiry = Timer(wait.isNegative ? Duration.zero : wait + const Duration(seconds: 1), () => ref.invalidateSelf());
  }

  /// [id] の TL をしまう(戻し方は設定)。
  Future<void> hide(String id, String until) async {
    if (until == 'session') {
      _session[id] = null;
      state = {...state, id: null};
      return;
    }
    final value = until == 'hour' ? DateTime.now().add(const Duration(hours: 1)).toIso8601String() : 'forever';
    final cur = Map<String, Object?>.from((ref.read(settingsAreaProvider(tabHideArea)).value?['tabs'] as Map?) ?? const {});
    cur[id] = value;
    await ref.read(settingsAreaProvider(tabHideArea).notifier).set('tabs', cur);
  }

  /// しまったものを全部戻す。
  Future<void> showAll() async {
    _session.clear();
    state = const {};
    await ref.read(settingsAreaProvider(tabHideArea).notifier).set('tabs', null);
    ref.invalidateSelf();
  }

  @visibleForTesting
  static void resetSession() => _session.clear();
}

final hiddenTimelinesProvider = NotifierProvider<HiddenTimelines, Map<String, DateTime?>>(HiddenTimelines.new);

/// しまったものを除く(全部しまっていたら、そのまま出す = ホームが空にならないように)。
List<T> withoutHidden<T>(List<T> kinds, String Function(T) id, Map<String, DateTime?> hidden) {
  if (hidden.isEmpty) return kinds;
  final shown = [for (final k in kinds) if (!hidden.containsKey(id(k))) k];
  return shown.isEmpty ? kinds : shown;
}

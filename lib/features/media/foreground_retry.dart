import 'dart:async';

import 'package:flutter/widgets.dart';

/// 裏に回っている間に失敗した書き出しの手順を、前に戻ってからやり直す (D-778、ユーザー指摘 2026-11-30「iPad で裏で動かしたとき、
/// 音声の変換が 100% になってから失敗することがある」)。
///
/// iOS はアプリが裏に回っている間、GPU(Core Image の合成・Metal)と動画の書き込みを止めるので、エンコードや合成の手順が
/// その間に失敗する(進み具合は 100% まで行ってから、仕上げで落ちる)。[step] が失敗したとき、その手順の間に裏へ回っていた /
/// いまも裏にいるなら、前に戻るのを待って [retries] 回までやり直す。前にいたまま失敗したものは、そのまま投げる。
Future<T> runInForeground<T>(Future<T> Function() step, {int retries = 2, void Function(String message)? log, ForegroundWatch? watch}) async {
  final w = watch ?? ForegroundWatch.instance;
  for (var attempt = 0;; attempt++) {
    final mark = w.backgroundCount;
    try {
      return await step();
    } catch (e) {
      final wasAway = w.backgroundCount != mark || !w.inForeground;
      if (!wasAway || attempt >= retries) rethrow;
      log?.call('failed while in background ($e), retry ${attempt + 1} after resume');
      await w.untilForeground();
    }
  }
}

/// アプリが前にいるか / 裏に回った回数(テストで差し替える)。
class ForegroundWatch {
  ForegroundWatch._() {
    _listener = AppLifecycleListener(onStateChange: _onState);
  }

  /// テスト用: 状態を手で動かす。
  @visibleForTesting
  ForegroundWatch.manual();

  static ForegroundWatch? _instance;
  static ForegroundWatch get instance => _instance ??= ForegroundWatch._();

  AppLifecycleListener? _listener;
  bool _foreground = true;
  int _backgroundCount = 0;
  Completer<void>? _resumed;

  bool get inForeground => _foreground;
  int get backgroundCount => _backgroundCount;

  void _onState(AppLifecycleState s) => setForeground(s == AppLifecycleState.resumed || s == AppLifecycleState.inactive);

  @visibleForTesting
  void setForeground(bool on) {
    if (on == _foreground) return;
    _foreground = on;
    if (!on) {
      _backgroundCount++;
    } else {
      _resumed?.complete();
      _resumed = null;
    }
  }

  /// 前に戻るまで待つ(いま前なら、すぐ)。
  Future<void> untilForeground() {
    if (_foreground) return Future.value();
    return (_resumed ??= Completer<void>()).future;
  }

  void dispose() => _listener?.dispose();
}

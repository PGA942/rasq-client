import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_providers.dart';

/// 「メモ」(D-837): RASQ アカウントにログインしていないときのアカウントバンドル(台帳の「この端末のみ」の行)の仮の
/// アカウントページ (D-836) の TL。**端末にだけ保存する投稿**で、どこにも送らない(SNS にも Central にも)。
///
/// - 置き場は KV `guest.memos.v1`(`sessionStorageProvider`)。Web 版の保管庫 (D-300) が預かるのは SNS のセッションの
///   キーだけなので、ここはブラウザに残る(ログイン前でもタブを閉じても消えない)。
/// - 持ち主 = 台帳の行の id(`local-device` など)。RASQ アカウントへバンドルを引き継いでも (D-839)、メモは移さず端末に残す。
/// - 本文と注釈だけ(添付・投票は持たない。キーチェーン / ブラウザの KV に画像を置かないため)。
@immutable
class GuestMemo {
  const GuestMemo({required this.id, required this.text, this.cw = '', required this.createdAt});

  final String id;
  final String text;

  /// 注釈(CW)。空 = なし。
  final String cw;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {'id': id, 'text': text, if (cw.isNotEmpty) 'cw': cw, 'at': createdAt.toIso8601String()};

  static GuestMemo? fromJson(Object? j) {
    if (j is! Map || j['id'] is! String || j['text'] is! String) return null;
    return GuestMemo(
      id: j['id'] as String,
      text: j['text'] as String,
      cw: j['cw'] is String ? j['cw'] as String : '',
      createdAt: DateTime.tryParse('${j['at'] ?? ''}') ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// 1 件の本文の上限(SNS の投稿より長めに。端末にだけ置くので)。
const guestMemoMaxChars = 3000;

/// 持ち主ごとに置ける件数(古いものから押し出さない: 上限に来たら足せない)。
const guestMemoMaxCount = 500;

/// 足せなかった理由。
enum GuestMemoRejection { empty, tooLong, full }

/// 持ち主(台帳の行の id)→ メモ(新しい順)。
class GuestMemoStore extends Notifier<Map<String, List<GuestMemo>>> {
  static const storageKey = 'guest.memos.v1';
  Future<void>? _restored;

  @override
  Map<String, List<GuestMemo>> build() {
    _restored = _restore();
    return const {};
  }

  /// 読み込みが済む Future(画面は待たずに出し、済んだら描き直す)。
  Future<void> get ready => _restored ?? Future.value();

  Future<void> _restore() async {
    try {
      final raw = await ref.read(sessionStorageProvider).read(storageKey);
      if (raw == null) return;
      final j = jsonDecode(raw);
      if (j is! Map) return;
      state = {
        for (final e in j.entries)
          if (e.key is String && e.value is List) e.key as String: [for (final m in e.value as List) GuestMemo.fromJson(m)].whereType<GuestMemo>().toList(),
      };
    } catch (e) {
      debugPrint('guest memos: $e');
    }
  }

  Future<void> _persist(Map<String, List<GuestMemo>> next) async {
    state = next;
    try {
      await ref.read(sessionStorageProvider).write(storageKey, jsonEncode({for (final e in next.entries) if (e.value.isNotEmpty) e.key: [for (final m in e.value) m.toJson()]}));
    } catch (e) {
      debugPrint('guest memos: $e');
    }
  }

  List<GuestMemo> of(String owner) => state[owner] ?? const [];

  /// [owner] にメモを足す。足せなければ理由を返す(足せたら null)。
  Future<GuestMemoRejection?> add(String owner, String text, {String cw = '', DateTime? at}) async {
    final body = text.trim();
    if (body.isEmpty) return GuestMemoRejection.empty;
    if (body.length > guestMemoMaxChars) return GuestMemoRejection.tooLong;
    await ready;
    final cur = of(owner);
    if (cur.length >= guestMemoMaxCount) return GuestMemoRejection.full;
    final now = at ?? DateTime.now();
    final memo = GuestMemo(id: 'm-${now.microsecondsSinceEpoch}', text: body, cw: cw.trim(), createdAt: now);
    await _persist({...state, owner: [memo, ...cur]});
    return null;
  }

  Future<void> remove(String owner, String id) async {
    await ready;
    await _persist({...state, owner: [for (final m in of(owner)) if (m.id != id) m]});
  }
}

final guestMemosProvider = NotifierProvider<GuestMemoStore, Map<String, List<GuestMemo>>>(GuestMemoStore.new);

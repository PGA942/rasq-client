import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'orgate_client.dart';

/// RASQ からのお知らせ 1 件 (D-656 / Central S-145 `GET /announcements`)。
@immutable
class RasqAnnouncement {
  const RasqAnnouncement({required this.id, required this.title, required this.page, this.summary = const {}, this.publishedAt, this.sample = false});

  final String id;

  /// 言語 → 文。
  final Map<String, String> title;
  final Map<String, String> summary;

  /// RRL の木(`RrlNode.fromJson` の形)。
  final Map<String, Object?> page;
  final DateTime? publishedAt;

  /// 開発者モードの見本(配られたものではない)。
  final bool sample;

  /// [tag] の言語の文。無ければ言語だけ → 英語 → 日本語 → 最初のもの。
  static String localized(Map<String, String> texts, String tag) =>
      texts[tag] ?? texts[tag.split(RegExp('[-_]')).first] ?? texts['en'] ?? texts['ja'] ?? texts.values.firstOrNull ?? '';

  /// 形の違うものは null。
  static RasqAnnouncement? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], page = raw['page'];
    if (id is! String || id.isEmpty || id.length > 80 || page is! Map || page['t'] is! String) return null;
    Map<String, String> texts(Object? v) => {
          if (v is Map)
            for (final e in v.entries)
              if (e.value is String) '${e.key}': e.value as String,
        };
    final title = texts(raw['title']);
    if (title.isEmpty) return null;
    return RasqAnnouncement(
      id: id,
      title: title,
      summary: texts(raw['summary']),
      page: (jsonDecode(jsonEncode(page)) as Map).cast<String, Object?>(),
      publishedAt: DateTime.tryParse('${raw['publishedAt']}'),
    );
  }
}

/// 配られているお知らせ。**トークンを付けずに**読む(だれが読んだかをサーバーに結びつけない)。
/// Central が無い / 古い(口が無い)/ 届かないときは空(通知の画面を止めない)。
final rasqAnnouncementsProvider = FutureProvider.autoDispose<List<RasqAnnouncement>>((ref) async {
  if (ref.watch(centralBaseUrlProvider) == null) return const [];
  final client = ref.watch(centralClientProvider);
  if (client == null) return const [];
  try {
    final res = await client.withToken(() => null).getJson('/announcements');
    return [for (final a in (res['announcements'] as List? ?? const [])) ?RasqAnnouncement.fromJson(a)];
  } catch (e) {
    debugPrint('announcements: $e');
    return const [];
  }
});

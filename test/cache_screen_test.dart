import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/settings/cache_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';

/// キャッシュの削除 (D-980): 大きさを数え、作り直せるものだけを消す(Swing の写し・新しい一時ファイルは残す)。
void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('rasq_cache_test'));
  tearDown(() => root.deleteSync(recursive: true));

  File put(String path, int bytes, {DateTime? at}) {
    final f = File('${root.path}/$path')..createSync(recursive: true);
    f.writeAsBytesSync(List.filled(bytes, 1));
    if (at != null) f.setLastModifiedSync(at);
    return f;
  }

  test('大きさは残すものを数えない。消すと中身だけ消え、残すものは残る', () async {
    final cache = Directory('${root.path}/cache');
    put('cache/a.bin', 100);
    put('cache/sub/b.bin', 50);
    final swing = put('cache/swing_p2p/copy.bin', 1000);
    expect(await cacheDirSize(cache, skip: cacheKeepNames), 150);
    expect(await clearCacheDir(cache, skip: cacheKeepNames), 150);
    expect(cache.existsSync(), isTrue);
    expect(swing.existsSync(), isTrue);
    expect(Directory('${root.path}/cache/sub').existsSync(), isFalse);
  });

  test('一時ファイルは、最近触ったものを残す(書き出しの最中)', () async {
    final tmp = Directory('${root.path}/tmp');
    final old = put('tmp/old.mp4', 10, at: DateTime.now().subtract(const Duration(hours: 1)));
    final fresh = put('tmp/exporting.mp4', 10);
    await clearCacheDir(tmp, olderThan: DateTime.now().subtract(cacheTempGrace));
    expect(old.existsSync(), isFalse);
    expect(fresh.existsSync(), isTrue);
  });

  test('大きさの表記', () {
    expect(formatCacheBytes(512), '512 B');
    expect(formatCacheBytes(1536), '1.5 KB');
    expect(formatCacheBytes(5 * 1024 * 1024), '5.0 MB');
  });

  testWidgets('画面: 種類ごとの大きさと、すべて消すの合計', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
        cacheSizesProvider.overrideWith((ref) async => {CacheKind.temp: 2048, CacheKind.appCache: 1024, CacheKind.emojiIndex: 0}),
      ],
      child: MaterialApp(
        theme: RasqTheme.light(),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CacheScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('2.0 KB'), findsOneWidget);
    expect(find.text('すべて消す(3.0 KB)'), findsOneWidget);
    for (final k in CacheKind.values) {
      expect(find.byKey(ValueKey('cache.${k.name}.clear')), findsOneWidget);
    }
  });
}

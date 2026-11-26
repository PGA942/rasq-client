import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/media/media_viewer_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-707: ダブルタップの拡大 / 縮小は 0.3 秒のアニメーション。
void main() {
  testWidgets('ダブルタップで 0.3 秒かけて 2 倍、もう一度で戻る', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final acc = fakeSession().account;
    final post = Post(id: 'z1', account: acc, author: UserSummary(id: 'u1', account: acc, displayName: 'テスター'), createdAt: DateTime(2026, 11, 26), body: '画像',
        media: [MediaItem(id: 'm1', type: MediaType.image, url: Uri.parse('https://example.test/m1.jpg'))]);
    final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': acc.key})});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => [post]))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    ProviderScope.containerOf(tester.element(find.byType(RasqApp))).read(routerProvider).push(Routes.viewer, extra: (post: post, index: 0));
    await tester.pumpAndSettle();
    final viewer = find.descendant(of: find.byType(MediaViewerScreen), matching: find.byType(InteractiveViewer));
    double scale() => tester.widget<InteractiveViewer>(viewer).transformationController!.value.getMaxScaleOnAxis();

    Future<void> doubleTap() async {
      final at = tester.getCenter(viewer);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(at);
      await tester.pump();
    }

    await doubleTap();
    await tester.pump(const Duration(milliseconds: 150));
    expect(scale(), allOf(greaterThan(1.05), lessThan(1.98)), reason: '途中');
    await tester.pump(const Duration(milliseconds: 200));
    expect(scale(), closeTo(2, 0.01));
    await tester.pumpAndSettle();
    await doubleTap();
    await tester.pumpAndSettle();
    expect(scale(), closeTo(1, 0.01));
  });
}

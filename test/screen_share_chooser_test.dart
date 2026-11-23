import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/onboarding/screen_glimpse.dart';
import 'package:rasq_client/features/onboarding/screen_share_chooser.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

class _NativeGlimpse extends DummyScreenGlimpse {
  _NativeGlimpse();
  final events$ = StreamController<GlimpseEvent>.broadcast();
  int cancels = 0;
  @override
  bool get isDummy => false;
  @override
  bool get native => true;
  @override
  Stream<GlimpseEvent> get events => events$.stream;
  @override
  Future<void> cancel() async => cancels++;
}

/// 何も開いていないときに画面の共有を始めたら、使い道を選ぶ窓 (2026-11-23)。
void main() {
  Future<(ProviderContainer, _NativeGlimpse)> pump(WidgetTester tester) async {
    final glimpse = _NativeGlimpse();
    addTearDown(glimpse.events$.close);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        screenGlimpseProvider.overrideWithValue(glimpse),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return (ProviderScope.containerOf(tester.element(find.byType(RasqApp))), glimpse);
  }

  testWidgets('受け手がいないときは使い道を選ぶ。「やめる」で共有を止める、「サーバーを探す」で読み取りの画面へ', (tester) async {
    final (_, glimpse) = await pump(tester);
    expect(glimpseListeners.value, 0);
    glimpse.events$.add(const GlimpseEvent('armed'));
    await tester.pumpAndSettle();
    expect(find.text('画面の共有を始めました'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('screenShare.chooser.stop')));
    await tester.pumpAndSettle();
    expect(glimpse.cancels, 1);
    glimpse.events$.add(const GlimpseEvent('armed'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('screenShare.chooser.find')));
    await tester.pumpAndSettle();
    // 読み取りの画面が開いている間は、その画面が受ける(窓は出さない)。
    expect(glimpseListeners.value, greaterThan(0), reason: '読み取りの画面(内容から探す)が受けている');
    glimpse.events$.add(const GlimpseEvent('armed'));
    await tester.pumpAndSettle();
    expect(find.text('画面の共有を始めました'), findsNothing);
  });
}

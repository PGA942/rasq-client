import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/navigation.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/web/content_menu.dart' show contentMenuFowId;
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-928: プロフィールの自己紹介(MFM の箱の中も)と項目のリンクも、長押しで本文のリンクと同じ FOW。
void main() {
  const bob = UserSummary(id: 'bob', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'bob'), displayName: 'ボブ');

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final plugin = FakeSnsPlugin(posts: (a) => [Post(id: 'p1', account: a, author: bob, createdAt: DateTime(2026, 12, 14), body: 'こんにちは')]);
    plugin.profiles['bob'] = const UserProfile(
      summary: bob,
      description: r'さいと $[x2 [ねこのページ](https://cat.example/home)]',
      fields: [ProfileField(name: 'Web', value: 'https://bob.example/')],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin)),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    tester.element(find.byType(Scaffold).first).pushUser(bob);
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('自己紹介の MFM の箱の中のリンクを長押し → リンクの FOW', (tester) async {
    final c = await pump(tester);
    await tester.longPress(find.textContaining('ねこのページ', findRichText: true).last);
    await tester.pumpAndSettle();
    expect(c.read(overlayManagerProvider).contains(contentMenuFowId), isTrue);
  });

  testWidgets('項目のリンクを長押し → リンクの FOW', (tester) async {
    final c = await pump(tester);
    await tester.longPress(find.byKey(const ValueKey('profile.field.0')));
    await tester.pumpAndSettle();
    expect(c.read(overlayManagerProvider).contains(contentMenuFowId), isTrue);
  });
}

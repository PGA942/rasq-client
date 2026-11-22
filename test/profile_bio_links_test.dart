import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/users/user_page_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-658: プロフィール本文のリンク・[ラベル](URL)・@メンション・#タグが、選べる本文 (D-599) の中でも押せる。
void main() {
  const hana = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'hana');
  const taro = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'taro');
  const bio = 'はなです https://hana.example/works\n友達は @taro で\n[作品](https://label.example/p) 置き場';

  final opened = <String>[];

  Future<void> pump(WidgetTester tester) async {
    opened.clear();
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') opened.add('${(call.arguments as Map)['url']}');
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const me = UserSummary(id: 'u-hana', account: hana, displayName: 'はな', bio: bio);
    const friend = UserSummary(id: 'u-taro', account: taro, displayName: 'たろう', bio: 'たろうです');
    final viewer = fakeSession().account;
    final posts = [
      Post(id: 'h1', account: viewer, author: me, createdAt: DateTime(2026, 11, 22), body: 'a'),
      Post(id: 't1', account: viewer, author: friend, createdAt: DateTime(2026, 11, 22), body: 'b'),
    ];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': viewer.key}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => posts))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    ProviderScope.containerOf(tester.element(find.byType(RasqApp))).read(routerProvider).push('/user/u-hana', extra: me);
    await tester.pumpAndSettle();
  }

  Offset centerOf(WidgetTester tester, String part) {
    final rich = find.descendant(of: find.byKey(const ValueKey('user.bio.selectable')), matching: find.byType(RichText)).first;
    final p = tester.renderObject<RenderParagraph>(rich);
    final text = p.text.toPlainText();
    final i = text.indexOf(part);
    expect(i, greaterThanOrEqualTo(0), reason: '$part in $text');
    return p.localToGlobal(p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + part.length)).first.toRect().center);
  }

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('本文の URL と [ラベル](URL) が開く (${kind.name})', (tester) async {
      await pump(tester);
      await tester.tapAt(centerOf(tester, 'hana.example/works'), kind: kind);
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(opened, ['https://hana.example/works']);
      await tester.tapAt(centerOf(tester, '作品'), kind: kind);
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(opened.last, 'https://label.example/p');
    });

    testWidgets('本文の @メンションでその人のページへ (${kind.name})', (tester) async {
      await pump(tester);
      await tester.tapAt(centerOf(tester, '@taro'), kind: kind);
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      expect(tester.widgetList<UserPageScreen>(find.byType(UserPageScreen)).length, greaterThanOrEqualTo(1));
      expect(find.textContaining('たろうです', findRichText: true), findsWidgets);
    });
  }
}

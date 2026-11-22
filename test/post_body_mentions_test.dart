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
import 'package:rasq_client/features/home/post_row.dart';
import 'package:rasq_client/features/users/user_page_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-660: 投稿の本文の @メンションを押すと、その人のページへ(TL・CW の中・選べる本文のスレッド)。
void main() {
  const hana = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'hana');
  const taro = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'taro');
  const jiro = AccountId(kind: SnsKind.misskey, instance: 'remote.test', handle: 'jiro');
  final viewer = fakeSession().account;
  const author = UserSummary(id: 'u-hana', account: hana, displayName: 'はな');
  const friend = UserSummary(id: 'u-taro', account: taro, displayName: 'たろう', bio: 'たろうです');
  const remote = UserSummary(id: 'u-jiro', account: jiro, displayName: 'じろう', bio: 'じろうです');

  Post mk(String id, UserSummary by, String body, {String? cw}) =>
      Post(id: id, account: viewer, author: by, createdAt: DateTime(2026, 11, 22), body: body, contentWarning: cw);

  Future<Post> pump(WidgetTester tester, {required String body, String? cw}) async {
    tester.view.physicalSize = const Size(420, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final target = mk('m1', author, body, cw: cw);
    final posts = [target, mk('t1', friend, 'たろうの投稿'), mk('j1', remote, 'じろうの投稿')];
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
    return target;
  }

  Offset centerOf(WidgetTester tester, String part) {
    final rich = find.descendant(of: find.byType(PostRow), matching: find.textContaining(part, findRichText: true)).hitTestable().first;
    final p = tester.renderObject<RenderParagraph>(find.descendant(of: rich, matching: find.byType(RichText), matchRoot: true).first);
    final i = p.text.toPlainText().indexOf(part);
    return p.localToGlobal(p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + part.length)).first.toRect().center);
  }

  Future<void> tap(WidgetTester tester, String part, {PointerDeviceKind kind = PointerDeviceKind.touch}) async {
    await tester.tapAt(centerOf(tester, part), kind: kind);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
  }

  String? openedUser(WidgetTester tester) {
    final pages = find.byType(UserPageScreen).evaluate();
    return pages.isEmpty ? null : (pages.last.widget as UserPageScreen).userId;
  }

  testWidgets('TL: @名前 は書いた人のサーバーの人', (tester) async {
    await pump(tester, body: '友達は @taro です');
    await tap(tester, '@taro');
    expect(openedUser(tester), 'u-taro', reason: 'タイルのタップ(スレッド)ではなく、その人のページ');
  });

  testWidgets('TL: @名前@ホスト', (tester) async {
    await pump(tester, body: 'よその @jiro@remote.test さん');
    await tap(tester, '@jiro@remote.test');
    expect(openedUser(tester), 'u-jiro');
  });

  testWidgets('CW の中', (tester) async {
    await pump(tester, body: '隠した @taro です', cw: '注意');
    await tester.tap(find.descendant(of: find.byType(PostRow), matching: find.byType(OutlinedButton)).first);
    await tester.pumpAndSettle();
    await tap(tester, '@taro');
    expect(openedUser(tester), 'u-taro');
  });

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('スレッドの選べる本文 (${kind.name})', (tester) async {
      final target = await pump(tester, body: '友達は @taro です');
      ProviderScope.containerOf(tester.element(find.byType(RasqApp))).read(routerProvider).push('/post/${target.id}', extra: target);
      await tester.pumpAndSettle();
      await tap(tester, '@taro', kind: kind);
      expect(openedUser(tester), 'u-taro');
    });
  }
}

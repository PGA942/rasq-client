import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/post/rasq_selection_area.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/dm/dm_layout.dart';
import 'package:rasq_client/features/dm/dm_room_screen.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/features/home/post_row.dart';
import 'package:rasq_client/features/post/post_detail_screen.dart';
import 'package:rasq_client/features/post/select_text_sheet.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 文字列の選択 (D-599、§5 Q6): スレッドの詳細の本文・DM は直接選べる。TL のタイルは今まで通り押すとスレッドへ、
/// 選ぶのは投稿のメニューの「テキストを選択」(本文だけのシート)から。
void main() {
  const alice = UserSummary(id: 'alice', account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'alice'), displayName: 'アリス');
  Post post(AccountId v) => Post(id: 'p1', account: v, author: alice, createdAt: DateTime(2026, 11, 18, 10), body: 'ロケットの打ち上げを見に行った');

  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (v) => [post(v)]))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
  }

  final body = find.text('ロケットの打ち上げを見に行った');

  testWidgets('TL のタイル: 直接は選ばない。本文を押すと今まで通りスレッドへ、詳細ページでは本文を選べる', (tester) async {
    await pump(tester);
    expect(body, findsOneWidget);
    expect(find.byType(SelectionArea), findsNothing, reason: 'TL のタイルは押す・長押し・スワイプと取り合うので選ばせない');

    await tester.tap(body);
    await tester.pumpAndSettle();
    expect(find.byType(PostDetailScreen), findsOneWidget);
    final selectable = find.descendant(of: find.byType(PostDetailScreen), matching: find.byKey(const ValueKey('post.body.selectable')));
    expect(selectable, findsOneWidget);
    expect(find.descendant(of: selectable, matching: body), findsOneWidget);

    // 長押しで選べる(選んだ範囲の道具が出る)。
    await tester.longPress(find.descendant(of: selectable, matching: body));
    await tester.pumpAndSettle();
    expect(find.byType(AdaptiveTextSelectionToolbar), findsOneWidget);
    expect(find.byType(PostDetailScreen), findsOneWidget, reason: '長押しで別の画面へは行かない');
  });

  testWidgets('TL のメニューの「テキストを選択」: 本文だけを選べるシート', (tester) async {
    final c = await pump(tester);
    final row = find.byType(PostRow).first;
    await tester.tap(find.descendant(of: row, matching: find.byIcon(Icons.more_horiz)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('テキストを選択'));
    await tester.pumpAndSettle();
    expect(c.read(overlayManagerProvider).contains(selectTextSheetId), isTrue);
    final area = find.byKey(const ValueKey('post.selectText.area'));
    expect(area, findsOneWidget);
    expect(find.descendant(of: area, matching: body), findsOneWidget);
    expect(find.descendant(of: area, matching: find.text('アリス')), findsNothing, reason: '本文だけ');
  });

  testWidgets('DM の新しい表示 (D-910): 長押しはアクションバーに使うので直接は選ばない。本文を押せばスレッドへ', (tester) async {
    final c = await pump(tester);
    // 流れの一覧 (D-926) を飛ばして、メッセージの並びを開く。
    c.read(routerProvider).push(Routes.dmRoom('alice', all: true));
    await tester.pumpAndSettle();
    final room = find.byType(DmRoomScreen);
    expect(find.descendant(of: room, matching: find.byKey(const ValueKey('post.body.selectable'))), findsNothing);
    final row = find.descendant(of: room, matching: find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('dm.row.')));
    expect(row, findsWidgets);
    await tester.tap(find.descendant(of: row.first, matching: find.byType(RasqRichText)).last);
    await tester.pumpAndSettle();
    expect(find.byType(PostDetailScreen), findsOneWidget);
  });

  testWidgets('DM の前の表示: 本文は直接選べ、本文を押せば今まで通りスレッドへ', (tester) async {
    final c = await pump(tester);
    await c.read(settingsAreaProvider(dmViewArea).notifier).set(dmViewLegacyKey, true);
    c.read(routerProvider).push(Routes.dmRoom('alice'));
    await tester.pumpAndSettle();
    final room = find.byType(DmRoomScreen);
    expect(room, findsOneWidget);
    final selectable = find.descendant(of: room, matching: find.byKey(const ValueKey('post.body.selectable')));
    expect(selectable, findsWidgets);
    await tester.tap(find.descendant(of: selectable.first, matching: find.byType(RichText)).first);
    await tester.pumpAndSettle();
    expect(find.byType(PostDetailScreen), findsOneWidget);
  });

  testWidgets('選んだときのメニューに「検索」と「共有」が足される (2026-11-26)', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: Center(child: RasqSelectionArea(child: Text('ねこ が すき')))),
      ),
    ));
    await tester.longPress(find.text('ねこ が すき'));
    await tester.pumpAndSettle();
    expect(find.text('検索'), findsOneWidget);
    expect(find.text('共有'), findsOneWidget, reason: '端末の既定にあればそれ、無ければ足したもの(どちらか 1 つ)');
  });
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/compose/compose_target.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart';
import 'package:rasq_client/features/home/post_row.dart';
import 'package:rasq_client/features/notifications/notifications_screen.dart';
import 'package:rasq_client/features/relational/relational_engine.dart';
import 'package:rasq_client/features/relational/relational_event_screen.dart';
import 'package:rasq_client/features/relational/relational_providers.dart';
import 'package:rasq_client/features/relational/relational_timeline_view.dart';
import 'package:rasq_client/features/swing/swing_bar.dart';
import 'package:rasq_client/features/swing/swing_models.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_ml/rasq_ml.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

class _Gateway implements MlGateway {
  final sent = <String>[];
  @override
  Future<String?> summarize(String text) async {
    sent.add(text);
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// 投稿の抜粋に CW の本文を出さない (D-653)。
void main() {
  final acc = fakeSession().account;
  final author = UserSummary(id: 'u', account: acc, displayName: 'テスター');
  const secret = '犯人はヤスダ';
  const notice = '【CW: ミステリー】';
  Post post(String id, String body, {String? cw, Post? quote}) =>
      Post(id: id, account: acc, author: author, createdAt: DateTime(2026, 11, 22), body: body, contentWarning: cw, quote: quote);
  final covered = post('cw', secret, cw: 'ミステリー');
  final text = find.textContaining(secret, findRichText: true);
  final warned = find.textContaining(notice, findRichText: true);

  Future<BuildContext> pump(WidgetTester tester, List<Post> timeline) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': acc.key})})),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => timeline))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return tester.element(find.byType(PostRow).first);
  }

  Future<void> show(WidgetTester tester, Widget child) async {
    final context = await pump(tester, [post('t', 'ふつう')]);
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: child))));
    await tester.pumpAndSettle();
  }

  testWidgets('引用された投稿', (tester) async {
    await pump(tester, [post('t', '見て', quote: covered)]);
    expect(text, findsNothing);
    expect(warned, findsOneWidget);
  });

  testWidgets('本文が無く CW だけの引用も、注意書きを出す', (tester) async {
    await pump(tester, [post('t', '見て', quote: post('empty', '', cw: 'ミステリー'))]);
    expect(warned, findsOneWidget);
  });

  testWidgets('通知の投稿の抜粋', (tester) async {
    await show(
        tester,
        NotificationTile(
            item: NotificationItem(id: 'n', account: acc, kind: NotificationKind.reaction, createdAt: DateTime(2026, 11, 22), actors: [author], post: covered, reaction: '👍')));
    expect(text, findsNothing);
    expect(warned, findsOneWidget);
  });

  for (final target in <ComposeTarget>[ComposeReply(covered), ComposeQuote(covered)]) {
    testWidgets('コンポーザーの${target is ComposeReply ? '返信先' : '引用元'}', (tester) async {
      final context = await pump(tester, [post('t', 'ふつう')]);
      unawaited(showComposer(context as WidgetRef, target));
      await tester.pumpAndSettle();
      if (target is ComposeReply) {
        await tester.tap(find.byType(EditableText).last);
        await tester.pumpAndSettle();
      }
      expect(text, findsNothing);
      expect(warned, findsOneWidget);
    });
  }

  testWidgets('コンポーザーの返信先 (Swing の返信)', (tester) async {
    await show(tester, const SwingReplyTargetPostTile(post: RasqAccountPost(id: 'r', body: secret, cw: 'ミステリー', author: RasqPostAuthor(id: 'a', handle: 'tester', displayName: 'テスター'))));
    expect(text, findsNothing);
    expect(warned, findsOneWidget);
  });

  testWidgets('コンポーザーの返信先 (Swing): 画像もぼかす', (tester) async {
    final at = DateTime(2026, 11, 22);
    await show(
        tester,
        SwingReplyTargetTile(
            swing: Swing(id: 's', author: author, kind: SwingKind.image, text: secret, cw: 'ミステリー', mediaUrl: Uri.parse('https://example.test/s.png'), createdAt: at, expiresAt: at)));
    expect(text, findsNothing);
    expect(warned, findsOneWidget);
    expect(find.byType(RasqBlurredImage), findsOneWidget);
  });

  testWidgets('関連 TL のまとまり: 見出し・キーワード・1 行', (tester) async {
    final event = ConversationEvent.root(covered)..posts.add(post('cw2', secret, cw: 'ミステリー'));
    await show(tester, RelationalEventCard(event: event));
    expect(find.textContaining('ヤスダ', findRichText: true), findsNothing);
    expect(warned, findsOneWidget);
  });

  testWidgets('関連 TL のまとまり: CW つきの投稿の引用も、見出しの材料にしない', (tester) async {
    final event = ConversationEvent.root(post('a', 'これ', quote: covered))..posts.add(post('b', 'それ', quote: covered));
    await show(tester, RelationalEventCard(event: event));
    expect(find.textContaining('ヤスダ', findRichText: true), findsNothing);
  });

  testWidgets('関連 TL のページの見出し・キーワード', (tester) async {
    final event = ConversationEvent.root(covered)..posts.add(post('cw2', secret, cw: 'ミステリー'));
    await show(tester, RelationalEventScreen(event: event));
    expect(find.textContaining('ヤスダ', findRichText: true), findsNothing);
    expect(warned, findsOneWidget);
  });

  test('関連 TL の要約に CW の本文を渡さない', () async {
    final gateway = _Gateway();
    final event = ConversationEvent.root(covered)..posts.add(post('open', '読んだ'));
    final c = ProviderContainer(overrides: [
      mlGatewayProvider.overrideWith((ref) async => gateway),
      conversationEventsProvider.overrideWithValue(AsyncData([event])),
    ]);
    addTearDown(c.dispose);
    await c.read(eventSummaryProvider(event.id).future);
    expect(gateway.sent.single, isNot(contains(secret)));
    expect(gateway.sent.single, contains('読んだ'));
    expect(gateway.sent.single, contains('ミステリー'));
  });
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/shell/header_account_button.dart' show AccountPickerPanel;
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/compose/compose_providers.dart';
import 'package:rasq_client/features/compose/account_select.dart';
import 'package:rasq_client/features/device_plans/device_plan_body.dart';
import 'package:rasq_client/features/device_plans/device_plans.dart';
import 'package:rasq_client/features/home/post_row.dart' show InlinePostFrame;
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/post/share_fow.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fake_slot_runtime.dart';
import 'support/fakes.dart';

/// 投稿の共有 FOW (D-170): ヘッダーのアカウント選択、コピー、他のアカウントで共有、
/// プラグイン(`post.share` の自動登録 → インライン FOW → `composer.open`)、DM へ共有。
Future<void> openExternalShare(WidgetTester tester) async {
  final shortcut = find.byKey(const ValueKey('post.share.external'));
  final shortcuts = find.descendant(
    of: find.byKey(const ValueKey('post.share.quickActions')),
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(shortcut, 140, scrollable: shortcuts);
  await tester.pumpAndSettle();
  await tester.tap(shortcut);
  await tester.pumpAndSettle();
}

void main() {
  const acc1 = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  const acc2 = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'second');
  AccountSession session(AccountId a) => AccountSession(account: a, pluginId: 'test.fake', token: 't', createdAt: DateTime(2026), displayName: a.handle);
  Post post(AccountId a, {String id = 'p1', String body = 'こんにちは', String? visibility}) => Post(
        id: id,
        account: a,
        author: UserSummary(id: 'u-$id', account: a, displayName: '作者 $id'),
        createdAt: DateTime(2026, 9, 11),
        body: body,
        visibility: visibility,
        url: Uri.parse('https://example.test/notes/$id'),
      );

  // 1×1 PNG(添付タイルは Image.memory なので本物の画像が要る)。
  const onePx = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
  late Map<String, FakeSlotRuntime Function()> fakes;
  final clipboard = <String>[];

  setUp(() {
    fakes = {};
    clipboard.clear();
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard.add((call.arguments as Map)['text'] as String);
      return null;
    });
  });

  Future<(ProviderContainer, PluginRegistry)> pump(WidgetTester tester, {required Post Function(AccountId) postOf}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [session(acc1).toJson(), session(acc2).toJson()], 'current': acc1.key}),
    });
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (v) => [postOf(v)]));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(registry),
        slotRuntimeLoaderProvider.overrideWithValue(fakeSlotLoader(fakes)),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return (ProviderScope.containerOf(tester.element(find.byType(RasqApp))), registry);
  }

  Future<void> openShare(WidgetTester tester) async {
    await tester.tap(find.byTooltip('共有').first);
    await tester.pumpAndSettle();
    expect(find.byKey(postShareAccountKey), findsOneWidget);
  }

  testWidgets('共有 FOW から本文の日付を使って端末の予定に登録できる', (tester) async {
    final now = DateTime.now();
    final at = DateTime(now.year, now.month, now.day + 3, 18, 30);
    final (container, _) = await pump(tester, postOf: (a) => post(a, body: '勉強会 ${at.year}年${at.month}月${at.day}日 18:30'));
    await openShare(tester);
    final entry = find.byKey(const ValueKey('post.share.devicePlan'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('候補の日時を確認してから保存してください'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final plan = (await container.read(devicePlansProvider.future)).single;
    expect(plan.at, at);
    expect(plan.body, 'https://example.test/notes/p1');
    expect(plan.link, 'https://example.test/notes/p1');

    await tester.tap(find.widgetWithText(TextButton, 'キャンセル'));
    await tester.pumpAndSettle();
    container.read(routerProvider).push(Routes.bookmarks);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bookmarks.devicePlans')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('devicePlans.months')));
    await tester.pumpAndSettle();
    final date = find.byKey(ValueKey('devicePlans.month.day.${at.year}-${at.month}-${at.day}'));
    await tester.ensureVisible(date);
    await tester.pumpAndSettle();
    await tester.tap(date);
    await tester.pumpAndSettle();
    final tile = find.byKey(ValueKey('devicePlans.entry.${plan.id}'));
    expect(tile, findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    final preview = find.descendant(of: find.byType(DevicePlanBody), matching: find.byType(InlinePostFrame));
    expect(tester.widget<InlinePostFrame>(preview).post.id, 'p1');
  });

  testWidgets('共有 FOW / 他のアプリで共有 (D-607): 見出しの左にキャンセル、外を押すと閉じる。アカウントのドロップダウンを押しても閉じない', (tester) async {
    await pump(tester, postOf: (a) => post(a));
    await openShare(tester);
    // アカウントを選ぶドロップダウン(FOW の外に出る)を開いて選んでも、共有 FOW は閉じない。
    await tester.tap(find.byKey(postShareAccountKey));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('second').last);
    await tester.pumpAndSettle();
    expect(find.byKey(postShareAccountKey), findsOneWidget);
    // 外を押すと閉じる。
    await tester.tapAt(const Offset(180, 150));
    await tester.pumpAndSettle();
    expect(find.byKey(postShareAccountKey), findsNothing);
    // 見出しのキャンセルでも閉じる。
    await openShare(tester);
    await tester.tap(find.widgetWithText(TextButton, 'キャンセル'));
    await tester.pumpAndSettle();
    expect(find.byKey(postShareAccountKey), findsNothing);
    // 他のアプリで共有も同じ。
    await openShare(tester);
    await openExternalShare(tester);
    expect(find.byKey(const ValueKey('share.external.text')), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'キャンセル'), findsOneWidget);
    // 背の高い FOW(8 割)なので、画面のいちばん上を押す。
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('share.external.text')), findsNothing);
  });

  testWidgets('共有 FOW: ヘッダーのアカウントピル、内容 / リンクのコピー、他のアカウントで共有 → そのアカウントのコンポーザーにリンク', (tester) async {
    final (c, registry) = await pump(tester, postOf: (a) => post(a, body: 'コピーされる本文'));
    await openShare(tester);
    // 公開投稿: 複数アカウントから選べる(ピルは押せる)。初期値は投稿を受け取ったアカウント。
    final pill = tester.widget<AccountSelectPill>(find.byKey(postShareAccountKey));
    expect(pill.account, acc1);
    expect(pill.onTap, isNotNull);
    await tester.ensureVisible(find.byKey(const ValueKey('post.share.copyContent')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('post.share.copyContent')));
    await tester.pumpAndSettle();
    expect(clipboard.last, 'コピーされる本文');
    await tester.ensureVisible(find.byKey(const ValueKey('post.share.copyLink')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('post.share.copyLink')));
    await tester.pumpAndSettle();
    expect(clipboard.last, 'https://example.test/notes/p1');
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first)).clearSnackBars();
    // ピル → スレッドページの < の右のアイコンと同じアカウントの選択 (D-630) で second を選ぶ → 他のアカウントで共有 → second のコンポーザー。
    await tester.tap(find.byKey(postShareAccountKey));
    await tester.pumpAndSettle();
    expect(find.byType(AccountPickerPanel), findsOneWidget, reason: 'RASQ アカウント + SNS アカウントのパネル');
    expect(find.byKey(const ValueKey('post.share.account.rasqName')), findsOneWidget);
    await tester.tap(find.text('@second@example.test'));
    await tester.pumpAndSettle();
    expect(tester.widget<AccountSelectPill>(find.byKey(postShareAccountKey)).account, acc2);
    await tester.ensureVisible(find.byKey(const ValueKey('post.share.otherAccount')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('post.share.otherAccount')));
    await tester.pumpAndSettle();
    expect(find.byKey(postShareAccountKey), findsNothing); // 共有 FOW は閉じた
    final field = tester.widget<TextField>(find.byType(TextField).last);
    expect(field.controller!.text, 'https://example.test/notes/p1');
    // コンポーザーのピルも同じ見た目で、投稿先 = second。送信すると second のセッションに投稿される。
    final composerPill = tester.widget<AccountSelectPill>(find.byType(AccountSelectPill));
    expect(composerPill.account, acc2);
    await tester.tap(find.text('送信'));
    await tester.pumpAndSettle();
    final s2 = registry.session(session(acc2)) as FakeSnsSession;
    expect(s2.lastDraft?.text, 'https://example.test/notes/p1');
    expect(c.read(currentAccountProvider), acc1);
  });

  testWidgets('非公開投稿(specified)は受け取ったアカウントだけ: ピルは固定', (tester) async {
    await pump(tester, postOf: (a) => post(a, visibility: 'specified'));
    await openShare(tester);
    final pill = tester.widget<AccountSelectPill>(find.byKey(postShareAccountKey));
    expect(pill.account, acc1);
    expect(pill.onTap, isNull);
    expect(pill.tooltip, '受け取ったアカウントだけで共有できます');
    // 末尾までスクロールして、限定公開の投稿は OS の共有シートへ出せないことを確認する。
    await tester.drag(
      find.byKey(const ValueKey('post.share.quickActions')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('post.share.external')), findsNothing);
  });

  testWidgets('他のアプリで共有 (D-603 / D-604): 共有 FOW のチップ → 文面(URL・表示名とサービス名・本文)と、投稿タイルの見本 + 帯', (tester) async {
    await pump(tester, postOf: (a) => post(a, body: '外へ共有する本文'));
    await openShare(tester);
    await openExternalShare(tester);
    expect(find.byKey(postShareAccountKey), findsNothing, reason: '共有 FOW は閉じて、他のアプリの FOW へ');
    expect(tester.widget<Text>(find.byKey(const ValueKey('share.external.text'))).data,
        'https://example.test/notes/p1\n作者 p1 さんはMisskeyを利用しています。\n「外へ共有する本文」');
    // 見本 (D-612): 投稿タイルの左端に QR(Central 未設定のこのテストでは無し)、アクションバーの右端に Share by、共有のボタンは無し。
    final card = find.byKey(const ValueKey('share.external.card'));
    expect(card, findsOneWidget);
    final shareBy = find.descendant(of: card, matching: find.byKey(const ValueKey('share.external.shareBy')));
    expect(shareBy, findsOneWidget);
    expect(find.descendant(of: card, matching: find.byTooltip('共有')), findsNothing);
    final reply = tester.getRect(find.descendant(of: card, matching: find.byTooltip('返信')).first);
    expect(tester.getRect(shareBy).left, greaterThan(reply.right), reason: 'ボタンの右、バーの右端');
    expect((tester.getRect(shareBy).center.dy - reply.center.dy).abs(), lessThan(24), reason: 'アクションバーと同じ行');
  });

  testWidgets('プラグイン (§2.8): post.share を宣言しただけで並ぶ → post.share {post, account, link} → 子 FOW がインライン → composer.open でコンポーザー(文面 + 画像)→ 閉じると post.share.close', (tester) async {
    late FakeSlotRuntime rt;
    fakes['share'] = () => rt = FakeSlotRuntime(
          manifest: {'id': 't.share', 'name': '共有テンプレート', 'version': '0.1.0', 'kind': 'action', 'description': '文面を整える', 'slots': ['post.share'], 'permissions': ['fow.widget']},
          handler: (self, fn, args) {
            if (fn == 'post.share') {
              self.openFow('share-template', {'t': 'Column', 'k': 'root', 'c': [
                {'t': 'Text', 'k': 'hint', 'p': {'text': '文面: ${args['link']}'}},
                {'t': 'Button', 'k': 'go', 'p': {'label': 'コンポーザーへ'}, 'on': {'tap': 'go'}},
              ]}, title: '共有テンプレート');
              return {};
            }
            if (fn == 'go') {
              self.hostFn('composer.open', {'token': self.calls.firstWhere((x) => x.$1 == 'post.share').$2['token'], 'text': '「こんにちは」\nhttps://example.test/notes/p1', 'mediaB64': onePx, 'mimeType': 'image/png', 'name': 'card.png'});
              return {};
            }
            return {};
          },
        );
    final (c, _) = await pump(tester, postOf: (a) => post(a));
    // composer.open / astell.share / mute.add / url.open はサイドロードの制限モード (D-308) で閉じるので、審査済み(ストア)として登録する。
    final p = await c.read(slotPluginsProvider.notifier).register('store:t.share', bytes: Uint8List.fromList('share'.codeUnits));
    expect(p, isNotNull);
    expect(p!.manifest.appFns, containsAll(['composer.open', 'astell.share']));
    await tester.pumpAndSettle();
    await openShare(tester);
    // 権限(マニフェスト)から自動で並ぶ。
    expect(find.byKey(const ValueKey('post.share.plugin.t.share')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('post.share.plugin.t.share')));
    await tester.pumpAndSettle();
    final call = rt.calls.where((x) => x.$1 == 'post.share').single.$2;
    expect(call['link'], 'https://example.test/notes/p1');
    expect((call['post'] as Map)['url'], 'https://example.test/notes/p1');
    expect((call['post'] as Map)['body'], 'こんにちは');
    expect(call['account'], {'sns': 'misskey', 'instance': 'example.test', 'handle': 'tester'});
    // プラグインの FOW は共有 FOW の子(インライン)。
    final manager = c.read(overlayManagerProvider);
    final entry = manager.entries.where((e) => e.id == 'fow.slot.t.share.share-template').single;
    expect(entry.ownerId, postShareFowId);
    expect(find.text('文面: https://example.test/notes/p1'), findsOneWidget);
    // composer.open → 共有 FOW(と子)が閉じ、選んだアカウントのコンポーザーに文面と画像。
    await tester.tap(find.text('コンポーザーへ'));
    await tester.pumpAndSettle();
    expect(find.byKey(postShareAccountKey), findsNothing);
    expect(manager.entries.where((e) => e.id.startsWith('fow.slot.')), isEmpty);
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, '「こんにちは」\nhttps://example.test/notes/p1');
    expect(find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage), findsOneWidget);
    expect(rt.calls.where((x) => x.$1 == 'post.share.close').single.$2['token'], call['token']);
    // 下書きは添付も持つ (D-174): 閉じて下書き FOW から開き直しても画像が消えない(自動では入らない、D-177)。
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage), findsNothing);
    await openHomeComposer(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('下書き'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('drafts.item.${c.read(composeDraftsProvider.notifier).list.single.id}')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, '「こんにちは」\nhttps://example.test/notes/p1');
    expect(find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage), findsOneWidget);
  });

  testWidgets('DM へ共有: 選んだアカウントの DM 相手を選ぶ → DM コンポーザーにリンク', (tester) async {
    final (_, registry) = await pump(tester, postOf: (a) => post(a));
    await openShare(tester);
    await tester.tap(find.byKey(const ValueKey('post.share.dm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('post.share.dm.u-p1')));
    await tester.pumpAndSettle();
    expect(find.byKey(postShareAccountKey), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, 'https://example.test/notes/p1');
    await tester.tap(find.text('送信'));
    await tester.pumpAndSettle();
    final s1 = registry.session(session(acc1)) as FakeSnsSession;
    expect(s1.lastDm?.text, 'https://example.test/notes/p1');
  });
}

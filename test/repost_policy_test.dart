import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/orgate_client.dart' show centralBaseUrlProvider;
import 'package:rasq_client/features/compose/post_image_fow.dart';
import 'package:rasq_client/features/post/repost_policy.dart';
import 'package:rasq_client/features/post/share_out.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 使用・転載禁止の表記 (D-646): プロフィールか固定投稿にあれば、画像選択の候補に出さず、他のアプリへ画像付きで共有しない。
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
  group('表記', () {
    for (final s in [
      '無断転載禁止',
      '無断転載は禁止です',
      '転載禁止',
      '⚠️転載・自作発言・AI学習 禁止⚠️',
      '画像の転載はご遠慮ください',
      '転載しないでください',
      '再配布不可',
      '再アップはやめてください',
      '転載NG',
      '転載❌',
      '転載🙅‍♀️',
      '禁転載',
      '転 載 禁 止',
      '無断使用、無断転載',
      '転載は許可していません',
      '転載は要許可',
      'Do not repost my art',
      'DON’T REPOST',
      'no reposts',
      '#norepost',
      'Do not use, edit, or repost',
      'Reposting is not allowed',
      '禁止转载',
      '未經授權請勿轉載',
      '무단전재 금지',
      '불펌 금지',
    ]) {
      test('禁止と読む: $s', () => expect(prohibitsReposting(s), isTrue));
    }

    for (final s in [
      '',
      'こんにちは',
      '転載OK',
      '転載歓迎',
      '転載可、AI学習禁止',
      '転載は自由です。荒らしは禁止',
      '転載元を明記しています',
      '無断転載OK',
      '無断転載歓迎',
      '転載は禁止していません',
      'AI学習禁止',
      'フォロー禁止',
      'Reposts are welcome',
      'reposts ≠ endorsement',
      'I know reposts are common',
    ]) {
      test('禁止と読まない: $s', () => expect(prohibitsReposting(s), isFalse));
    }
  });

  group('使用の禁止', () {
    for (final s in [
      // ユーザーの「使用/転載を禁止する、的な文面」(2026-11-22)。
      '使用禁止',
      '使用を禁止する',
      '画像の使用を禁止します',
      'イラストの使用はご遠慮ください',
      '無断使用',
      '利用禁止',
      '二次利用禁止',
      'アイコン使用禁止',
      '無断でのご使用はお控えください',
      'do not use my art',
      'no use without permission',
      '禁止使用',
      '사용 금지',
      // 書き方の揺れ。
      '⚠️使用禁止⚠️',
      '#使用禁止',
      '【注意】使用禁止',
      'はな@使用禁止',
      'はな 使用禁止',
      '絵描きです 使用禁止',
      '使 用 禁 止',
      '画像の使用: 禁止',
      '写真の使用不可',
      '作品の利用は固くお断りします',
      '画像の使用を禁じます',
      '使用を禁ずる',
      '使用厳禁',
      '使用NG',
      '画像使用🙅',
      'イラストを使用しないでください',
      '勝手に使わないで',
      '私の絵を使わないでください',
      'アイコンやヘッダーへの使用禁止',
      '使用・転用・加工禁止',
      '使用、AI学習禁止',
      'AI学習・無断使用禁止',
      'AI学習禁止 使用禁止',
      '商用利用・無断使用禁止',
      '転載OK、画像の使用は禁止',
      '流用禁止',
      '画像の流用はおやめください',
      '使用/転載を禁止する',
      'Do not use.',
      "Don't use my artworks",
      'Please do not use any of my images',
      'No unauthorized use',
      'Use of my work is prohibited',
      'My art may not be used',
      '请勿使用我的图片',
      '圖片禁止使用',
      '未经许可禁止使用',
      '그림 사용 금지',
      '무단 사용 금지',
      '이미지 사용하지 마세요',
    ]) {
      test('禁止と読む: $s', () => expect(prohibitsReposting(s), isTrue));
    }

    for (final s in [
      '使用OK',
      '使用可',
      '使用可能',
      '利用歓迎',
      '画像の使用は自由です',
      '使用OK、AI学習禁止',
      '使用可、AI学習禁止',
      '使用・転載OK、AI学習禁止',
      '無断使用OK',
      '無断使用可',
      '無断使用・転載OK',
      '使用は禁止していません',
      '使用禁止ではありません',
      // AI の学習だけの断りは別の話。
      'AI学習禁止',
      'AI学習への使用禁止',
      'AI 学習への使用は禁止',
      'AI学習への使用・利用禁止',
      'AI学習への無断使用禁止',
      'AI学習への転用禁止',
      '生成AIでの利用禁止',
      '画像をAI学習に使用することを禁止します',
      'イラストを使用したAI学習は禁止',
      '「AI学習」への使用禁止',
      'AI学習(生成を含む)への使用禁止',
      'AI使用禁止',
      'Do not use my art for AI training',
      "Don't use my images to train AI",
      'Do not use for AI',
      '禁止使用我的图片训练AI',
      'AI 학습 사용 금지',
      // 商用だけの断り。
      '商用利用禁止',
      'No commercial use',
      // 作品と関係の無い「使用」。
      '翻訳機使用',
      '翻訳機を使用しています',
      '翻訳機使用禁止',
      '敬語使用禁止',
      '敬語 使用禁止',
      'タメ口・絵文字使用禁止',
      '絵文字の使用はご遠慮ください',
      '敬語は使わないで',
      'フラッシュ使用禁止',
      'チートツールの使用禁止',
      '使用ソフト: クリスタ、フォロー禁止',
      '使用機材はiPad、荒らし禁止',
      '使用言語: 日本語。政治の話は禁止',
      '利用規約を守ってください',
      '未成年の利用禁止',
      '画像使用時はクレジット必須',
      'ご利用ありがとうございます',
      "Don't use Google Translate",
      'Please do not use tone indicators',
      "It's no use.",
      'I use Procreate, no politics',
      '禁止使用翻译器',
      '번역기 사용 금지',
    ]) {
      test('禁止と読まない: $s', () => expect(prohibitsReposting(s), isFalse));
    }
  });

  const viewer = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  UserSummary person(String id) => UserSummary(id: id, account: AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: id), displayName: '人 $id');
  Post post(String id, UserSummary author, {Post? quote}) =>
      Post(id: id, account: viewer, author: author, createdAt: DateTime(2026, 11, 22), body: '本文 $id', visibility: 'public', quote: quote);

  final free = person('free'), bio = person('bio'), pin = person('pin'), field = person('field'), down = person('down'), gone = person('gone');

  Future<(ProviderContainer, FakeSnsPlugin)> pump(WidgetTester tester, List<Post> posts, {List<({String text, Uint8List? png})>? sent}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    final plugin = FakeSnsPlugin(posts: (_) => posts)
      ..profiles.addAll({
        'free': UserProfile(summary: free, description: '絵を描きます。リンクはご自由に'),
        'bio': UserProfile(summary: bio, description: '絵を描きます。無断転載禁止'),
        'pin': UserProfile(summary: pin, pinnedPosts: [post('pinned', pin).copyWith(body: 'お願い: 画像の転載はご遠慮ください')]),
        'field': UserProfile(summary: field, fields: const [ProfileField(name: '転載', value: '禁止')]),
        'gone': UserProfile(summary: gone, pinnedPostsUnavailable: true),
      })
      ..failingUsers.add('down');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin)),
        centralBaseUrlProvider.overrideWithValue(Uri.parse('https://rasq.example/api/v1')),
        if (sent != null) externalSharerProvider.overrideWithValue(({required String text, Uint8List? png, Rect? origin}) async => sent.add((text: text, png: png))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return (ProviderScope.containerOf(tester.element(find.byType(RasqApp))), plugin);
  }

  testWidgets('判定: プロフィール・項目・固定投稿・引用元。取れなければ「分からない」', (tester) async {
    final (container, plugin) = await pump(tester, [post('a', free)]);
    final policy = container.read(repostPolicyProvider);
    Future<RepostVerdict> of(Post p) async => (await tester.runAsync(() => policy.ofPost(p)))!;
    expect(await of(post('1', free)), RepostVerdict.allowed);
    expect(await of(post('2', bio)), RepostVerdict.prohibited);
    expect(await of(post('3', pin)), RepostVerdict.prohibited);
    expect(await of(post('4', field)), RepostVerdict.prohibited);
    expect(await of(post('5', free, quote: post('q', bio))), RepostVerdict.prohibited, reason: '引用元の人の画像も写る');
    expect(await of(post('6', down)), RepostVerdict.unknown, reason: 'プロフィールを取れない');
    expect(await of(post('7', gone)), RepostVerdict.unknown, reason: '固定投稿を取れない');
    // 自分の投稿は聞きに行かない。
    plugin.failingUsers.add('me');
    expect(await of(post('8', const UserSummary(id: 'me', account: viewer, displayName: '自分'))), RepostVerdict.allowed);
    // 分からなかったものは覚えない(取れるようになれば通る)。
    plugin.failingUsers.remove('down');
    plugin.profiles['down'] = UserProfile(summary: down);
    expect(await of(post('6', down)), RepostVerdict.allowed);
  });

  testWidgets('画像選択の候補に、転載禁止の人・確かめられなかった人を出さない', (tester) async {
    await pump(tester, [post('a', free), post('b', bio), post('c', pin), post('d', down), post('e', free, quote: post('q', field))]);
    late WidgetRef widgetRef;
    await tester.pump();
    final element = tester.element(find.byType(RasqApp));
    widgetRef = element as WidgetRef;
    unawaited(showPostImageFow(widgetRef));
    await tester.pumpAndSettle();
    Finder candidate(String id) => find.byKey(ValueKey('postImage.post.$id'));
    expect(candidate('a'), findsOneWidget);
    for (final id in ['b', 'c', 'd', 'e']) {
      expect(candidate(id), findsNothing, reason: id);
    }
    expect(find.byKey(const ValueKey('postImage.repostProhibited')), findsOneWidget);
    expect(find.byKey(const ValueKey('postImage.repostUnknown')), findsOneWidget);
  });

  testWidgets('他のアプリへ: 禁止なら画像は出せず、文字だけ(RASQ の Web クライアントのリンク)', (tester) async {
    final sent = <({String text, Uint8List? png})>[];
    await pump(tester, [post('abc123', bio)], sent: sent);
    await tester.tap(find.byTooltip('共有').first);
    await tester.pumpAndSettle();
    await openExternalShare(tester);
    expect(find.byKey(const ValueKey('share.external.card')), findsNothing, reason: '画像の見本も作らない');
    expect(find.byKey(const ValueKey('share.external.blocked')), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('share.external.share'))).onPressed, isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('share.external.textOnly')));
    await tester.tap(find.byKey(const ValueKey('share.external.textOnly')));
    await tester.pumpAndSettle();
    expect(sent.single.png, isNull);
    expect(sent.single.text.split('\n').first, 'https://rasq.example/app/open#p/misskey/example.test/abc123');
  });

  testWidgets('他のアプリへ: 禁止でなければ画像も出せる。文字だけのときはリンクが替わる', (tester) async {
    final sent = <({String text, Uint8List? png})>[];
    await pump(tester, [post('abc124', free)], sent: sent);
    await tester.tap(find.byTooltip('共有').first);
    await tester.pumpAndSettle();
    await openExternalShare(tester);
    expect(find.byKey(const ValueKey('share.external.card')), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('share.external.share'))).onPressed, isNotNull);
    await tester.ensureVisible(find.byKey(const ValueKey('share.external.textOnly')));
    await tester.tap(find.byKey(const ValueKey('share.external.textOnly')));
    await tester.pumpAndSettle();
    expect(sent.single.text.split('\n').first, 'https://rasq.example/app/open#p/misskey/example.test/abc124');
  });

  testWidgets('他のアプリへ: 確かめられなければ画像は出せない。やり直して取れれば出せる', (tester) async {
    final (_, plugin) = await pump(tester, [post('abc125', down)]);
    await tester.tap(find.byTooltip('共有').first);
    await tester.pumpAndSettle();
    await openExternalShare(tester);
    expect(find.byKey(const ValueKey('share.external.card')), findsNothing);
    plugin.failingUsers.clear();
    plugin.profiles['down'] = UserProfile(summary: down);
    await tester.tap(find.byKey(const ValueKey('share.external.recheck')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('share.external.card')), findsOneWidget);
  });
}

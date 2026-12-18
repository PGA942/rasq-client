import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/post/share_out.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show settingsAreaProvider;
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

/// 他のアプリへの共有 (D-603 / D-604): 文面の形と、帯を付けた画像。OS の共有シートは差し替えて、渡した中身だけを見る。
void main() {
  const acct = AccountId(kind: SnsKind.misskey, instance: 'misskey.example', handle: 'me');
  const author = UserSummary(id: 'u1', account: AccountId(kind: SnsKind.misskey, instance: 'misskey.example', handle: 'misasagi'), displayName: '333g(みささぎ)');
  Post post({String body = 'こんにちは', String? cw, String? visibility}) =>
      Post(id: 'n1', account: acct, author: author, createdAt: DateTime(2026, 11, 19), body: body, contentWarning: cw, visibility: visibility);

  group('文面 (D-603)', () {
    test('URL・表示名とサービス名・本文(「」)の 3 行。本文が無ければ 2 行', () {
      final url = Uri.parse('https://misskey.example/notes/n1');
      expect(externalShareText(url: url, displayName: 'みささぎ', service: 'Misskey', body: '今日はいい天気'),
          'https://misskey.example/notes/n1\nみささぎ さんはMisskeyを利用しています。\n「今日はいい天気」');
      expect(externalShareText(url: url, displayName: 'みささぎ', service: 'Misskey', body: '  '), 'https://misskey.example/notes/n1\nみささぎ さんはMisskeyを利用しています。');
    });

    test('長い本文は切る(文字の単位で)。CW のある投稿は本文の代わりに CW', () {
      final long = 'あ' * 150;
      final t = externalPostShareText(post(body: long));
      expect(t.split('\n').last, '「${'あ' * externalShareBodyMax}…」');
      expect(externalPostShareText(post(body: '中身', cw: 'ネタバレ')).split('\n').last, '「[CW] ネタバレ」');
      expect(externalPostShareText(post()).split('\n')[1], '333g(みささぎ) さんはMisskeyを利用しています。');
    });

    test('プロフィールは 2 行(プロフィールの URL・表示名とサービス名)', () {
      const bsky = UserSummary(id: 'did:plc:x', account: AccountId(kind: SnsKind.bluesky, instance: 'bsky.social', handle: 'detaerror.bsky.social'), displayName: 'みささぎ06');
      expect(externalProfileShareText(UserProfile(summary: bsky, profileUrl: Uri.parse('https://bsky.app/profile/detaerror.bsky.social'))),
          'https://bsky.app/profile/detaerror.bsky.social\nみささぎ06 さんはBlueskyを利用しています。');
    });

    test('サービス名は SNS の種類。限定公開の投稿は外へ出さない', () {
      expect(externalServiceName(SnsKind.bluesky), 'Bluesky');
      expect(externalServiceName(SnsKind.mastodon), 'Mastodon');
      expect(canShareExternally(post()), isTrue);
      expect(canShareExternally(post(visibility: 'followers')), isFalse);
      expect(canShareExternally(post(visibility: 'specified')), isFalse);
      expect(canShareExternally(post(visibility: 'direct')), isFalse);
    });

    test('QR の中身', () {
      expect(shareQrUrl(Uri.parse('https://rasq.example/api/v1')).toString(), 'https://rasq.example/');
      expect(shareQrUrl(null), isNull);
      // プロフィールの QR はその人のインスタンスのページ (D-763)。
      const hana = UserSummary(id: 'u', account: AccountId(kind: SnsKind.misskey, instance: 'misskey.example', handle: 'hana'), displayName: 'はな');
      expect(profileShareQrUrl(const UserProfile(summary: hana)), Uri.https('misskey.example', '/@hana'));
      expect(profileShareQrUrl(UserProfile(summary: hana, profileUrl: Uri.parse('https://other.example/@hana'))), Uri.parse('https://other.example/@hana'));
    });
  });

  group('画像と帯 (D-604)', () {
    Future<List<({String text, Uint8List? png})>> pump(WidgetTester tester, {Uri? central, bool promo = false}) async {
      final sent = <({String text, Uint8List? png})>[];
      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
          centralBaseUrlProvider.overrideWithValue(central),
          externalSharerProvider.overrideWithValue(({required String text, Uint8List? png, Rect? origin}) async => sent.add((text: text, png: png))),
        ],
        child: MaterialApp(
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ExternalShareBody(text: '本文', preview: (qr) => SizedBox(height: 200, child: Row(children: [if (qr != null) ShareQr(url: qr), const Expanded(child: ColoredBox(color: Colors.blue))])), promo: promo, onDone: () {})),
        ),
      ));
      await tester.pumpAndSettle();
      return sent;
    }

    Future<ui.Image> decode(WidgetTester tester, Uint8List png) async => (await tester.runAsync(() async => (await (await ui.instantiateImageCodec(png)).getNextFrame()).image))!;

    testWidgets('見本に Central の QR を渡し、共有すると文面と見本の画像を渡す(3 倍で書き出す)', (tester) async {
      final sent = await pump(tester, central: Uri.parse('https://rasq.example/api/v1'));
      expect(find.byKey(const ValueKey('share.external.qr')), findsOneWidget);
      expect(tester.widget<ShareQr>(find.byType(ShareQr)).url.toString(), 'https://rasq.example/');
      final preview = tester.getSize(find.ancestor(of: find.byKey(const ValueKey('share.external.qr')), matching: find.byType(RepaintBoundary)).first);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('share.external.share')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(sent.single.text, '本文');
      final im = await decode(tester, sent.single.png!);
      expect(im.width, (preview.width * 3).round());
      expect(im.height, (preview.height * 3).round());
    });

    testWidgets('帯の切り替えは押せない(いまは外せない、D-612)。Central が未設定なら QR は付かない。文字だけも送れる', (tester) async {
      final sent = await pump(tester);
      expect(find.byKey(const ValueKey('share.external.qr')), findsNothing);
      expect(find.text('RASQ サーバーが未設定なので、QR は付きません'), findsOneWidget);
      final band = tester.widget<SwitchListTile>(find.byKey(const ValueKey('share.external.band')));
      expect(band.value, isTrue);
      expect(band.onChanged, isNull);
      await tester.tap(find.byKey(const ValueKey('share.external.textOnly')));
      await tester.pumpAndSettle();
      expect(sent.single.png, isNull);
    });

    testWidgets('宣伝文の帯 (D-978): RASQ アカウントの共有だけ切り替えが出て、入れると見本の下に対応済みの SNS の印と宣伝文。選んだものを覚える', (tester) async {
      await pump(tester);
      expect(find.byKey(const ValueKey('share.external.promo')), findsNothing);
      await pump(tester, promo: true);
      expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('share.external.promo'))).value, isFalse);
      expect(find.byKey(const ValueKey('share.external.promoBand')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('share.external.promo')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('share.external.promoBand')), findsOneWidget);
      expect(find.text('ばらばらのSNSを、ひとつの広場に。'), findsOneWidget);
      for (final k in [SnsKind.bluesky, SnsKind.misskey, SnsKind.mastodon]) {
        expect(find.descendant(of: find.byKey(const ValueKey('share.external.promoBand')), matching: find.byKey(ValueKey('sns.mark.${k.name}'))), findsOneWidget);
      }
      // 帯は書き出す範囲(RepaintBoundary)の中。
      expect(find.ancestor(of: find.byKey(const ValueKey('share.external.promoBand')), matching: find.byType(RepaintBoundary)), findsWidgets);
      final c = ProviderScope.containerOf(tester.element(find.byType(ExternalShareBody)));
      expect(c.read(settingsAreaProvider(externalShareArea)).value?[externalSharePromoKey], isTrue);
    });

    Future<void> pumpCard(WidgetTester tester, Widget card) async {
      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())],
        child: MaterialApp(
          theme: RasqTheme.dark(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SingleChildScrollView(child: card)),
        ),
      ));
      await tester.pumpAndSettle();
    }

    const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'hana');

    testWidgets('プロフィールの見本 (D-631): 低いヘッダーにアイコンを半分めり込ませ、QR も同じ中心線。名前はアイコンの下、フォローの行は無い', (tester) async {
      const profile = UserProfile(
        summary: UserSummary(id: 'u1', account: acc, displayName: 'はな'),
        description: '自己紹介です',
        location: '東京',
        followingCount: 12,
        followersCount: 34,
      );
      await pumpCard(tester, ProfileShareCard(profile: profile, qr: Uri.parse('https://rasq.example/')));
      final card = tester.getRect(find.byKey(const ValueKey('share.external.profileCard')));
      final banner = tester.getRect(find.byKey(const ValueKey('share.external.profileBanner')));
      expect(banner.height, ProfileShareCard.bannerHeight, reason: 'ヘッダーを低く(前は 120)');
      final avatar = tester.getRect(find.byKey(const ValueKey('share.external.profileAvatar')));
      expect(avatar.center.dy, closeTo(banner.bottom, 1), reason: 'アイコンを半分めり込ませる');
      final qr = tester.getRect(find.byKey(const ValueKey('share.external.qr')));
      expect(qr.center.dy, closeTo(avatar.center.dy, 1), reason: 'QR も同じ中心線');
      expect(qr.center.dx, greaterThan(card.center.dx), reason: '右端');
      final name = tester.getRect(find.byKey(const ValueKey('share.external.profileName')));
      expect(name.top, greaterThanOrEqualTo(avatar.bottom - 1), reason: '名前はアイコンの下');
      expect(tester.widget<Text>(find.text('はな')).style?.color, Colors.black, reason: 'テーマが暗くても白地に黒い字');
      final shareBy = tester.getRect(find.byKey(const ValueKey('share.external.shareBy')));
      expect(shareBy.right, greaterThan(card.center.dx), reason: '右寄せ');
      expect(find.text('東京'), findsNothing, reason: '場所などは出さない');
      expect(find.text('自己紹介です'), findsOneWidget);
      expect(find.text('34'), findsNothing, reason: 'フォロー中 / フォロワーの行は消した');
      expect(find.text('12'), findsNothing);
    });

    testWidgets('自己紹介は 3 行まで。3 行目の終わりは「…」、同じ行の右端に Share by', (tester) async {
      final long = List.filled(40, '長い自己紹介の文').join();
      await pumpCard(tester, ProfileShareCard(profile: UserProfile(summary: const UserSummary(id: 'u1', account: acc, displayName: 'はな'), description: long)));
      final last = find.byKey(const ValueKey('share.external.bioLast'));
      expect(last, findsOneWidget);
      final t = tester.widget<Text>(last);
      expect(t.maxLines, 1);
      expect(t.overflow, TextOverflow.ellipsis);
      final bio = tester.getRect(find.byKey(const ValueKey('share.external.bio')));
      final lineH = tester.getSize(last).height;
      expect(bio.height, lessThan(lineH * 3.6), reason: '3 行まで');
      final shareBy = tester.getRect(find.byKey(const ValueKey('share.external.shareBy')));
      expect((shareBy.center.dy - tester.getRect(last).center.dy).abs(), lessThan(lineH), reason: '3 行目と同じ行');
      expect(shareBy.left, greaterThan(tester.getRect(last).right - 1), reason: '字の右');
    });

    testWidgets('投稿の見本 (D-631): QR はアイコンの下(前はタイルの左端)', (tester) async {
      final post = Post(id: 'p1', account: acc, author: const UserSummary(id: 'u1', account: acc, displayName: 'はな'), createdAt: DateTime(2026, 11, 21), body: '本文');
      await pumpCard(tester, PostShareCard(post: post, actions: const [], qr: Uri.parse('https://rasq.example/')));
      final avatar = tester.getRect(find.byType(RasqAvatar).first);
      final qr = tester.getRect(find.byKey(const ValueKey('share.external.qr')));
      expect(qr.top, greaterThanOrEqualTo(avatar.bottom), reason: 'アイコンの下');
      expect((qr.center.dx - avatar.center.dx).abs(), lessThan(8), reason: 'アイコンの列');
      expect(tester.getRect(find.text('本文')).left, greaterThan(qr.right), reason: '本文は右の列のまま');
    });

    testWidgets('メディアの見本 (D-631): アカウントのタイル + Share by だけ(本文・QR は出さない)', (tester) async {
      final post = Post(
        id: 'p1',
        account: acc,
        author: const UserSummary(id: 'u1', account: acc, displayName: 'はな'),
        createdAt: DateTime(2026, 11, 21),
        body: '出さない本文',
        media: [MediaItem(id: 'm1', type: MediaType.image, url: Uri.parse('https://example.test/a.png'))],
      );
      await pumpCard(tester, MediaShareCard(post: post, media: post.media.first));
      expect(find.byKey(const ValueKey('share.external.mediaAccount')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('share.external.mediaAccount')), matching: find.text('はな')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('share.external.mediaAccount')), matching: find.byKey(const ValueKey('share.external.shareBy'))), findsOneWidget);
      expect(find.text('出さない本文'), findsNothing);
      expect(find.byKey(const ValueKey('share.external.qr')), findsNothing);
    });
  });
}

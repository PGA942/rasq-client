import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/post/share_out.dart';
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
    });
  });

  group('画像と帯 (D-604)', () {
    Future<List<({String text, Uint8List? png})>> pump(WidgetTester tester, {Uri? central}) async {
      final sent = <({String text, Uint8List? png})>[];
      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
          centralBaseUrlProvider.overrideWithValue(central),
          externalSharerProvider.overrideWithValue(({required String text, Uint8List? png}) async => sent.add((text: text, png: png))),
        ],
        child: MaterialApp(
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ExternalShareBody(text: '本文', preview: (qr) => SizedBox(height: 200, child: Row(children: [if (qr != null) ShareQr(url: qr), const Expanded(child: ColoredBox(color: Colors.blue))])), onDone: () {})),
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

    testWidgets('プロフィールの見本 (D-612): ヘッダーの右に QR、アイコンの横に名前(白地)、左下に Share by。場所などは出さない', (tester) async {
      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'hana');
      const profile = UserProfile(
        summary: UserSummary(id: 'u1', account: acc, displayName: 'はな'),
        description: '自己紹介です',
        location: '東京',
        followingCount: 12,
        followersCount: 34,
      );
      await tester.pumpWidget(MaterialApp(
        theme: RasqTheme.dark(),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: ProfileShareCard(profile: profile, qr: Uri.parse('https://rasq.example/')))),
      ));
      await tester.pumpAndSettle();
      final card = tester.getRect(find.byKey(const ValueKey('share.external.profileCard')));
      final qr = tester.getRect(find.byKey(const ValueKey('share.external.qr')));
      expect(qr.top, lessThan(card.top + 120), reason: 'ヘッダーの中');
      expect(qr.center.dx, greaterThan(card.center.dx), reason: 'ヘッダーの右');
      final avatar = tester.getRect(find.byType(RasqAvatar));
      final name = tester.getRect(find.byKey(const ValueKey('share.external.profileName')));
      expect(name.left, greaterThan(avatar.right), reason: 'アイコンの横');
      expect((name.center.dy - avatar.center.dy).abs(), lessThan(avatar.height / 2));
      expect(tester.widget<Text>(find.text('はな')).style?.color, Colors.black, reason: 'テーマが暗くても白地に黒い字');
      final shareBy = tester.getRect(find.byKey(const ValueKey('share.external.shareBy')));
      expect(shareBy.left, lessThan(card.center.dx), reason: '左下');
      expect(shareBy.bottom, closeTo(card.bottom, 12));
      expect(find.text('東京'), findsNothing, reason: '場所などは出さない');
      expect(find.text('自己紹介です'), findsOneWidget);
      expect(find.text('34'), findsOneWidget);
    });
  });
}

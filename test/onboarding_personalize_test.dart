import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/rasq_consent.dart' show RasqAgeBand;
import 'package:rasq_client/features/onboarding/discover_history.dart';
import 'package:rasq_client/features/onboarding/onboarding_demo_art.dart';
import 'package:rasq_client/features/onboarding/onboarding_personalize.dart';
import 'package:rasq_client/features/onboarding/onboarding_personalize_screen.dart';
import 'package:rasq_client/features/onboarding/showcase_genres.dart';
import 'package:rasq_client/features/search/search_cdn.dart';
import 'package:rasq_client/features/settings/anti_carry.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show settingsAreaProvider;
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;

/// D-831〜D-835: ログインのあとのオンボーディング(Anti-Carry Mode をアカウントごとに / 好きなジャンル / おすすめのコミュニティ)と、
/// デモの素材の絵。
void main() {
  const io = AccountId(kind: SnsKind.misskey, instance: 'misskey.io', handle: 'me');
  const social = AccountId(kind: SnsKind.mastodon, instance: 'mastodon.social', handle: 'me');
  const sky = AccountId(kind: SnsKind.bluesky, instance: 'bsky.social', handle: 'me.bsky.social');
  AccountSession session(AccountId a) => AccountSession(account: a, pluginId: 'p.${a.kind.name}', token: 't', createdAt: DateTime(2026, 12, 6), displayName: a.handle);

  final cdn = SearchCdnInfo.fromJson(Uri.parse('https://cdn.example'), {
    'protocol': 'rasq-search-cdn/1',
    'sns': [
      {'kind': 'misskey', 'hosts': ['*']},
      {'kind': 'mastodon', 'hosts': ['mstdn.example']},
    ],
  })!;

  group('Anti-Carry Mode の既定 (D-832)', () {
    test('載っているサーバーのアカウントは入、ほかは切', () {
      expect(antiCarryDefaultOn(io), isTrue);
      expect(antiCarryDefaultOn(social), isFalse);
    });

    test('段階: 18 歳未満 / 見守り中は強、日本の外は弱、日本 / 分からないは中', () {
      expect(antiCarryDefaultLevel(age: RasqAgeBand.teen, region: 'JP'), 3);
      expect(antiCarryDefaultLevel(age: RasqAgeBand.adult, supervised: true), 3);
      expect(antiCarryDefaultLevel(age: RasqAgeBand.adult, region: 'US-CA'), 1);
      expect(antiCarryDefaultLevel(age: RasqAgeBand.adult, region: 'JP'), 2);
      expect(antiCarryDefaultLevel(), 2);
    });

    test('アカウントごとの選択は、載っているサーバーかどうかより優先する', () {
      final p = Post(id: '1', account: io, author: UserSummary(id: 'a', account: io, displayName: 'a'), createdAt: DateTime(2026), body: '与謝野晶子なら');
      final q = Post(id: '2', account: social, author: UserSummary(id: 'a', account: social, displayName: 'a'), createdAt: DateTime(2026), body: '与謝野晶子なら');
      expect(const AntiCarry(level: 2).blocks(p), isTrue);
      expect(AntiCarry(level: 2, accounts: {io.key: false}).blocks(p), isFalse);
      expect(const AntiCarry(level: 2).blocks(q), isFalse);
      expect(AntiCarry(level: 2, accounts: {social.key: true}).blocks(q), isTrue);
      expect(AntiCarry.accountsFrom({'a': true, 'b': 'x', 'c': false}), {'a': true, 'c': false});
    });

    test('設定に書く: 前のアカウントの選択は残し、入れたら段階がオフのときだけ既定の段階にする', () async {
      final written = <String, Object?>{};
      Future<void> set(String k, Object? v) async => written[k] = v;
      await applyAntiCarryChoices(set, {'level': '0', antiCarryAccountsKey: {'old': true}}, {io.key: true, social.key: false}, level: 3);
      expect(written[antiCarryAccountsKey], {'old': true, io.key: true, social.key: false});
      expect(written['level'], '3');
      written.clear();
      await applyAntiCarryChoices(set, {'level': '1'}, {io.key: true}, level: 3);
      expect(written.containsKey('level'), isFalse, reason: '選んである段階は変えない');
      written.clear();
      await applyAntiCarryChoices(set, {'level': '0'}, {io.key: false}, level: 2);
      expect(written.containsKey('level'), isFalse, reason: '全部切なら段階はオフのまま');
    });
  });

  group('おすすめのコミュニティ (D-833)', () {
    test('CDN の宣言の sns: そのサーバーを通すか', () {
      expect(cdn.covers('misskey', 'misskey.io'), isTrue);
      expect(cdn.covers('mastodon', 'mastodon.social'), isFalse);
      expect(cdn.covers('mastodon', 'MSTDN.example'), isTrue);
      expect(cdn.covers('bluesky', 'bsky.social'), isFalse);
    });

    test('CDN が通すアカウントだけ(サーバーごとに 1 つ)。CDN が無ければ空', () {
      final two = session(const AccountId(kind: SnsKind.misskey, instance: 'misskey.io', handle: 'other'));
      expect(communityCdnAccounts(cdn, [session(io), two, session(social), session(sky)]).map((s) => s.account), [io]);
      expect(communityCdnAccounts(null, [session(io)]), isEmpty);
    });

    test('トレンドの応答を読み、好きなジャンルに当たるもの → 人の多い順', () {
      final mk = parseMisskeyTrend([
        {'tag': 'ラーメン部', 'usersCount': 3},
        {'tag': 'misskey', 'usersCount': 50},
        {'tag': '', 'usersCount': 99},
      ], io);
      final md = parseMastodonTrend([
        {
          'name': 'cats',
          'history': [
            {'day': '1', 'uses': '9', 'accounts': '7'},
          ],
        },
        {'name': 'Misskey'},
      ], social);
      final ranked = rankCommunities([...mk, ...md], genresOf(['food', 'animal']));
      expect(ranked.map((c) => c.tag), ['cats', 'ラーメン部', 'misskey']);
      expect(ranked.map((c) => c.genre?.id), ['animal', 'food', null]);
      expect(ranked.first.people, 7);
    });

    test('ジャンルの当たり: 短い英字の語は頭が同じときだけ', () {
      expect(genreOfTag('start', showcaseGenres), isNull);
      expect(genreOfTag('art', showcaseGenres)?.id, 'art');
      expect(genreOfTag('cats', showcaseGenres)?.id, 'animal');
      expect(genreOfTag('aiko', showcaseGenres), isNull);
      expect(genreOfTag('#猫の日', showcaseGenres)?.id, 'animal');
    });
  });

  group('デモの素材の絵 (D-831)', () {
    test('ジャンルごとに同梱の絵があり、出典は CREDITS.md', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final g in showcaseGenres) {
        final path = onboardingGenreArt(g.id);
        expect(path, startsWith(onboardingDemoArtDir));
        expect((await rootBundleLoad(path)).lengthInBytes, greaterThan(0), reason: path);
      }
      final credits = utf8.decode((await rootBundleLoad('$onboardingDemoArtDir/CREDITS.md')).buffer.asUint8List());
      for (final f in ['photo_cat.jpg', 'photo_ramen.jpg', 'banner_06.jpg', 'avatar_01_initial.png']) {
        expect(credits, contains(f));
      }
      expect(credits, contains('CC0'));
    });
  });

  group('画面', () {
    Future<ProviderContainer> pump(
      WidgetTester tester, {
      required List<AccountSession> sessions,
      SearchCdnInfo? cdnInfo,
      MemorySessionStorage? storage,
      http.Client? cdnHttp,
      List<Override> overrides = const [],
    }) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(initialLocation: '/', routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('home'))),
        GoRoute(path: '/p', builder: (_, _) => const OnboardingPersonalizeScreen()),
        GoRoute(path: '/trend/:tag', builder: (_, s) => Scaffold(body: Text('trend ${s.pathParameters['tag']} ${s.uri.queryParameters['account']}'))),
      ]);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage ?? MemorySessionStorage()),
          sessionsProvider.overrideWith(() => _Sessions(sessions)),
          searchCdnInfoProvider.overrideWith((ref) async => cdnInfo),
          if (cdnHttp != null) searchCdnHttpProvider.overrideWithValue(cdnHttp),
          ...overrides,
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();
      router.push('/p');
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(Router<Object>)));
    }

    Future<void> tap(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    testWidgets('Anti-Carry → 好きなジャンル: 既定はアカウントで変わり、「次へ」で確定。ジャンルはスキップで残さない', (tester) async {
      final storage = MemorySessionStorage({OnboardingProfile.storageKey: const OnboardingProfile(age: RasqAgeBand.adult, region: 'US-CA').encode()});
      final c = await pump(tester, sessions: [session(io), session(social)], storage: storage);
      expect(find.byKey(const ValueKey('onb.personalize.antiCarry')), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget, reason: 'CDN が無いのでコミュニティのページは無い');
      expect(find.byKey(const ValueKey('onb.personalize.skip')), findsNothing, reason: 'Anti-Carry にはスキップが無い');
      Switch sw(AccountId a) => tester.widget<Switch>(find.descendant(of: find.byKey(ValueKey('onb.antiCarry.${a.key}')), matching: find.byType(Switch)));
      expect(sw(io).value, isTrue);
      expect(sw(social).value, isFalse);
      expect(tester.widget<SegmentedButton<int>>(find.byKey(const ValueKey('onb.antiCarry.level'))).selected, {1}, reason: '日本の外の大人は弱');
      // 決める前は設定を変えない(FOW と同じ)。
      await tap(tester, 'onb.antiCarry.${social.key}');
      expect(c.read(settingsAreaProvider(antiCarryArea)).value?[antiCarryAccountsKey], isNull);
      await tap(tester, 'onb.personalize.next');
      final area = c.read(settingsAreaProvider(antiCarryArea)).value!;
      expect(area[antiCarryAccountsKey], {io.key: true, social.key: true});
      expect(area['level'], '1');
      expect(c.read(antiCarryProvider).appliesTo(social), isTrue);

      // 好きなジャンル: 絵つきのタイル。選んでからスキップすると残さない。
      expect(find.byKey(const ValueKey('onb.personalize.genres')), findsOneWidget);
      expect(find.byType(Image), findsWidgets);
      await tap(tester, 'onb.genre.food');
      await tap(tester, 'onb.personalize.skip');
      expect(c.read(favoriteGenresProvider), isEmpty);
      expect(find.text('home'), findsOneWidget, reason: '最後のページを終えたら閉じる');
    });

    testWidgets('探す履歴があれば好きなジャンルは出さない / アカウントが無く出すページも無ければ、すぐ閉じる', (tester) async {
      final history = jsonEncode([
        {'term': 'ねこ', 'source': 'people', 'at': '2026-12-01T00:00:00Z'},
      ]);
      await pump(tester, sessions: const [], storage: MemorySessionStorage({DiscoverHistory.storageKey: history}));
      expect(find.byType(OnboardingPersonalizeScreen), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('CDN が有効: 好きなジャンル → おすすめのコミュニティ(ジャンルに当たるものが先、押すとタグのページ)', (tester) async {
      final calls = <String>[];
      final client = MockClient((req) async {
        calls.add('${req.method} ${req.url}');
        return http.Response(jsonEncode([
          {'tag': 'misskey', 'usersCount': 40},
          {'tag': 'ラーメン', 'usersCount': 2},
        ]), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      });
      final c = await pump(tester, sessions: [session(io)], cdnInfo: cdn, cdnHttp: client);
      expect(find.text('1 / 3'), findsOneWidget);
      await tap(tester, 'onb.personalize.next');
      await tap(tester, 'onb.genre.food');
      await tap(tester, 'onb.personalize.next');
      expect(c.read(favoriteGenresProvider), ['food']);
      expect(find.byKey(const ValueKey('onb.personalize.communities')), findsOneWidget);
      expect(calls, ['POST https://cdn.example/misskey/misskey.io/api/hashtags/trend']);
      final tags = tester.widgetList<InkWell>(find.descendant(of: find.byKey(const ValueKey('onb.communities.list')), matching: find.byType(InkWell))).map((w) => (w.key! as ValueKey<String>).value).toList();
      expect(tags, ['onb.community.ラーメン', 'onb.community.misskey']);
      expect(find.byKey(const ValueKey('onb.personalize.skip')), findsOneWidget);
      await tap(tester, 'onb.community.ラーメン');
      expect(find.text('trend ラーメン ${io.key}'), findsOneWidget);
    });

    testWidgets('探す画面の好きなジャンル: 履歴が無ければ選ぶ(すぐ残す)、選んだら人を探すボタン', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => const Scaffold(body: SingleChildScrollView(child: DiscoverGenresSection()))),
        GoRoute(path: '/sns-discover/people', builder: (_, s) => Scaffold(body: Text('people ${s.uri.queryParameters['q']}'))),
      ]);
      await tester.pumpWidget(ProviderScope(overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())], child: MaterialApp.router(routerConfig: router)));
      await tester.pumpAndSettle();
      expect(find.text('好きなジャンルを選択'), findsOneWidget);
      expect(find.byKey(const ValueKey('discover.genres.search')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('discover.genre.animal')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discover.genres.search')));
      await tester.pumpAndSettle();
      expect(find.text('people ${genresOf(['animal']).single.label}'), findsOneWidget);
    });
  });
}

Future<ByteData> rootBundleLoad(String path) => rootBundle.load(path);

class _Sessions extends SessionsNotifier {
  _Sessions(this._list);
  final List<AccountSession> _list;
  @override
  Future<SessionsState> build() async => SessionsState(sessions: _list, currentKey: _list.firstOrNull?.account.key);
}

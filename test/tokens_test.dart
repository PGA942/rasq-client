import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/settings/rasq_key_screen.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show settingsAreaProvider;
import 'package:rasq_client/features/settings/token_prefs.dart';
import 'package:rasq_client/features/settings/tokens_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// アクセストークンの管理 (D-617) と、RASQ 向けの別の鍵 (D-618)。
void main() {
  final me = AccountSession.fromJson({...fakeSession().toJson(), 'tokenName': 'RASQ_demo_login'});
  final key = me.account.key;

  /// ORGATE の預けた鍵の口(PUT / GET / DELETE)を覚える。
  (RasqAccountPageApi, List<String>) vault({bool hasToken = false}) {
    final hits = <String>[];
    var has = hasToken;
    final mock = MockClient((req) async {
      final body = req.body.isEmpty ? null : jsonDecode(req.body);
      hits.add('${req.method} ${req.url.path}${body is Map && body['token'] != null ? ' ${body['token']}' : ''}');
      if (req.method == 'DELETE') {
        has = false;
        return http.Response('', 204);
      }
      if (req.method == 'PUT') has = true;
      return http.Response.bytes(utf8.encode(jsonEncode({'accountKey': key, 'hasToken': has, 'postCount': 2, 'collectionsAllowed': req.url.path.endsWith('/collections')})), 200, headers: {'content-type': 'application/json'});
    });
    return (RasqAccountPageApi(OrgateClient(baseUrl: Uri.parse('https://orgate.test'), httpClient: mock)), hits);
  }

  Future<ProviderContainer> pump(WidgetTester tester, Widget home, {required RasqAccountPageApi api, SnsPlugin? plugin, NavigatorObserver? observer}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final manager = OverlayManager();
    final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [me.toJson()], 'current': key})});
    late ProviderContainer c;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin ?? FakeSnsPlugin(posts: (_) => const []))),
        overlayManagerProvider.overrideWithValue(manager),
        rasqAccountPageApiProvider.overrideWithValue(api),
      ],
      child: Consumer(builder: (context, ref, _) {
        c = ProviderScope.containerOf(context);
        if (home is RasqApp) return home;
        return MaterialApp(
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [?observer],
          home: OverlayHost(manager: manager, child: home),
        );
      }),
    ));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('管理の画面: 預けた鍵の種類(別の鍵)・外す。「別の鍵を使う」を初めて触ると、2 つのやり方の説明から選ぶ', (tester) async {
    final (api, hits) = vault(hasToken: true);
    final c = await pump(tester, const RasqApp(), api: api);
    c.read(routerProvider).push(Routes.settingsTokens);
    await tester.pumpAndSettle();
    await c.read(settingsAreaProvider(tokenPrefsArea).future);
    await c.read(settingsAreaProvider(tokenPrefsArea).notifier).set(tokenSeparateKeysKey, {key: '2026-11-19T00:00:00Z'});
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('tokens.account.$key')), findsOneWidget);
    expect(find.byIcon(Icons.cloud_done), findsNothing);

    // 初めて触る → 説明 →「別の鍵にする」。
    await tester.tap(find.byKey(const ValueKey('tokens.separate')));
    await tester.pumpAndSettle();
    expect(find.text('RASQ でのアクセストークンの使い方'), findsOneWidget);
    await tester.tap(find.text('別の鍵にする'));
    await tester.pumpAndSettle();
    expect(c.read(tokenSeparateModeProvider), isTrue);

    // 2 回目からは説明なしで切り替わる。
    await tester.tap(find.byKey(const ValueKey('tokens.separate')));
    await tester.pumpAndSettle();
    expect(find.text('RASQ でのアクセストークンの使い方'), findsNothing);
    expect(c.read(tokenSeparateModeProvider), isFalse);

    await tester.tap(find.byKey(ValueKey('tokens.account.$key')));
    await tester.pumpAndSettle();
    expect(find.byType(AccountTokensScreen), findsOneWidget);
    expect(find.byIcon(Icons.cloud_done), findsOneWidget);
    expect(find.text('別の鍵(読むだけ)'), findsOneWidget);
    expect(find.text('RASQ_demo_login'), findsOneWidget);
    expect(find.text(me.token), findsNothing);

    // 外す。
    await tester.tap(find.byKey(ValueKey('tokens.withdraw.$key')));
    await tester.pumpAndSettle();
    expect(hits, contains('DELETE /api/v1/me/sns-accounts/${Uri.encodeComponent(key)}/token'));
    expect(c.read(separateKeysProvider), isEmpty);
    expect(find.descendant(of: find.byKey(ValueKey('tokens.vault.$key')), matching: find.text('なし')), findsOneWidget);
  });

  group('別の鍵を取る画面', () {
    testWidgets('読むだけの連携で取った鍵を、同じアカウントなら預ける(ログインの鍵は送らない)', (tester) async {
      final (api, hits) = vault();
      final plugin = _ReadOnlyPlugin(account: me.account);
      final c = await pump(tester, RasqKeyScreen(accountKey: key), api: api, plugin: plugin);
      await tester.tap(find.byKey(const ValueKey('rasqKey.start')));
      await tester.pumpAndSettle();
      expect(plugin.readOnlyStarted, me.account.instance);
      await tester.tap(find.byKey(const ValueKey('rasqKey.complete')));
      await tester.pumpAndSettle();
      expect(hits, ['PUT /api/v1/me/sns-accounts/${Uri.encodeComponent(key)}/token read-only-token']);
      expect(c.read(separateKeysProvider).keys, [key]);
      expect(c.read(separateKeyNamesProvider)[key], 'RASQ_demo_read');
    });

    testWidgets('別のアカウントで許可していたら預けない', (tester) async {
      final (api, hits) = vault();
      final plugin = _ReadOnlyPlugin(account: const AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'someone'));
      await pump(tester, RasqKeyScreen(accountKey: key), api: api, plugin: plugin);
      await tester.tap(find.byKey(const ValueKey('rasqKey.start')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rasqKey.complete')));
      await tester.pumpAndSettle();
      expect(hits, isEmpty);
      expect(find.textContaining('別のアカウント'), findsOneWidget);
    });
  });

  test('同じ SNS アカウントか(大文字小文字は見ない)', () {
    expect(sameSnsAccount(const AccountId(kind: SnsKind.misskey, instance: 'A.test', handle: 'Taro'), const AccountId(kind: SnsKind.misskey, instance: 'a.test', handle: 'taro')), isTrue);
    expect(sameSnsAccount(const AccountId(kind: SnsKind.mastodon, instance: 'a.test', handle: 'taro'), const AccountId(kind: SnsKind.misskey, instance: 'a.test', handle: 'taro')), isFalse);
  });
}

class _ReadOnlyPlugin extends FakeSnsPlugin {
  _ReadOnlyPlugin({required this.account}) : super(posts: (_) => const []);
  final AccountId account;
  String? readOnlyStarted;

  @override
  Future<AuthFlow> beginReadOnlyAuth(String host, {Uri? callback}) async {
    readOnlyStarted = host;
    return _Flow(account);
  }
}

class _Flow extends BrowserAuthFlow {
  _Flow(this.account);
  final AccountId account;
  @override
  Uri get url => Uri.parse('https://example.test/miauth');
  @override
  String get hint => '許可したら戻ってください';
  @override
  Future<AuthResult> complete() async => AuthResult(
        session: AccountSession(account: account, pluginId: 'test.fake', token: 'read-only-token', tokenName: 'RASQ_demo_read', createdAt: DateTime(2026, 11, 19), displayName: account.handle),
        me: UserSummary(id: 'u', account: account, displayName: account.handle),
      );
}

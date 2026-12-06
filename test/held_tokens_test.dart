import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/settings/held_tokens.dart';
import 'package:rasq_client/features/settings/held_tokens_section.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/central_vault_storage.dart' show SessionOps;
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// トークンの一覧と削除 (D-851〜D-854)。
void main() {
  final me = fakeSession();
  final other = AccountSession(account: const AccountId(kind: SnsKind.misskey, instance: 'other.test', handle: 'alt'), pluginId: 'test.fake', token: 'cloud-only', createdAt: DateTime(2026, 11, 1));

  http.Response json(Object? body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});
  OrgateClient client(Future<http.Response> Function(http.Request req) handler) => OrgateClient(baseUrl: Uri.parse('https://orgate.test'), httpClient: MockClient(handler));

  group('ORGATE / Central の読み書き (D-851)', () {
    test('Web 版の保管庫: ログイン中のアカウントだけを 1 行ずつ。この端末と同じ鍵は「この端末」', () async {
      final vault = encodeVaultForTest({me.account.key: me, other.account.key: other, 'misskey:gone.test:x': null});
      final c = client((req) async {
        expect(req.url.path, '/api/v1/me/vault/${SessionsNotifier.storageKey}');
        return json({'value': vault});
      });
      final rows = await readWebVault(c, localTokens: {me.token});
      expect({for (final r in rows) r.accountKey: r.current}, {me.account.key: true, other.account.key: false});
      expect(rows.every((r) => r.group == HeldTokenGroup.webVault && r.snsRevocable), isTrue);
    });

    test('Web 版の保管庫が無ければ空', () async {
      final c = client((req) async => json({'error': {'code': 'not_found', 'message': 'no'}}, 404));
      expect(await readWebVault(c), isEmpty);
    });

    test('保管庫から外す = 台帳にログアウトを書く(ほかのアカウントは残す)', () async {
      final vault = encodeVaultForTest({me.account.key: me, other.account.key: other});
      String? written;
      final c = client((req) async {
        if (req.method == 'PUT') {
          written = (jsonDecode(req.body) as Map)['value'] as String;
          return json({});
        }
        return json({'value': vault});
      });
      await removeFromWebVault(c, other.account.key, now: DateTime.utc(2026, 12, 6));
      final ops = SessionOps.parse(written!);
      expect(ops.loggedInKeys, [me.account.key]);
      expect(ops.ops[other.account.key]!.session, isNull);
      expect(ops.ops[other.account.key]!.at, DateTime.utc(2026, 12, 6));
    });

    test('投稿表示の預託: 預けているものだけ(404 は飛ばす)', () async {
      final c = client((req) async {
        final key = Uri.decodeComponent(req.url.pathSegments[req.url.pathSegments.length - 2]);
        if (key == 'misskey:missing.test:x') return json({'error': {'code': 'not_found'}}, 404);
        return json({'accountKey': key, 'hasToken': key == me.account.key, 'lastFetchAt': '2026-12-05T00:00:00Z'});
      });
      final rows = await readDeposits(c, [me.account.key, other.account.key, 'misskey:missing.test:x']);
      expect([for (final r in rows) r.id], [me.account.key]);
      expect(rows.single.label, '@tester@example.test');
      expect(rows.single.lastUsedAt, DateTime.utc(2026, 12, 5));
    });

    test('ORGATE の一覧の口 (O-028): 預託は SNS アカウントといつ預けたかだけ。口が無ければ null(前の聞き方へ)', () async {
      final c = client((req) async {
        expect(req.url.path, '/api/v1/me/sns-tokens');
        return json({
          'items': [
            {'accountKey': other.account.key, 'kind': 'misskey', 'instance': 'other.test', 'depositedAt': '2026-11-30T00:00:00Z', 'lastFetchAt': null, 'collectionsAllowed': true},
          ],
        });
      });
      final rows = (await listDeposits(c))!;
      expect([for (final r in rows) (r.group, r.id, r.label)], [(HeldTokenGroup.postDeposit, other.account.key, '@alt@other.test')]);
      expect(rows.single.createdAt, DateTime.utc(2026, 11, 30));
      expect(rows.single.detail, 'collections');
      expect(await listDeposits(client((req) async => json({'error': {'code': 'not_found'}}, 404))), isNull);
    });

    test('ORGATE の一覧の口 (O-028): 保管庫は SNS のログインの台帳を展開し、知らない名前は名前ごと。口が無ければ台帳だけ', () async {
      final vault = encodeVaultForTest({other.account.key: other});
      final c = client((req) async => switch (req.url.path) {
            '/api/v1/me/vault' => json({
                'items': [
                  {'name': 'other.thing', 'updatedAt': '2026-12-02T00:00:00Z'},
                  {'name': SessionsNotifier.storageKey, 'updatedAt': '2026-12-03T00:00:00Z'},
                ],
              }),
            _ => json({'value': vault}),
          });
      final rows = await readWebVaultAll(c);
      expect([for (final r in rows) (r.id, r.accountKey)], [('other.thing', null), (other.account.key, other.account.key)]);
      expect(rows.first.createdAt, DateTime.utc(2026, 12, 2));

      final old = client((req) async => req.url.path == '/api/v1/me/vault' ? json({'error': {'code': 'not_found'}}, 404) : json({'value': vault}));
      expect([for (final r in await readWebVaultAll(old)) r.id], [other.account.key]);
    });

    test('Central の /me/tokens: cli と、知らない種類(消す口に kind を渡す)', () async {
      final c = client((req) async => json({
            'items': [
              {'kind': 'cli', 'id': '0123456789abcdef', 'label': 'CLI: laptop', 'createdAt': '2026-12-01T00:00:00Z'},
              {'kind': 'calculator', 'id': 'jti-1', 'createdAt': '2026-12-02T00:00:00Z', 'expiresAt': '2026-12-03T00:00:00Z'},
              {'kind': 'cli'},
            ],
          }));
      final rows = await readCentralTokens(c);
      expect([for (final r in rows) (r.group, r.centralKind, r.id)], [(HeldTokenGroup.cli, 'cli', '0123456789abcdef'), (HeldTokenGroup.centralOther, 'calculator', 'jti-1')]);
      expect(rows[1].expiresAt, DateTime.utc(2026, 12, 3));
    });
  });

  group('SNS で失効 (D-852)', () {
    test('対応しているセッションなら自分の鍵を失効。この端末の登録簿のセッションは使わない', () async {
      final plugin = _AppTokenPlugin();
      final registry = PluginRegistry()..register(plugin);
      final r = await revokeOnSns(registry, other);
      expect(r, (revoked: true, unsupported: false));
      expect(plugin.revokedOwn, ['cloud-only']);
    });

    test('対応していない SNS / サーバーが断ったら unsupported(SNS の設定へ案内)', () async {
      final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []));
      expect(await revokeOnSns(registry, other), (revoked: false, unsupported: true));
      final refusing = PluginRegistry()..register(_AppTokenPlugin(refuse: true));
      expect(await revokeOnSns(refusing, other), (revoked: false, unsupported: true));
    });
  });

  group('画面 (D-853 / D-854)', () {
    Future<ProviderContainer> pump(WidgetTester tester, Widget child, {required HeldTokensBackend backend, SnsPlugin? plugin}) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final manager = OverlayManager();
      final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [me.toJson()], 'current': me.account.key})});
      late ProviderContainer c;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(plugin ?? FakeSnsPlugin(posts: (_) => const []))),
          overlayManagerProvider.overrideWithValue(manager),
          heldTokensBackendProvider.overrideWithValue(backend),
        ],
        child: Consumer(builder: (context, ref, _) {
          c = ProviderScope.containerOf(context);
          return MaterialApp(
            theme: RasqTheme.light(),
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OverlayHost(manager: manager, child: Scaffold(body: ListView(children: [child]))),
          );
        }),
      ));
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('グループごとに並べ、ほかの端末のものは確かめずに消す', (tester) async {
      final backend = _FakeBackend([
        const HeldToken(group: HeldTokenGroup.rasqLogin, id: 's1', label: 'iPhone', current: true),
        const HeldToken(group: HeldTokenGroup.rasqLogin, id: 's2', label: 'Web'),
        const HeldToken(group: HeldTokenGroup.cli, id: '0123456789abcdef', label: 'CLI: laptop', centralKind: 'cli'),
      ]);
      await pump(tester, const HeldTokensSection(), backend: backend);
      expect(find.text('RASQ のログイン'), findsOneWidget);
      expect(find.text('開発者の CLI 用のトークン'), findsOneWidget);
      expect(find.text('この端末'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('tokens.held.revoke.rasqLogin::s2')));
      await tester.pumpAndSettle();
      expect(backend.revoked, ['rasqLogin::s2']);
      expect(find.text('消しました'), findsOneWidget);
      expect(find.byKey(const ValueKey('tokens.held.rasqLogin::s2')), findsNothing);
    });

    testWidgets('この端末のものは確かめる(やめれば消さない)', (tester) async {
      final backend = _FakeBackend([const HeldToken(group: HeldTokenGroup.notify, id: 'n1', label: 'ios', current: true)]);
      await pump(tester, const HeldTokensSection(), backend: backend);
      await tester.tap(find.byKey(const ValueKey('tokens.held.revoke.notify::n1')));
      await tester.pumpAndSettle();
      expect(find.text('この端末のものを消しますか?'), findsOneWidget);
      await tester.tap(find.text('やめる'));
      await tester.pumpAndSettle();
      expect(backend.revoked, isEmpty);

      await tester.tap(find.byKey(const ValueKey('tokens.held.revoke.notify::n1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('消す').last);
      await tester.pumpAndSettle();
      expect(backend.revoked, ['notify::n1']);
    });

    testWidgets('Web 版の保管庫の、この端末と同じ鍵: SNS で失効できたら、この端末からもログアウト', (tester) async {
      final backend = _FakeBackend([HeldToken(group: HeldTokenGroup.webVault, id: me.account.key, accountKey: me.account.key, label: '${me.account}', session: me, current: true)], snsRevoked: true);
      final c = await pump(tester, const HeldTokensSection(), backend: backend);
      expect((await c.read(sessionsProvider.future)).allSessions, hasLength(1));
      await tester.tap(find.byKey(ValueKey('tokens.held.revoke.webVault::${me.account.key}')));
      await tester.pumpAndSettle();
      expect(find.textContaining('この端末でもログアウトします'), findsOneWidget);
      await tester.tap(find.text('消す').last);
      await tester.pumpAndSettle();
      expect(backend.revoked, ['webVault::${me.account.key}']);
      expect(c.read(sessionsProvider).value!.allSessions, isEmpty);
      expect(find.text('消しました(SNS でも失効させました)'), findsOneWidget);
    });

    testWidgets('この端末以外をまとめて消す(確かめてから。この端末のものは残す)', (tester) async {
      final backend = _FakeBackend([
        const HeldToken(group: HeldTokenGroup.rasqLogin, id: 's1', current: true),
        const HeldToken(group: HeldTokenGroup.rasqLogin, id: 's2'),
        const HeldToken(group: HeldTokenGroup.postDeposit, id: 'misskey:a.test:x'),
        const HeldToken(group: HeldTokenGroup.snsShare, id: 'dev-2'),
      ]);
      await pump(tester, const HeldTokensSection(), backend: backend);
      await tester.tap(find.byKey(const ValueKey('tokens.held.revokeElsewhere')));
      await tester.pumpAndSettle();
      expect(find.textContaining('3 件を消します'), findsOneWidget);
      await tester.tap(find.text('消す').last);
      await tester.pumpAndSettle();
      expect(backend.revoked, ['rasqLogin::s2', 'postDeposit::misskey:a.test:x', 'snsShare::dev-2']);
      expect(find.text('3 件を消しました'), findsOneWidget);
    });

    testWidgets('読めなかったグループは一言添える', (tester) async {
      final backend = _FakeBackend(const [], problems: const [HeldTokenProblem(HeldTokenGroup.cli, 'boom')]);
      await pump(tester, const HeldTokensSection(), backend: backend);
      expect(find.text('預けているものはありません'), findsOneWidget);
      expect(find.text('開発者の CLI 用のトークンを読めませんでした: boom'), findsOneWidget);
    });

    testWidgets('SNS の連携アプリ: 一覧できなければ案内と SNS の設定へ。この端末の鍵を失効したらログアウト', (tester) async {
      final plugin = _AppTokenPlugin(refuseList: true);
      final c = await pump(tester, const SnsAppsSection(), backend: _FakeBackend(const []), plugin: plugin);
      final key = me.account.key;
      expect(find.byKey(ValueKey('tokens.snsApps.unlisted.$key')), findsOneWidget);
      expect(find.byKey(ValueKey('tokens.sns.settings.$key')), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('tokens.sns.revokeOwn.$key')));
      await tester.pumpAndSettle();
      expect(find.text('SNS で失効させますか?'), findsOneWidget);
      await tester.tap(find.text('消す').last);
      await tester.pumpAndSettle();
      expect(plugin.revokedOwn, [me.token]);
      expect(c.read(sessionsProvider).value!.allSessions, isEmpty);
    });

    testWidgets('SNS の連携アプリ: 一覧できるサーバーなら RASQ のものを先に並べ、id で失効', (tester) async {
      final plugin = _AppTokenPlugin(apps: const [
        SnsAppToken(id: 'a1', name: 'Other client'),
        SnsAppToken(id: 'a2', name: 'RASQ'),
      ]);
      await pump(tester, const SnsAppsSection(), backend: _FakeBackend(const []), plugin: plugin);
      final key = me.account.key;
      final rasq = tester.getTopLeft(find.byKey(ValueKey('tokens.snsApp.$key.a2'))).dy;
      final otherApp = tester.getTopLeft(find.byKey(ValueKey('tokens.snsApp.$key.a1'))).dy;
      expect(rasq, lessThan(otherApp));
      await tester.tap(find.byKey(ValueKey('tokens.snsApp.revoke.$key.a1')));
      await tester.pumpAndSettle();
      expect(plugin.revokedIds, ['a1']);
      expect(find.text('SNS で失効させました'), findsOneWidget);
    });

    testWidgets('SNS の連携アプリ: 対応していないプラグインは失効のボタンを出さず、案内だけ', (tester) async {
      await pump(tester, const SnsAppsSection(), backend: _FakeBackend(const []));
      final key = me.account.key;
      expect(find.byKey(ValueKey('tokens.sns.revokeOwn.$key')), findsNothing);
      expect(find.byKey(ValueKey('tokens.snsApps.unlisted.$key')), findsOneWidget);
      expect(find.byKey(ValueKey('tokens.sns.settings.$key')), findsOneWidget);
    });
  });
}

class _FakeBackend implements HeldTokensBackend {
  _FakeBackend(List<HeldToken> items, {this.problems = const [], this.snsRevoked = false}) : _items = [...items];
  final List<HeldToken> _items;
  final List<HeldTokenProblem> problems;
  final bool snsRevoked;
  final revoked = <String>[];

  @override
  Future<HeldTokens> load() async => HeldTokens(items: [..._items], problems: problems);

  @override
  Future<RevokeOutcome> revoke(HeldToken t, {bool alsoOnSns = true}) async {
    revoked.add(t.key);
    _items.removeWhere((x) => x.key == t.key);
    return RevokeOutcome(snsRevoked: snsRevoked && t.group == HeldTokenGroup.webVault);
  }
}

/// [SnsAppTokenSession] を持つセッションを開くプラグイン。
class _AppTokenPlugin extends FakeSnsPlugin {
  _AppTokenPlugin({this.refuse = false, this.refuseList = false, this.apps = const []}) : super(posts: (_) => const []);
  final bool refuse;
  final bool refuseList;
  final List<SnsAppToken> apps;
  final revokedOwn = <String>[];
  final revokedIds = <String>[];

  @override
  SnsSession open(AccountSession session) => _AppTokenSession(this, session);
}

class _AppTokenSession extends FakeSnsSession implements SnsAppTokenSession {
  _AppTokenSession(this.plugin, AccountSession session) : super(session, const []);
  final _AppTokenPlugin plugin;

  @override
  Future<List<SnsAppToken>> appTokens() async {
    if (plugin.refuse || plugin.refuseList) throw UnsupportedError('secure');
    return plugin.apps;
  }

  @override
  Future<void> revokeAppToken(String id) async {
    if (plugin.refuse) throw UnsupportedError('secure');
    plugin.revokedIds.add(id);
  }

  @override
  Future<void> revokeOwnToken() async {
    if (plugin.refuse) throw UnsupportedError('secure');
    plugin.revokedOwn.add(session.token);
  }
}

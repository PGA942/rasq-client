import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account.dart';
import 'package:rasq_client/features/guest/guest_bundle_page_screen.dart';
import 'package:rasq_client/features/guest/local_bundle_look.dart';
import 'package:rasq_client/l10n/l10n.dart' show appL10n;
import 'package:rasq_design/rasq_design.dart' show rasqDataUriImage;
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_client/features/nodeprog/node_executor.dart';
import 'package:rasq_client/features/nodeprog/node_graph.dart';
import 'package:rasq_client/features/nodeprog/tl_components.dart';
import 'package:rasq_client/session/guest_memos.dart';
import 'package:rasq_client/session/rasq_login_carry.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// 未ログインのアカウントバンドル (D-836〜D-839) とタイムラインバンドル (D-840)。

const _snsA = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'alice_sns');
const _snsB = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'bob_sns');
AccountSession _session(AccountId a) => AccountSession(account: a, pluginId: 'test.fake', token: 't-${a.handle}', createdAt: DateTime(2026, 12, 1), displayName: a.handle);
http.Response _json(Object body, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), code, headers: {'content-type': 'application/json'});

void main() {
  group('メモ (D-837)', () {
    test('端末にだけ保存: 新しい順、持ち主ごと、空 / 長すぎる / 上限は足さない。消せる。次の起動でも読める', () async {
      final storage = MemorySessionStorage({});
      final c = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(storage)]);
      addTearDown(c.dispose);
      final memos = c.read(guestMemosProvider.notifier);
      expect(await memos.add('local-device', '  はじめてのメモ  ', at: DateTime(2026, 12, 6, 9)), isNull);
      expect(await memos.add('local-device', 'ネタバレ', cw: '映画の話', at: DateTime(2026, 12, 6, 10)), isNull);
      expect(await memos.add('other', 'べつの行', at: DateTime(2026, 12, 6, 11)), isNull);
      expect(await memos.add('local-device', '   '), GuestMemoRejection.empty);
      expect(await memos.add('local-device', 'あ' * (guestMemoMaxChars + 1)), GuestMemoRejection.tooLong);
      expect(memos.of('local-device').map((m) => m.text), ['ネタバレ', 'はじめてのメモ']);
      expect(memos.of('local-device').first.cw, '映画の話');
      expect(memos.of('other').single.text, 'べつの行');
      // 置き場は KV の 1 つのキーだけ(SNS のセッションの置き場とは別。Web 版の保管庫へは預けない)。
      expect(storage.keys, [GuestMemoStore.storageKey]);

      await memos.remove('local-device', memos.of('local-device').last.id);
      expect(memos.of('local-device').map((m) => m.text), ['ネタバレ']);

      final c2 = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(storage)]);
      addTearDown(c2.dispose);
      await c2.read(guestMemosProvider.notifier).ready;
      expect(c2.read(guestMemosProvider)['local-device']!.single.cw, '映画の話');
      expect(c2.read(guestMemosProvider)['other']!.single.text, 'べつの行');
    });

    test('上限の件数に来たら足さない(古いものを黙って押し出さない)', () async {
      final seeded = {
        'local-device': [for (var i = 0; i < guestMemoMaxCount; i++) GuestMemo(id: 'm$i', text: 'x', createdAt: DateTime(2026)).toJson()],
      };
      final c = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage({GuestMemoStore.storageKey: jsonEncode(seeded)}))]);
      addTearDown(c.dispose);
      expect(await c.read(guestMemosProvider.notifier).add('local-device', 'もう 1 件'), GuestMemoRejection.full);
      expect(c.read(guestMemosProvider)['local-device']!.length, guestMemoMaxCount);
    });

    testWidgets('仮のアカウントページ: SNS のタイル・「この端末のみ」・メモのタブ(注釈は押すと開く)・+ の FAB・ログインの案内', (tester) async {
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final storage = MemorySessionStorage({
        SessionsNotifier.storageKey: jsonEncode({'sessions': [_session(_snsA).toJson()], 'current': _snsA.key}),
        GuestMemoStore.storageKey: jsonEncode({
          'local-device': [
            GuestMemo(id: 'm2', text: '結末は秘密', cw: '映画', createdAt: DateTime(2026, 12, 6, 10)).toJson(),
            GuestMemo(id: 'm1', text: 'あとで見る', createdAt: DateTime(2026, 12, 6, 9)).toJson(),
          ],
        }),
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        ],
        child: const MaterialApp(home: GuestBundlePageScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('guestPage.localBadge')), findsOneWidget);
      expect(find.byKey(const ValueKey('rasqPage.tile.misskey:example.test:alice_sns')), findsOneWidget);
      expect(find.byKey(const ValueKey('guestPage.compose')), findsOneWidget);
      expect(find.byKey(const ValueKey('guestPage.share')), findsOneWidget);
      // RASQ アカウントにログインしていない: ログイン / 作る の案内(引き継ぐは出ない)。
      expect(find.byKey(const ValueKey('guestPage.signIn')), findsOneWidget);
      expect(find.byKey(const ValueKey('guestPage.carry')), findsNothing);
      // メモ: 新しい順。注釈付きは本文を隠し、押すと出す。
      expect(find.text('あとで見る'), findsOneWidget);
      expect(find.byKey(const ValueKey('guestPage.memo.text.m2')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('guestPage.memo.cw.m2')));
      await tester.pumpAndSettle();
      expect(find.text('結末は秘密'), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const ValueKey('guestPage.memo.m2'))).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('guestPage.memo.m1'))).dy));
    });

    testWidgets('メモが無ければ、どこにも送らないことを添えて空と出す', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(MemorySessionStorage({})),
          pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        ],
        child: const MaterialApp(home: GuestBundlePageScreen()),
      ));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('guestPage.memos.empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('guestPage.noAccounts')), findsOneWidget);
      expect(find.byKey(const ValueKey('guestPage.share')), findsNothing);
    });
  });

  group('この端末のみのバンドルの名前とアイコン (D-868)', () {
    test('アイコンは真ん中の正方形を 192px の JPEG の data: に。読めなければ null', () {
      final png = Uint8List.fromList(img.encodePng(img.Image(width: 300, height: 200)));
      final uri = encodeLocalBundleIcon(png)!;
      expect(uri.scheme, 'data');
      expect(uri.data!.mimeType, 'image/jpeg');
      final back = img.decodeJpg(uri.data!.contentAsBytes())!;
      expect((back.width, back.height), (localBundleIconSize, localBundleIconSize));
      expect(encodeLocalBundleIcon(Uint8List.fromList([1, 2, 3])), isNull);
      // 端末のアプリは data: の絵をそのまま読む(同じ URI は同じ絵 = キャッシュに当たる)。
      expect(rasqDataUriImage(uri), same(rasqDataUriImage(uri)));
      expect(rasqDataUriImage(Uri.parse('data:text/plain,hello')), isNull);
    });

    test('台帳: 名前とアイコンを入れ、空 / null で外せる。Central の行は変えない', () async {
      final storage = MemorySessionStorage({
        SessionsNotifier.storageKey: jsonEncode({'sessions': [_session(_snsA).toJson()], 'current': _snsA.key}),
      });
      final c = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(storage)]);
      addTearDown(c.dispose);
      await c.read(sessionsProvider.future);
      final ledger = c.read(rasqAccountsProvider.notifier);
      await c.read(rasqAccountsProvider.future);
      final icon = Uri.parse('data:image/jpeg;base64,AAAA');
      await ledger.setLocalLook(RasqAccountsNotifier.localId, displayName: ' 旅行用 ', avatarUrl: icon);
      var rec = c.read(rasqAccountsProvider).value!.current!;
      expect((rec.displayName, rec.avatarUrl), ('旅行用', icon));
      expect(c.read(rasqAccountProvider).displayName, '旅行用');
      expect(c.read(rasqAccountProvider).avatarUrl, icon);
      await ledger.setLocalLook(RasqAccountsNotifier.localId, displayName: '  ', avatarUrl: null);
      rec = c.read(rasqAccountsProvider).value!.current!;
      expect((rec.displayName, rec.avatarUrl), (null, null));
      expect(c.read(rasqAccountProvider).displayName, 'alice_sns', reason: '外すと最初の SNS アカウントを借りる');
    });

    testWidgets('仮のアカウントページの鉛筆 → 画像を選ぶ → 名前を入れて保存 → ページに出る', (tester) async {
      tester.view.physicalSize = const Size(420, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final manager = OverlayManager();
      final png = Uint8List.fromList(img.encodePng(img.Image(width: 64, height: 64)));
      final storage = MemorySessionStorage({
        SessionsNotifier.storageKey: jsonEncode({'sessions': [_session(_snsA).toJson()], 'current': _snsA.key}),
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          overlayManagerProvider.overrideWithValue(manager),
          localBundleIconPickerProvider.overrideWithValue(() async => png),
          pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        ],
        child: MaterialApp(home: OverlayHost(manager: manager, child: const GuestBundlePageScreen())),
      ));
      await tester.pumpAndSettle();
      expect(find.text('alice_sns'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('guestPage.edit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('guestLook.removeIcon')), findsNothing, reason: 'まだアイコンは無い');
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('guestLook.pick')));
        for (var i = 0; i < 100 && find.byKey(const ValueKey('guestLook.removeIcon')).evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('guestLook.removeIcon')), findsOneWidget, reason: '選んだら外せる');
      await tester.enterText(find.byKey(const ValueKey('guestLook.name')), '旅行用');
      await tester.tap(find.text(appL10n.shellAccountProfileSaveButton));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('guestLook.name')), findsNothing, reason: 'シートは閉じる');
      expect(tester.widget<Text>(find.byKey(const ValueKey('guestPage.name'))).data, '旅行用');
      final c = ProviderScope.containerOf(tester.element(find.byType(GuestBundlePageScreen)));
      expect(c.read(rasqAccountsProvider).value!.current!.avatarUrl?.scheme, 'data');
    });
  });

  group('ログインしたら引き継ぐ (D-839)', () {
    test('ログインの問いにメモの件数を添える。あとから仮のページで引き継ぐと、SNS は RASQ アカウントへ移って syncBundle で写り、メモは端末に残る', () async {
      final bundle = <String>{};
      final puts = <String>[];
      final mock = MockClient((req) async {
        final path = req.url.path.replaceFirst('/api/v1', '');
        if (req.headers['authorization'] != 'Bearer tok-a') return _json({'error': {'code': '401', 'message': 'no'}}, 401);
        if (path == '/me' && req.method == 'GET') return _json({'id': 'acc-a', 'handle': 'alice', 'displayName': 'アリス'});
        if (path == '/me/sns-accounts' && req.method == 'GET') {
          return _json([for (final k in bundle) {'accountKey': k, 'kind': k.split(':')[0], 'instance': k.split(':')[1], 'handle': k.split(':')[2]}]);
        }
        if (path == '/me/sns-accounts' && req.method == 'PUT') {
          final b = (jsonDecode(req.body) as Map).cast<String, Object?>();
          final key = '${b['kind']}:${b['instance']}:${b['handle']}';
          puts.add(key);
          bundle.add(key);
          return _json({'ok': true});
        }
        if (path.startsWith('/me/sns-accounts/') && req.method == 'DELETE') return http.Response('', 204);
        return _json({'error': {'code': '404', 'message': 'not found'}}, 404);
      });
      final storage = MemorySessionStorage({
        SessionsNotifier.storageKey: jsonEncode({'sessions': [_session(_snsA).toJson(), _session(_snsB).toJson()], 'current': _snsA.key}),
        GuestMemoStore.storageKey: jsonEncode({
          'local-device': [GuestMemo(id: 'm1', text: '端末のメモ', createdAt: DateTime(2026, 12, 6)).toJson()],
        }),
      });
      final asked = <RasqLoginCarryQuestion>[];
      Set<String>? Function(RasqLoginCarryQuestion q) answer = (_) => const {};
      final c = ProviderContainer(overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        orgateClientProvider.overrideWith((ref) => OrgateClient(baseUrl: Uri.parse('https://central.test'), httpClient: mock, tokenProvider: () => ref.read(orgateTokenHolderProvider).token)),
        centralBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
        orgateBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
        rasqLoginCarryAskProvider.overrideWithValue((q) async {
          asked.add(q);
          return answer(q);
        }),
      ]);
      addTearDown(c.dispose);
      await c.read(sessionsProvider.future);
      expect(c.read(rasqAccountsProvider).value!.current!.id, RasqAccountsNotifier.localId);

      // ログイン: この端末の SNS は持ち込まない(既定)。問いには「メモはこの端末に残る」を添える。
      await c.read(orgateAccountProvider.notifier).adoptLogin({'accountId': 'acc-a', 'accessToken': 'tok-a'});
      expect(asked.single.memoCount, 1);
      expect(asked.single.initial, isEmpty, reason: 'ログインでは既定で持ち込まない (D-461)');
      final local = c.read(rasqAccountsProvider).value!.accounts.firstWhere((a) => a.id == RasqAccountsNotifier.localId);
      expect(local.sessionKeys, [_snsA.key, _snsB.key]);

      // 仮のページの「@alice へ引き継ぐ」: はじめは全部選ばれている。B だけ外して引き継ぐ。
      answer = (q) => {...q.initial}..remove(_snsB.key);
      final target = c.read(rasqAccountsProvider).value!.centralRecord('acc-a')!;
      final sessions = guestBundleSessions((await c.read(sessionsProvider.future)).allSessions, local.sessionKeys);
      final n = await carryGuestBundle(c.read, target: target, sessions: sessions, memoCount: 1);
      expect(n, 1);
      expect(asked.last.initial, {_snsA.key, _snsB.key});
      final ledger = c.read(rasqAccountsProvider).value!;
      expect(ledger.current!.id, 'central-acc-a');
      expect(ledger.centralRecord('acc-a')!.sessionKeys, [_snsA.key]);
      expect(ledger.accounts.firstWhere((a) => a.id == RasqAccountsNotifier.localId).sessionKeys, [_snsB.key]);
      // syncBundle で RASQ アカウントのバンドルへ写した(足すだけ)。
      expect(puts, contains(_snsA.key));
      expect(bundle, {_snsA.key});
      // メモは移さない(この端末の「この端末のみ」に残る)。
      expect(c.read(guestMemosProvider)['local-device']!.single.text, '端末のメモ');
    });
  });

  group('タイムラインバンドル (D-840)', () {
    const accounts = ['@alice_sns@example.test', '@bob_sns@example.test'];
    Post post(String id, String account, DateTime at) {
      final a = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: account);
      return Post(id: id, account: a, author: UserSummary(id: 'u-$account', account: a, displayName: account), createdAt: at, body: '$account の投稿');
    }

    List<GraphNode> members(NodeGraph g) => [for (final n in g.nodes) if (n.id.startsWith('s0.a')) n];
    List<BundleAccount> ba(List<String> xs) => [for (final x in xs) BundleAccount(x)];
    String input(GraphNode n, String label) => n.inputs.firstWhere((p) => p.label == label).value ?? '';

    test('コンポーネント 1 つ → ハブとアカウントごとの取得ノード。全部のアカウントの TL を合流して実行できる', () async {
      const cfg = TlConfig(sources: [TlSourceComponent(tl: '${bundleTlKindPrefix}local')], algorithms: [TlAlgorithmComponent(type: 'chrono')]);
      expect(TlConfig.fromJson(cfg.toJson()).sources.single.bundleTl, 'local');
      final g = compileTlConfig(cfg, scope: 'tl.node:1', bundleAccounts: ba(accounts));
      final hub = g.nodes.firstWhere((n) => n.type == bundleNodeType);
      expect([for (final m in members(g)) input(m, 'アカウント')], accounts);
      expect({for (final m in members(g)) input(m, 'TL')}, {'local'});
      expect([for (final e in g.edges) if (e.to == hub.id && !e.toIcon) e.toPort], [1, 2]);
      expect(hub.inputs.length, 3, reason: 'TL の設定 + アカウントの口 2 つ');
      expect(g.nodes.every((n) => n.x >= 24), isTrue, reason: '左にはみ出したら全体を右へずらす');

      final fetched = <String>[];
      final out = await runNodeGraph(g, fetch: (kid) async {
        fetched.add(kid);
        final who = kid.contains('alice') ? 'alice_sns' : 'bob_sns';
        return [post('$who-1', who, kid.contains('alice') ? DateTime(2026, 12, 6, 9) : DateTime(2026, 12, 6, 10))];
      });
      expect(fetched, ['acct:@alice_sns@example.test|local', 'acct:@bob_sns@example.test|local']);
      expect([for (final p in out!) p.id], ['bob_sns-1', 'alice_sns-1']);
    });

    test('アカウントの追加 / 削除で取得ノードを並べ直す。変わらなければ同じグラフのまま', () {
      const cfg = TlConfig(sources: [TlSourceComponent(tl: '${bundleTlKindPrefix}home'), TlSourceComponent(tl: 'home', account: '@alice_sns@example.test')]);
      final g = compileTlConfig(cfg, scope: 'tl.home', bundleAccounts: ba(accounts));
      expect(identical(relayoutBundleNodes(g, ba(accounts)), g), isTrue);

      // 追加: 3 つ目の口に、3 つ目の取得ノード。ハブの外の取得ノード(s1)やマージ・終端はそのまま。
      const three = [...accounts, '@carol@misskey.test'];
      final added = relayoutBundleNodes(g, ba(three));
      final hub = added.nodes.firstWhere((n) => n.type == bundleNodeType);
      expect([for (final m in members(added)) input(m, 'アカウント')], three);
      expect([for (final e in added.edges) if (e.to == hub.id && !e.cond && !e.toIcon) e.toPort], [1, 2, 3]);
      expect(added.nodes.where((n) => n.id == 's1' || n.id == 't0' || n.type == 'merge').length, 3);
      // 縦に等間隔で、ハブの左に並ぶ。
      final ys = [for (final m in members(added)) m.y];
      expect(ys[1] - ys[0], ys[2] - ys[1]);
      expect(members(added).every((m) => m.x < hub.x), isTrue);

      // 削除: いなくなったアカウントの取得ノードと辺が消え、口が詰まる。
      final removed = relayoutBundleNodes(added, ba(const ['@carol@misskey.test']));
      expect([for (final m in members(removed)) input(m, 'アカウント')], ['@carol@misskey.test']);
      expect(removed.edges.where((e) => e.from.startsWith('s0.a')).map((e) => (e.from, e.toPort)), [('s0.a0', 1)]);
      expect(removed.nodes.firstWhere((n) => n.type == bundleNodeType).inputs.length, 2);

      // 保存して読み直し(JSON)、カタログの追従 (D-113) をしても、アカウントの口は残る。
      final reloaded = upgradeGraphNodes(NodeGraph.fromJson((jsonDecode(jsonEncode(removed.toJson())) as Map).cast<String, Object?>()), {for (final e in builtinNodeCatalog) e.type: e});
      expect(identical(relayoutBundleNodes(reloaded, ba(const ['@carol@misskey.test'])), reloaded), isTrue);
    });

    test('ノードエディタで手で置いたハブ(取得ノードなし)にも並べる', () {
      final hub = builtinNodeCatalog.firstWhere((e) => e.type == bundleNodeType).instantiate('n5', const Offset(400, 200));
      final t = builtinNodeCatalog.firstWhere((e) => e.type == 'timeline').instantiate('n6', const Offset(700, 200));
      final g = NodeGraph(nodes: [hub, t], edges: const [GraphEdge(from: 'n5', fromPort: 0, to: 'n6', toPort: 0)]);
      final out = relayoutBundleNodes(g, ba(accounts));
      expect([for (final n in out.nodes) if (isBundleMemberOf(hub, n.id)) n.id], ['n5.a0', 'n5.a1']);
      expect(out.edges.where((e) => e.to == 'n6').length, 1);
    });

    test('D-981: アカウントごとに、ハブの TL 種別にいちばん近いその SNS の TL。近いものが無い SNS は入れない', () {
      const misskey = BundleAccount('@m@misskey.test', timelines: [('home', 'ホーム'), ('social', 'ソーシャル'), ('local', 'ローカル'), ('global', 'グローバル')]);
      const mastodon = BundleAccount('@d@mastodon.test', timelines: [('home', 'ホーム'), ('public:local', 'ローカル'), ('federated', '連合')]);
      const bluesky = BundleAccount('@b.bsky.social@bsky.social', timelines: [('home', 'Following'), ('discover', 'Discover')]);
      const all = [misskey, mastodon, bluesky];
      String tlOf(NodeGraph g, String account) => input(members(g).firstWhere((m) => input(m, 'アカウント') == account), 'TL');

      final local = compileTlConfig(const TlConfig(sources: [TlSourceComponent(tl: '${bundleTlKindPrefix}local')]), scope: 'tl.node:1', bundleAccounts: all);
      expect([for (final m in members(local)) input(m, 'アカウント')], ['@m@misskey.test', '@d@mastodon.test'], reason: 'ローカルの無い Bluesky は入れない');
      expect(tlOf(local, '@d@mastodon.test'), 'public:local', reason: 'id が違っても名前で寄せる');

      final global = compileTlConfig(const TlConfig(sources: [TlSourceComponent(tl: '${bundleTlKindPrefix}global')]), scope: 'tl.node:1', bundleAccounts: all);
      expect(tlOf(global, '@d@mastodon.test'), 'federated', reason: '連合 = グローバル');
      expect(members(global).length, 2);

      final home = compileTlConfig(const TlConfig(sources: [TlSourceComponent(tl: '${bundleTlKindPrefix}home')]), scope: 'tl.node:1', bundleAccounts: all);
      expect(members(home).length, 3);
      // 並び直しても変わらない(同じグラフ)。
      expect(identical(relayoutBundleNodes(home, all), home), isTrue);
    });

    test('D-981: 前のグラフに入っていた関係ない SNS の取得ノードは、並べ直しで外れる', () {
      const misskey = BundleAccount('@m@misskey.test', timelines: [('home', 'ホーム'), ('local', 'ローカル')]);
      const bluesky = BundleAccount('@b.bsky.social@bsky.social', timelines: [('home', 'Following')]);
      // 前の形(種別をそのまま、TL の分からないアカウント)で作ったグラフ。
      final old = compileTlConfig(const TlConfig(sources: [TlSourceComponent(tl: '${bundleTlKindPrefix}local')]), scope: 'tl.node:1', bundleAccounts: const [BundleAccount('@m@misskey.test'), BundleAccount('@b.bsky.social@bsky.social')]);
      expect(members(old).length, 2);
      final fixed = relayoutBundleNodes(old, const [misskey, bluesky]);
      expect([for (final m in members(fixed)) input(m, 'アカウント')], ['@m@misskey.test']);
      expect(fixed.nodes.firstWhere((n) => n.type == bundleNodeType).inputs.length, 2);
    });

    test('D-981: TL の近さ(別名と文字の近さ)', () {
      expect(matchBundleTl('home', const [('home', 'ホーム')])?.id, 'home');
      expect(matchBundleTl('global', const [('federated', 'Federated')])?.id, 'federated');
      expect(matchBundleTl('local', const [('discover', 'Discover'), ('home', 'Following')]), isNull);
      expect(bundleMembersFor('local', const [BundleAccount('@x@y')]), [('@x@y', 'local')], reason: 'TL が分からなければ前と同じ');
    });
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/search/media_search.dart';
import 'package:rasq_client/features/search/search_cdn.dart';
import 'package:rasq_client/features/search/search_filter_bar_view.dart';
import 'package:rasq_client/features/settings/search_cdn_screen.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show settingsAreaProvider;
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import 'support/fake_slot_runtime.dart';

/// 検索 / トレンドの CDN (D-620、docs/SEARCH_CDN.md): 宣言、検索欄の +、添付で探す、プラグインの整え。
void main() {
  const discovery = {
    'protocol': 'rasq-search-cdn/1',
    'name': 'テストの CDN',
    'sns': [
      {'kind': 'misskey', 'hosts': ['*']}
    ],
    'media': {
      'endpoint': '/rasq/v1/media-search',
      'types': [
        {'type': 'image', 'accept': ['image/*'], 'maxBytes': 1000},
        {'type': 'x-sketch', 'accept': ['image/png'], 'maxBytes': 1000},
      ],
      'embedding': {'model': 'm1', 'dimensions': 2},
    },
  };

  /// CDN の口(宣言とメディアで探す)を覚える。
  (http.Client, List<Map<String, Object?>>) cdn({Object? declared = discovery, int searchStatus = 200}) {
    final bodies = <Map<String, Object?>>[];
    final client = MockClient((req) async {
      http.Response json(Object? b, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(b)), code, headers: {'content-type': 'application/json'});
      if (req.url.path == '/.well-known/rasq-search-cdn') return declared == null ? http.Response('', 404) : json(declared);
      if (req.url.path == '/rasq/v1/media-search') {
        bodies.add((jsonDecode(req.body) as Map).cast<String, Object?>());
        if (searchStatus != 200) return json({'error': {'code': '$searchStatus', 'message': 'だめ'}}, searchStatus);
        return json({
          'model': 'm1',
          'items': [
            {
              'ref': {'kind': 'misskey', 'host': 'misskey.example', 'id': '9a01', 'url': 'https://misskey.example/notes/9a01'},
              'score': 0.93,
              'media': {'type': 'image', 'url': null, 'thumbnailUrl': null},
              'preview': {'text': '夕焼けがきれい', 'author': {'handle': 'taro', 'displayName': 'たろう'}},
            }
          ],
        });
      }
      return http.Response('', 404);
    });
    return (client, bodies);
  }

  ProviderContainer container(http.Client client, {List<SlotPlugin> plugins = const []}) {
    final c = ProviderContainer(overrides: [
      sessionStorageProvider.overrideWithValue(MemorySessionStorage({'search.cdn.v1': jsonEncode({'url': 'https://cdn.example'})})),
      searchCdnHttpProvider.overrideWithValue(client),
      searchMediaPluginsProvider.overrideWithValue(plugins),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('宣言: 取り決めの大きい方の数字が 1 のときだけ使う。メディアの種類は画像 / 音声 / 動画と、同じ種類のプラグインのもの', () async {
    expect(searchCdnProtocolSupported('rasq-search-cdn/1'), isTrue);
    expect(searchCdnProtocolSupported('rasq-search-cdn/1.4'), isTrue);
    expect(searchCdnProtocolSupported('rasq-search-cdn/2'), isFalse);
    final (client, _) = cdn();
    final c = container(client);
    await c.read(settingsAreaProvider(searchCdnArea).future);
    final info = await c.read(searchCdnInfoProvider.future);
    expect(info!.hasMedia, isTrue);
    expect(info.embeddingModel, 'm1');
    c.listen(searchMediaTypesProvider, (_, _) {});
    await c.read(searchMediaPluginTypesProvider.future);
    expect([for (final t in c.read(searchMediaTypesProvider)) t.type], ['image'], reason: 'x-sketch はプラグインが無いので出さない');

    final (bad, _) = cdn(declared: {'protocol': 'rasq-search-cdn/2', 'media': discovery['media']});
    final c2 = container(bad);
    await c2.read(settingsAreaProvider(searchCdnArea).future);
    expect(await c2.read(searchCdnInfoProvider.future), isNull, reason: '知らない取り決め');
  });

  testWidgets('プラグインの種類は、宣言に同じ種類があるときだけ。送る前に整え、特徴量ならファイルは送らない', (tester) async {
    final rt = FakeSlotRuntime(
      manifest: {'id': 't.sketch', 'name': '手描き', 'version': '0.1.0', 'kind': 'action', 'slots': [SlotIds.searchMedia]},
      handler: (self, fn, args) {
        if (fn == 'search.media.types') {
          return {
            'types': [
              {'type': 'x-sketch', 'label': '手描き', 'accept': ['image/png']},
              {'type': 'x-smell', 'label': 'におい'},
            ]
          };
        }
        if (fn == 'search.media.prepare') return {'embedding': [0.5, 0.5], 'model': 'm1'};
        return null;
      },
    );
    final plugin = SlotPlugin(manifest: SlotManifest.fromJson(rt.manifest), source: 'asset:t', runtime: rt);
    final (client, bodies) = cdn();
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({'search.cdn.v1': jsonEncode({'url': 'https://cdn.example'})})),
        searchCdnHttpProvider.overrideWithValue(client),
        searchMediaPluginsProvider.overrideWithValue([plugin]),
      ],
      child: Consumer(builder: (context, r, _) {
        ref = r;
        r.watch(searchMediaTypesProvider);
        return const SizedBox();
      }),
    ));
    await tester.runAsync(() async {
      await ref.read(searchCdnInfoProvider.future);
      await ref.read(searchMediaPluginTypesProvider.future);
    });
    await tester.pump();
    final types = ref.read(searchMediaTypesProvider);
    expect([for (final t in types) t.type], ['image', 'x-sketch'], reason: 'x-smell は宣言に無い');
    final sketch = types.last;
    expect(sketch.pluginId, 't.sketch');
    final hits = await tester.runAsync(() => runMediaSearch(ref, SearchAttachment(type: sketch, name: 'a.png', bytes: Uint8List.fromList([1, 2, 3])), text: '夕焼け'));
    expect(hits!.single.text, '夕焼けがきれい');
    expect(bodies.single, {'type': 'x-sketch', 'limit': 20, 'text': '夕焼け', 'embedding': [0.5, 0.5], 'model': 'm1'}, reason: 'data は送らない');
  });

  group('検索欄', () {
    Future<ProviderContainer> pump(WidgetTester tester, http.Client client) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final manager = OverlayManager();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(MemorySessionStorage({'search.cdn.v1': jsonEncode({'url': 'https://cdn.example'})})),
          searchCdnHttpProvider.overrideWithValue(client),
          searchMediaPluginsProvider.overrideWithValue(const []),
          overlayManagerProvider.overrideWithValue(manager),
          searchMediaPickerProvider.overrideWithValue((type) async => SearchAttachment(type: type, name: 'sunset.jpg', bytes: Uint8List.fromList(List.filled(10, 7)), mime: 'image/jpeg')),
        ],
        child: MaterialApp(
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OverlayHost(manager: manager, child: const Scaffold(body: Padding(padding: EdgeInsets.all(8), child: SearchFilterBox(showMediaSearch: true)))),
        ),
      ));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(SearchFilterBox)));
    }

    testWidgets('CDN にメディアの口があれば + → 種類の FOW → 添付の行(欄が広がる)→ 探す → 結果', (tester) async {
      final (client, bodies) = cdn();
      await pump(tester, client);
      await tester.tap(find.byKey(const ValueKey('search.media.add')));
      await tester.pumpAndSettle();
      expect(find.text('添付するメディア'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('search.media.type.image')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('search.media.attachment')), findsOneWidget);
      expect(find.textContaining('sunset.jpg'), findsOneWidget);
      expect(tester.widget<RasqExpandableSearchBox>(find.byType(RasqExpandableSearchBox)).expanded, isTrue, reason: '添付があれば開いたまま');
      await tester.enterText(find.byType(TextField), '夕焼け');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byType(MediaSearchScreen), findsOneWidget);
      expect(find.text('夕焼けがきれい'), findsOneWidget);
      expect(find.text('93%'), findsOneWidget);
      expect(bodies.single['type'], 'image');
      expect(bodies.single['text'], '夕焼け');
      expect(base64Decode(bodies.single['data']! as String), List.filled(10, 7));
    });

    testWidgets('CDN にメディアの口が無ければ + は出ない。添付は × で外せる', (tester) async {
      final (none, _) = cdn(declared: {'protocol': 'rasq-search-cdn/1'});
      await pump(tester, none);
      expect(find.byKey(const ValueKey('search.media.add')), findsNothing);
    });

    testWidgets('CDN の誤りは結果の画面で知らせる。添付は × で外せる', (tester) async {
      final (client, _) = cdn(searchStatus: 400);
      final c = await pump(tester, client);
      await tester.tap(find.byKey(const ValueKey('search.media.add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search.media.type.image')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search.media.search')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('search.media.error')), findsOneWidget);
      expect(find.textContaining('だめ'), findsOneWidget);
      await tester.tap(find.byTooltip('戻る'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search.media.remove')));
      await tester.pumpAndSettle();
      expect(c.read(searchAttachmentProvider), isNull);
      expect(find.byKey(const ValueKey('search.media.attachment')), findsNothing);
    });
  });

  testWidgets('設定の画面: URL を入れて保存すると宣言を読み、つながりとメディアの種類を出す', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final (client, _) = cdn();
    late ProviderContainer c;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
        searchCdnHttpProvider.overrideWithValue(client),
      ],
      child: Consumer(builder: (context, ref, _) {
        c = ProviderScope.containerOf(context);
        return MaterialApp(
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SearchCdnScreen(),
        );
      }),
    ));
    await tester.pumpAndSettle();
    expect(find.text('未設定(各 SNS から直接読みます)'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('searchCdn.url')), 'https://cdn.example');
    await tester.tap(find.byKey(const ValueKey('searchCdn.save')));
    await tester.pumpAndSettle();
    expect(c.read(searchCdnUrlProvider), Uri.parse('https://cdn.example'));
    expect(find.text('つながっています: テストの CDN'), findsOneWidget);
    expect(find.text('image / x-sketch'), findsOneWidget);
  });
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/features/store/store_featured.dart';
import 'package:rasq_client/features/store/store_home_screen.dart' show storeHomeArea;
import 'package:rasq_client/features/store/store_providers.dart';
import 'package:rasq_client/features/store/store_tile.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fake_store_client.dart';
import 'support/fakes.dart';

/// D-945 ストアのホームのおすすめ / ストーリー、D-946 プラグインタイルの表示(外枠のみ / モノクロ / カラー)。
void main() {
  test('GET /store/home の読み: 形の違うものは落とす。表紙は https だけ、知らない種類は記事', () {
    final x = StoreHomeExtras.fromJson({
      'featured': [
        {'pluginId': 'a', 'blurb': {'ja': 'いい'}},
        {'pluginId': ''},
        {'id': 'b'},
      ],
      'stories': [
        {'id': 's1', 'kind': 'interview', 'title': {'ja': '題'}, 'page': {'t': 'Column'}, 'coverUrl': 'https://x/c.png', 'pluginIds': ['a', 3], 'reward': {'points': 50}},
        {'id': 's2', 'kind': '???', 'title': {'ja': '題'}, 'page': {'t': 'Column'}, 'coverUrl': 'http://x/c.png'},
        {'id': 's3', 'title': {}, 'page': {'t': 'Column'}},
        {'id': 's4', 'title': {'ja': '題'}, 'page': 'x'},
      ],
    });
    expect([for (final f in x.featured) (f.pluginId, f.blurb['ja'])], [('a', 'いい')]);
    expect([for (final s in x.stories) s.id], ['s1', 's2']);
    expect((x.stories[0].kind, x.stories[0].coverUrl.toString(), x.stories[0].pluginIds.join(','), x.stories[0].rewardPoints), (StoreStoryKind.interview, 'https://x/c.png', 'a', 50));
    expect((x.stories[1].kind, x.stories[1].coverUrl), (StoreStoryKind.article, null));
  });

  test('タイルの表示の読み: 知らない値はカラー', () {
    expect(StoreTileStyle.fromWire('outline'), StoreTileStyle.outline);
    expect(StoreTileStyle.fromWire('mono'), StoreTileStyle.mono);
    expect(StoreTileStyle.fromWire(null), StoreTileStyle.color);
    expect(StoreTileStyle.fromWire('rainbow'), StoreTileStyle.color);
  });

  const extras = StoreHomeExtras(
    featured: [
      StoreFeatured(pluginId: 'net.example.siglip-reco', blurb: {'ja': 'TL のおすすめを端末で'}),
      StoreFeatured(pluginId: 'net.example.dict-sort'),
      StoreFeatured(pluginId: 'net.example.not-listed'),
    ],
    stories: [
      StoreStory(id: 'iv', kind: StoreStoryKind.interview, title: {'ja': '開発者に聞いた'}, summary: {'ja': 'きっかけ'}, page: {'t': 'Text', 'p': {'text': '本文です'}}, pluginIds: ['net.example.siglip-reco']),
      StoreStory(id: 'rw', kind: StoreStoryKind.reward, title: {'ja': '50 ポイント'}, page: {'t': 'Column'}, rewardPoints: 50),
    ],
  );

  Future<ProviderContainer> pump(WidgetTester tester, {StoreHomeExtras home = extras}) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: MockData.timeline))),
        storeClientProvider.overrideWithValue(FakeStoreClient()),
        storeHomeExtrasProvider.overrideWith((ref) async => home),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push(Routes.store);
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('おすすめ(運営のひとこと)→ その直下にストーリー → トレンド → 新着。おすすめは横にスワイプ。載っていないプラグインは飛ばす', (tester) async {
    await pump(tester);
    final featured = find.byKey(const ValueKey('store.home.featured'));
    final stories = find.byKey(const ValueKey('store.home.stories'));
    final trending = find.byKey(const ValueKey('store.home.trending'));
    expect(featured, findsOneWidget);
    expect(tester.getTopLeft(featured).dy < tester.getTopLeft(stories).dy, isTrue);
    expect(tester.getTopLeft(stories).dy < tester.getTopLeft(trending).dy, isTrue);
    expect(find.descendant(of: featured, matching: find.text('おすすめ')), findsOneWidget);
    expect(find.text('TL のおすすめを端末で'), findsOneWidget);
    expect(find.byKey(const ValueKey('store.featured.net.example.not-listed')), findsNothing);
    // 2 枚目へ: 指で左へ送る(右から次が出てくる)。
    final first = tester.getTopLeft(find.byKey(const ValueKey('store.featured.net.example.siglip-reco')));
    await tester.fling(find.byKey(const ValueKey('store.home.featured.pages')), const Offset(-300, 0), 800);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const ValueKey('store.featured.net.example.dict-sort'))).dx, lessThan(first.dx + 40));
    // ストーリーを開く → 本文と記事のプラグイン。
    await tester.tap(find.byKey(const ValueKey('store.story.iv')));
    await tester.pumpAndSettle();
    expect(find.text('開発者に聞いた'), findsOneWidget);
    expect(find.text('本文です'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('store.story.plugins')), matching: find.byKey(const ValueKey('store.tile.net.example.siglip-reco'))), findsOneWidget);
  });

  testWidgets('ポイントリワードのストーリー: 受け取りは準備中で押せない', (tester) async {
    final c = await pump(tester);
    c.read(routerProvider).push(Routes.storeStory('rw'));
    await tester.pumpAndSettle();
    final button = tester.widget<ButtonStyleButton>(find.byKey(const ValueKey('store.story.reward')));
    expect(button.onPressed, isNull);
    expect(find.text('50 ポイントを受け取る(準備中)'), findsOneWidget);
  });

  testWidgets('運営が選んでいなければ、おすすめもストーリーも出さない(ふだんの並びのまま)', (tester) async {
    await pump(tester, home: const StoreHomeExtras());
    expect(find.byKey(const ValueKey('store.home.featured')), findsNothing);
    expect(find.byKey(const ValueKey('store.home.stories')), findsNothing);
    expect(find.byKey(const ValueKey('store.home.trending')), findsOneWidget);
  });

  testWidgets('D-946 タイルの表示: 管理ページで外枠のみ → 縁だけ / モノクロ → 絵が白黒 / カラー → 種別の色', (tester) async {
    final c = await pump(tester, home: const StoreHomeExtras());
    const id = 'net.example.siglip-reco';
    final tile = find.byKey(const ValueKey('store.tile.$id')).first;
    Material material() => tester.widget<Material>(tile);
    expect((material().shape! as RoundedRectangleBorder).side, BorderSide.none);
    expect(find.descendant(of: tile, matching: find.byType(ColorFiltered)), findsNothing);

    await tester.tap(find.byKey(const ValueKey('store.home.manage')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('store.manage.tileStyle.outline')));
    await tester.pumpAndSettle();
    expect(c.read(settingsAreaProvider(storeHomeArea)).value?['tileStyle'], 'outline');
    c.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect((material().shape! as RoundedRectangleBorder).side.width, 1.5);
    expect(material().color, Theme.of(tester.element(tile)).colorScheme.surface);

    await c.read(settingsAreaProvider(storeHomeArea).notifier).set('tileStyle', 'mono');
    await tester.pumpAndSettle();
    expect((material().shape! as RoundedRectangleBorder).side, BorderSide.none);
    expect(find.descendant(of: tile, matching: find.byType(ColorFiltered)), findsWidgets);
  });
}

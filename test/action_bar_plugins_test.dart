import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha512;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/home/action_bar_config.dart';
import 'package:rasq_client/features/home/action_bar_plugins.dart';
import 'package:rasq_client/features/home/plugin_actions.dart';
import 'package:rasq_client/features/nodeprog/search_palette.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/store/rasqpkg.dart';
import 'package:rasq_client/features/store/store_client.dart' show storeSamplePluginId;
import 'package:rasq_client/features/store/store_models.dart';
import 'package:rasq_client/features/store/store_providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fake_rasqpkg.dart';
import 'support/fake_slot_runtime.dart';
import 'support/fake_store_client.dart';
import 'support/fakes.dart';

/// アクションバーの編集からのプラグインの追加 / 削除 (D-846〜D-850)。
/// (+) の検索 FOW はノード検索と同じ部品(検索欄・カテゴリ・タイル)で、ストアのプラグインも出す。ストアの行を選ぶと
/// ストアのページと同じ確認シートを通して入れ、そのボタンをバーに置く。(…) は「バーから外す」と「アンインストール」。

const _id = 'net.example.later';
const _v = '0.1.0';

/// 投稿のバーに「後で読む」を 1 つ出すプラグイン(手動配置 = 構成に入れて初めて出る)。
const Map<String, Object?> _manifest = {
  'id': _id,
  'name': '後で読む',
  'version': _v,
  'kind': 'action',
  'description': '投稿を後で読むリストへ',
  'slots': ['post.action'],
  'permissions': ['fow.widget'],
  'actions': [
    {'id': 'later', 'label': '後で読む', 'icon': 'bookmark_border', 'tags': ['Later'], 'placement': 'manual'},
  ],
};

/// ストア役: 「後で読む」(投稿のバー向け)と、別の面向け(SNS)の掲載を足す。
class _Store extends FakeStoreClient {
  final Uint8List package = fakeRasqPackage(_manifest);
  int manifests = 0;

  static const _card = StorePluginDetail(id: _id, name: '後で読む', summary: '投稿を後で読むリストへ', version: _v, developerName: 'Example', pluginType: StorePluginType.post);

  @override
  Future<List<StorePluginCard>> search(String q, {Set<StoreFilter> filters = const {}}) async => [
        if (q.isEmpty || _card.name.contains(q)) _card,
        ...await super.search(q, filters: filters),
      ];
  @override
  Future<StorePluginDetail?> plugin(String pluginId) async => pluginId == _id ? _card : super.plugin(pluginId);
  @override
  Future<InstallManifest?> manifest(String pluginId, {String? version}) async {
    if (pluginId != _id) return super.manifest(pluginId, version: version);
    manifests++;
    return InstallManifest(pluginId: _id, version: _v, manifest: _manifest, artifacts: [StoreArtifact(id: 'bundle', sizeBytes: package.length, sha512: sha512.convert(package).toString())]);
  }

  @override
  Future<Uint8List> downloadArtifact(String pluginId, String artifactId, {String? version}) async => pluginId == _id ? package : super.downloadArtifact(pluginId, artifactId, version: version);
}

void main() {
  const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  Post post(String id, String body) => Post(id: id, account: acc, author: const UserSummary(id: 'u1', account: acc, displayName: 'テスター'), createdAt: DateTime(2026, 8, 31), body: body, url: Uri.parse('https://example.test/notes/$id'));
  final laterId = pluginActionId(_id, 'later');

  Future<(ProviderContainer, _Store)> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    final store = _Store();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => [post('p1', 'こんにちは')]))),
        storeClientProvider.overrideWithValue(store),
        rasqpkgZstdProvider.overrideWithValue(fakeZstdDecompress),
        slotRuntimeLoaderProvider.overrideWithValue(fakeSlotLoader({'store:$_id@$_v': () => FakeSlotRuntime(manifest: _manifest, handler: (_, fn, args) => null)})),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return (ProviderScope.containerOf(tester.element(find.byType(RasqApp))), store);
  }

  Future<void> openEditor(WidgetTester tester) async {
    await tester.tap(find.byTooltip('メニュー').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('アクションバーを編集'));
    await tester.pumpAndSettle();
  }

  /// 投稿のバーの (+) → プラグインの検索 FOW。
  Future<void> openSearch(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('actionbar.plugins.open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('actionbar.plugins.open')));
    await tester.pump(const Duration(milliseconds: 400)); // ストアへの問い合わせの待ち
    await tester.pumpAndSettle();
  }

  Future<void> tileMenu(WidgetTester tester, String id, String item) async {
    await tester.ensureVisible(find.byKey(ValueKey('actionbar.tile.menu.$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('actionbar.tile.menu.$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  test('ストアの種類の絞り込み (D-849): 投稿 / 全画面 / 加工画面 / ASTell の面ごと', () {
    expect(storeTypesForConfigKey('misskey:example.test:tester'), {StorePluginType.post, StorePluginType.custom});
    expect(storeTypesForConfigKey('viewer:misskey:example.test:tester'), {StorePluginType.post, StorePluginType.viewer, StorePluginType.custom});
    expect(storeTypesForConfigKey(editorImageConfigKey), {StorePluginType.composer, StorePluginType.custom});
    expect(storeTypesForConfigKey('astell:room'), {StorePluginType.astell, StorePluginType.custom});
  });

  testWidgets('検索 FOW (D-847): ノード検索と同じ部品(検索欄・並び替え / ジャンルのチップ・プラグインタイル)。カテゴリで「ストア」だけに絞れる、語で絞れる', (tester) async {
    final (c, _) = await pump(tester);
    await openEditor(tester);
    // SNS のボタンを 1 つ外しておく(外したものは (+) の候補に出る)。
    await tileMenu(tester, 'renote', '削除');
    await openSearch(tester);
    final fow = find.byKey(actionBarPluginSearchKey);
    expect(fow, findsOneWidget);
    expect(find.byType(SearchPaletteBar), findsOneWidget);
    expect(find.descendant(of: fow, matching: find.byType(RasqExpandableSearchBox)), findsOneWidget);
    // 入っているもの(外した SNS のボタン)とストアのプラグインが、同じプラグインタイルで並ぶ。
    expect(find.byKey(const ValueKey('actionbar.plugin.renote')), findsOneWidget);
    expect(find.byKey(const ValueKey('actionbar.store.$_id')), findsOneWidget);
    expect(tester.widget(find.byKey(const ValueKey('actionbar.store.$_id'))), isA<RasqPluginTile>());
    expect(tester.widget(find.byKey(const ValueKey('actionbar.plugin.renote'))), isA<RasqPluginTile>());
    expect(find.byKey(const ValueKey('actionbar.store.$storeSamplePluginId')), findsNothing); // SNS プラグインはバーに置くものではない
    // ∨ → ジャンルのチップ → 「ストア」。
    await tester.tap(find.descendant(of: fow, matching: find.byIcon(Icons.keyboard_arrow_down)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: fow, matching: find.textContaining('ジャンル')));
    await tester.pumpAndSettle();
    expect(c.read(overlayManagerProvider).contains('actionbar.search.genre'), isTrue);
    await tester.tap(find.text('ストア').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('actionbar.plugin.renote')), findsNothing);
    expect(find.byKey(const ValueKey('actionbar.store.$_id')), findsOneWidget);
    // 語で絞る(ストアにも同じ語で問い合わせる)。
    await tester.enterText(find.byKey(actionBarPluginSearchKey), '当たらない語');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('actionbar.store.$_id')), findsNothing);
    expect(find.text('見つかりません'), findsOneWidget);
  });

  testWidgets('追加 (D-846): ストアの行 → ストアと同じ確認シート。閉じたら何も入れない、入れたらそのボタンがバーに出る', (tester) async {
    final (c, _) = await pump(tester);
    final accountKey = fakeSession().account.key;
    await openEditor(tester);
    await openSearch(tester);
    await tester.tap(find.byKey(const ValueKey('actionbar.store.$_id')));
    await tester.pumpAndSettle();
    // 確認シート(権限・使う場所)。閉じる = キャンセル。
    expect(find.text('後で読む $_v をインストール'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('store.install.slots'))).data, 'post.action');
    c.read(overlayManagerProvider).close('store.install');
    await tester.pumpAndSettle();
    expect(c.read(installedPluginsProvider), isEmpty);
    expect(find.byKey(ValueKey('actionbar.tile.$laterId')), findsNothing);

    await openSearch(tester);
    await tester.tap(find.byKey(const ValueKey('actionbar.store.$_id')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('インストールする'));
    await tester.pumpAndSettle();
    expect(c.read(installedPluginsProvider).single.id, _id);
    expect(c.read(slotPluginsProvider).map((p) => p.source), ['store:$_id@$_v']);
    expect(c.read(slotActionSettingsProvider(accountKey)).isEnabled(laterId), isTrue);
    expect(c.read(actionBarConfigProvider(accountKey)).order, contains(laterId)); // 手動配置でも置かれる
    expect(find.byKey(ValueKey('actionbar.tile.$laterId')), findsOneWidget);
    expect(find.text('後で読む を入れて、ボタンを 1 個置きました'), findsOneWidget);
    // 入れたものはストアの行から消え、「入っているプラグイン」の側に出る(いまはバーにあるので出ない)。
    await openSearch(tester);
    expect(find.byKey(const ValueKey('actionbar.store.$_id')), findsNothing);
    expect(find.byKey(ValueKey('actionbar.plugin.$laterId')), findsNothing);
    c.read(overlayManagerProvider).close(actionBarPluginSearchFowId);
    await tester.pumpAndSettle();
  });

  testWidgets('削除 (D-848): 「バーから外す」はこのバーで無効にするだけ((+) から戻せる)、「アンインストール」は確かめてから端末から消す', (tester) async {
    final (c, _) = await pump(tester);
    final accountKey = fakeSession().account.key;
    await openEditor(tester);
    await openSearch(tester);
    await tester.tap(find.byKey(const ValueKey('actionbar.store.$_id')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('インストールする'));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('actionbar.tile.$laterId')), findsOneWidget);

    // SNS のボタンにはアンインストールは無い(SNS のボタンは「削除」のまま)。
    await tester.ensureVisible(find.byKey(const ValueKey('actionbar.tile.menu.reply')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('actionbar.tile.menu.reply')));
    await tester.pumpAndSettle();
    expect(find.text('削除'), findsOneWidget);
    expect(find.text('アンインストール'), findsNothing);
    c.read(overlayManagerProvider).close('actionbar.action.menu');
    await tester.pumpAndSettle();

    // バーから外す: プラグインは入ったまま。
    await tileMenu(tester, laterId, 'バーから外す');
    expect(c.read(slotActionSettingsProvider(accountKey)).isEnabled(laterId), isFalse);
    expect(c.read(installedPluginsProvider).single.id, _id);
    expect(find.byKey(ValueKey('actionbar.tile.$laterId')), findsNothing);
    // (+) の「入っているプラグイン」から戻す。
    await openSearch(tester);
    expect(find.byKey(ValueKey('actionbar.plugin.$laterId')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('actionbar.plugin.$laterId')));
    await tester.pumpAndSettle();
    expect(c.read(slotActionSettingsProvider(accountKey)).isEnabled(laterId), isTrue);
    expect(find.byKey(ValueKey('actionbar.tile.$laterId')), findsOneWidget);

    // アンインストール: 確認(やめたら何もしない)→ 端末から消える。
    await tileMenu(tester, laterId, 'アンインストール');
    expect(find.text('後で読む をアンインストールしますか？'), findsOneWidget);
    c.read(overlayManagerProvider).close('actionbar.uninstall', result: false);
    await tester.pumpAndSettle();
    expect(c.read(installedPluginsProvider), hasLength(1));
    await tileMenu(tester, laterId, 'アンインストール');
    await tester.tap(find.text('アンインストール').last);
    await tester.pumpAndSettle();
    expect(c.read(installedPluginsProvider), isEmpty);
    expect(c.read(slotPluginsProvider), isEmpty);
    expect(find.byKey(ValueKey('actionbar.tile.$laterId')), findsNothing);
    expect(find.text('後で読む をアンインストールしました'), findsOneWidget);
    // ストアの行に戻る。
    await openSearch(tester);
    expect(find.byKey(const ValueKey('actionbar.store.$_id')), findsOneWidget);
  });
}

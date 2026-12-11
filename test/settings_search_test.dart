import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/features/settings/settings_screen.dart';
import 'package:rasq_client/features/settings/settings_search.dart';
import 'package:rasq_client/features/settings/settings_sections.dart' show settingsWords;
import 'package:rasq_client/l10n/l10n.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 設定の検索 (D-385)。
void main() {
  Future<String?> fromDisk(String area) async {
    final f = File('assets/settings/$area.rrl.json');
    return f.existsSync() ? f.readAsString() : null;
  }

  test('索引: 節 / 行 / 設定ページの中の項目。当たりは名前が先、節で絞れる', () async {
    final index = await buildSettingsSearchIndex(fromDisk);
    expect(index.where((e) => e.row == null).map((e) => e.title), contains('アプリの外観'), reason: '節');
    // ページの中の項目(モーションの抑制 のページの「モーションを抑制する」)。
    final inPage = index.firstWhere((e) => e.title == 'モーションを抑制する');
    expect(inPage.path, ['アプリの外観', 'モーションの抑制']);
    expect(inPage.route, '/settings/dsl/appearance.motion');

    final hits = searchSettings(index, 'モーション');
    expect(hits.first.entry.title, 'モーションの抑制');
    expect(hits.map((h) => h.entry.title), contains('モーションを抑制する'));
    expect(searchSettings(index, '＋ ボタン').first.entry.title, '＋ ボタンの割り当て');
    expect(searchSettings(index, 'ダークモード').first.entry.route, Routes.settingsTheme, reason: '言い換え(キー)でも当たる');
    expect(searchSettings(index, 'ぜんぜん関係ないことば'), isEmpty);
    // 節で絞る。
    final astellOnly = searchSettings(index, 'トレンド', sections: {'astell'});
    expect(astellOnly, isNotEmpty);
    expect(astellOnly.every((h) => h.entry.sectionId == 'astell'), isTrue);
    expect(searchSettings(index, '', sections: {'rai'}).map((h) => h.entry.title), ['工程グラフの自動表示', 'RAi に渡すアクション'], reason: '語が無ければ節の行');
  });

  test('D-889: 完全に含まれていなくても当たる(かなの揺れ・半角カナ・語の順・英語の名前・打ち間違い)', () async {
    final index = await buildSettingsSearchIndex(fromDisk, alt: appL10nFor(const Locale('en')));
    expect(searchSettings(index, 'もーしょん').first.entry.title, 'モーションの抑制', reason: 'ひらがな');
    expect(searchSettings(index, 'ﾓｰｼｮﾝ').first.entry.title, 'モーションの抑制', reason: '半角カナ');
    expect(searchSettings(index, 'mosyon').map((h) => h.entry.title), contains('モーションの抑制'), reason: 'ローマ字');
    expect(searchSettings(index, 'ぷらぐいん'), isNotEmpty);
    expect(searchSettings(index, 'notification').first.entry.title, '通知', reason: 'ほかの言語の名前');
    expect(searchSettings(index, 'notifcation').first.entry.title, '通知', reason: '打ち間違い');
    expect(searchSettings(index, 'ぜんぜん関係ないことば'), isEmpty);
    expect(settingsNormalize('ﾃﾞｰﾀ　ＡＢＣ'), 'でーたabc');
  });

  test('D-867: メールの設定(アカウントのセキュリティ)は一覧にあり、「メール」などで当たる', () async {
    final index = await buildSettingsSearchIndex(fromDisk);
    final security = index.firstWhere((e) => e.route == '${Routes.settings}/security');
    expect(security.title, 'アカウントのセキュリティ');
    expect(security.sectionId, 'sns');
    for (final q in ['メール', 'メール設定', 'メールアドレス', 'パスワード', '確認コード']) {
      expect(searchSettings(index, q).first.entry.route, '${Routes.settings}/security', reason: q);
    }
    // 中国語の語は全角の「，」でも区切る。
    expect(settingsWords('主题，换肤,深色'), ['主题', '换肤', '深色']);
  });

  test('ページの部品から名前を拾う(お知らせの本文は拾わない)', () {
    final labels = settingsPageLabels(jsonDecode('{"t":"Column","c":[{"t":"Notice","p":{"title":"x","text":"長い説明"}},{"t":"SectionHeader","p":{"title":"見出し"}},{"t":"SwitchListTile","k":"a","p":{"title":"スイッチ"}}]}'));
    expect(labels, ['見出し', 'スイッチ']);
  });

  testWidgets('全ての設定の検索欄: トレンドと同じ角丸の欄。入れると当たった設定、押すとそのページ。押すと伸びて節のチップ', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (v) => const []))),
        settingsSearchIndexProvider.overrideWith((ref) => buildSettingsSearchIndex(fromDisk)),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).push(Routes.settings);
    await tester.pumpAndSettle();

    final box = find.byKey(settingsSearchKey);
    expect(tester.widget<RasqExpandableSearchBox>(box).expanded, isFalse);
    expect(find.text('プラグインの構成'), findsOneWidget, reason: '入れる前は一覧');
    await tester.tap(find.descendant(of: box, matching: find.byType(TextField)));
    await tester.pumpAndSettle();
    expect(tester.widget<RasqExpandableSearchBox>(box).expanded, isTrue, reason: '押すと伸びる');
    expect(find.descendant(of: box, matching: find.text('アプリの外観')), findsOneWidget, reason: '節のチップ');

    await tester.runAsync(() => c.read(settingsSearchIndexProvider.future));
    await tester.enterText(find.descendant(of: box, matching: find.byType(TextField)), 'モーション');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    final results = find.byKey(const ValueKey('settings.search.results'));
    expect(results, findsOneWidget);
    expect(find.descendant(of: results, matching: find.text('モーションを抑制する')), findsOneWidget);
    expect(find.descendant(of: results, matching: find.text('アプリの外観 › モーションの抑制')), findsWidgets, reason: 'パンくず');
    await tester.tap(find.byKey(const ValueKey('settings.search.hit.アプリの外観/モーションの抑制')));
    await tester.pumpAndSettle();
    expect(tester.widget<SettingsDslScreen>(find.byType(SettingsDslScreen)).area, 'appearance.motion');
  });
}

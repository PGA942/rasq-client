import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/compose/compose_providers.dart';
import 'package:rasq_client/features/home/post_row.dart';
import 'package:rasq_client/features/settings/composer_settings_screen.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/features/theme/icon_theme/icon_hint_defaults.dart';
import 'package:rasq_client/features/theme/icon_theme/icon_theme_codec.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// 表示の既定 (D-613) と、公開範囲の既定 (D-614)。
void main() {
  ProviderContainer container() {
    final c = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())]);
    addTearDown(c.dispose);
    return c;
  }

  group('D-613 アイコンに 3 ビットの無い人の既定', () {
    test('既定は丸・自動。設定で変えられ、アイコンの 3 ビットがあればそちらが勝つ', () async {
      final c = container();
      await c.read(settingsAreaProvider(timelineDisplayArea).future);
      expect(c.read(iconHintDefaultsProvider), (rounded: false, arrangement: RasqMediaArrangement.auto));
      await c.read(settingsAreaProvider(timelineDisplayArea).notifier).set(defaultIconShapeKey, 'rounded');
      await c.read(settingsAreaProvider(timelineDisplayArea).notifier).set(defaultMediaArrangementKey, 'verticalPacked');
      final d = c.read(iconHintDefaultsProvider);
      expect(d, (rounded: true, arrangement: RasqMediaArrangement.verticalPacked));
      expect(resolveIconHints(null, d), d, reason: '3 ビットが無ければ既定');
      const hint = IconThemeHint(2); // 縦・角丸なし・詰めない
      expect(resolveIconHints(hint, d), (rounded: false, arrangement: RasqMediaArrangement.vertical), reason: '3 ビットが勝つ');
    });

    testWidgets('投稿の行: アイコンの無い人は既定の形で出る', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final acc = fakeSession().account;
      final post = Post(id: 'p1', account: acc, author: UserSummary(id: 'u1', account: acc, displayName: '誰か'), createdAt: DateTime(2026, 11, 1), body: '本文');
      final storage = MemorySessionStorage({SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': acc.key})});
      late ProviderContainer c;
      await tester.pumpWidget(ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const [])))],
        child: Consumer(builder: (context, ref, _) {
          c = ProviderScope.containerOf(context);
          return MaterialApp(home: Scaffold(body: ListView(children: [PostRow(post: post, actions: const [], onAction: (_, {args = const {}}) async {})])));
        }),
      ));
      await tester.pumpAndSettle();
      expect(tester.widget<RasqPostTile>(find.byType(RasqPostTile)).avatarRounded, isFalse);
      await c.read(settingsAreaProvider(timelineDisplayArea).notifier).set(defaultIconShapeKey, 'rounded');
      await tester.pumpAndSettle();
      expect(tester.widget<RasqPostTile>(find.byType(RasqPostTile)).avatarRounded, isTrue);
    });
  });

  group('D-614 公開範囲の既定', () {
    test('既定は「前回の選択」(開き直しても変えない)。決めた範囲なら、開くたびにそれへ戻す', () async {
      final c = container();
      await c.read(settingsAreaProvider('composer.prefs').future);
      final store = c.read(composeOptionsProvider.notifier);
      store.setVisibility('home');
      await store.applyDefaultVisibility();
      expect(c.read(composeOptionsProvider).visibility, 'home', reason: '前回の選択のまま');
      await c.read(settingsAreaProvider('composer.prefs').notifier).set(composeDefaultVisibilityKey, 'followers');
      await store.applyDefaultVisibility();
      expect(c.read(composeOptionsProvider).visibility, 'followers');
      store.setVisibility('public');
      await store.applyDefaultVisibility();
      expect(c.read(composeOptionsProvider).visibility, 'followers', reason: '開くたびに既定へ');
      expect(composeDefaultVisibilityOf({composeDefaultVisibilityKey: 'nonsense'}), composeDefaultVisibilityLast);
    });

    testWidgets('設定の画面で選べる', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      late ProviderContainer c;
      await tester.pumpWidget(ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())],
        child: Consumer(builder: (context, ref, _) {
          c = ProviderScope.containerOf(context);
          return MaterialApp(
            locale: const Locale('ja'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ComposerSettingsScreen(),
          );
        }),
      ));
      await tester.pumpAndSettle();
      expect(tester.widget<RasqRadioListTile<String>>(find.byKey(const ValueKey('composerPrefs.defaultVisibility.last'))).groupValue, 'last');
      await tester.tap(find.byKey(const ValueKey('composerPrefs.defaultVisibility.home')));
      await tester.pumpAndSettle();
      expect(c.read(settingsAreaProvider('composer.prefs')).value?[composeDefaultVisibilityKey], 'home');
    });
  });
}

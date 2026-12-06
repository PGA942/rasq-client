import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/release_name.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/features/home/home_header.dart';
import 'package:rasq_client/features/home/timeline_hide.dart';
import 'package:rasq_client/features/notifications/notification_prefs.dart' show notificationPrefsProvider;
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/l10n/l10n.dart';
import 'package:rasq_client/shell/headers.dart';
import 'package:rasq_client/shell/nav.dart';
import 'package:rasq_client/shell/sidebar.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart' show TetheredPanel;
import 'package:rasq_models/rasq_models.dart' show NotificationKind;
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-429: 幅の広い画面(左にナビゲーションのレール)では、ヘッダーの左のアカウントのアイコンはレールの下端へ。
void main() {
  Future<void> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const [])))],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('広い画面: ホーム / 検索(第 3 カラム)のヘッダーにアイコンは無く、レールの一番上のアイコンでサイドバーが開く', (tester) async {
    await pump(tester, const Size(1280, 800));
    final rail = find.byKey(const ValueKey('rail.avatar'));
    expect(rail, findsOneWidget);
    expect(find.byType(RasqHeaderAvatarButton), findsOneWidget, reason: 'レールの 1 つだけ(ホームと第 3 カラムの検索のヘッダーには出さない)');
    expect(tester.getCenter(rail).dx, lessThan(72));
    expect(tester.getCenter(rail).dy, lessThan(100), reason: '一番上(狭い画面のヘッダーの左上と同じあたり、D-435)');
    final tabs = [for (final t in RasqNavTab.values) tester.getCenter(find.byTooltip(t.label).first).dy];
    expect(tabs.first, greaterThan(tester.getCenter(rail).dy), reason: 'タブはアイコンの下');
    for (var i = 1; i < tabs.length; i++) {
      expect(tabs[i] - tabs[i - 1], greaterThanOrEqualTo(64), reason: 'タブの間を広く');
    }
    await tester.tap(rail);
    await tester.pumpAndSettle();
    expect(find.byType(RasqSidebar), findsOneWidget);
    // D-597: バナーは 64 の高さ。版の番号はバナーの横ではなく、いちばん下の「Web コンソール」を引き上げると出る。
    expect(tester.getSize(find.byType(RasqLogo)).height, 64);
    final reveal = find.byKey(const ValueKey('sidebar.version.reveal'));
    expect(tester.getSize(reveal).height, 0, reason: 'ふだんは隠れている');
    final version = find.byKey(const ValueKey('sidebar.releaseName'));
    expect(tester.widget<Text>(version).data, rasqReleaseVersion);
    await tester.drag(find.byKey(const ValueKey('sidebar.version.pull')), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(tester.getSize(reveal).height, greaterThan(30), reason: '引き上げると出たまま');
    expect(tester.getTopLeft(version).dy, greaterThan(tester.getBottomLeft(find.text(appL10n.shellSidebarWebConsole)).dy), reason: '「Web コンソール」の下');
    expect(find.byTooltip(rasqReleaseName), findsOneWidget);
    await tester.drag(find.byKey(const ValueKey('sidebar.version.pull')), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(tester.getSize(reveal).height, 0, reason: '下へ引くとしまう');
  });

  testWidgets('狭い画面: これまでどおりヘッダーの左のアイコン(レールは無い)', (tester) async {
    await pump(tester, const Size(400, 800));
    expect(find.byKey(const ValueKey('rail.avatar')), findsNothing);
    expect(find.byType(RasqHeaderAvatarButton), findsOneWidget);
    expect(tester.getCenter(find.byType(RasqHeaderAvatarButton)).dy, lessThan(100), reason: 'ヘッダーの左');
  });

  testWidgets('広い画面でホームのヘッダーをしまったとき: アイコンはレールの 1 つだけ。押すとヘッダーを戻す (D-437)', (tester) async {
    await pump(tester, const Size(1280, 800));
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    await c.read(settingsAreaProvider(homeHeaderArea).notifier).set('collapsed', true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home.header.floating')), findsOneWidget);
    expect(find.byKey(const ValueKey('home.header.expand')), findsNothing, reason: '浮かべたアイコンは出さない');
    expect(find.byType(RasqHeaderAvatarButton), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rail.avatar')));
    await tester.pumpAndSettle();
    expect(c.read(homeHeaderCollapsedProvider), isFalse, reason: 'ヘッダーを戻す');
    expect(find.byType(RasqSidebar), findsNothing, reason: 'サイドバーは開かない');
    // 戻したあとは、これまでどおりサイドバー。
    await tester.tap(find.byKey(const ValueKey('rail.avatar')));
    await tester.pumpAndSettle();
    expect(find.byType(RasqSidebar), findsOneWidget);
  });

  testWidgets('狭い画面でしまったとき: これまでどおり浮かべたアイコン', (tester) async {
    await pump(tester, const Size(400, 800));
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    await c.read(settingsAreaProvider(homeHeaderArea).notifier).set('collapsed', true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home.header.expand')), findsOneWidget);
  });

  testWidgets('D-624: 📡RASQ の左端は下の SNS アカウントの @ハンドルの列に揃う、長押しで版の名前のチップ', (tester) async {
    await pump(tester, const Size(1280, 800));
    await tester.tap(find.byKey(const ValueKey('rail.avatar')));
    await tester.pumpAndSettle();
    final logo = find.byKey(const ValueKey('sidebar.logo'));
    // ロゴは Image.asset(幅は読み込み後に決まる)。このテストが単独で走る(CI の分割)と、まだ幅 0 で長押しが外れる。
    for (var i = 0; i < 50 && tester.getSize(logo).width == 0; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }
    final sidebar = tester.getRect(find.byType(RasqSidebar));
    final sns = find.byKey(const ValueKey('sidebar.account.sns'));
    if (sns.evaluate().isNotEmpty) {
      expect(tester.getTopLeft(logo).dx, closeTo(tester.getTopRight(sns.first).dx + RasqSpacing.sm, 1), reason: '@ハンドルの列に揃う');
    } else {
      expect(tester.getTopLeft(logo).dx - sidebar.left, closeTo(RasqSpacing.page + 16 + RasqSpacing.sm, 1));
    }
    expect(find.byKey(const ValueKey('sidebar.logo.versionChip')), findsNothing);
    await tester.longPress(logo);
    await tester.pumpAndSettle();
    final chip = find.byKey(const ValueKey('sidebar.logo.versionChip'));
    expect(chip, findsOneWidget);
    expect(find.descendant(of: chip, matching: find.text(rasqReleaseName)), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(chip, findsNothing, reason: '数秒で消える');
  });

  testWidgets('D-625: 狭い画面でヘッダーをしまうと、下のタブの行もしまう(広い画面はレールのまま)', (tester) async {
    await pump(tester, const Size(400, 800));
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    expect(find.byKey(const ValueKey('shell.footer')), findsOneWidget);
    await c.read(settingsAreaProvider(homeHeaderArea).notifier).set('collapsed', true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('shell.footer')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('home.header.expand')));
    await tester.pumpAndSettle();
    expect(c.read(homeHeaderCollapsedProvider), isFalse);
    expect(find.byKey(const ValueKey('shell.footer')), findsOneWidget, reason: 'ヘッダーを戻すとタブの行も戻る');
  });

  testWidgets('下のタブの長押し: ボタンにつながった見出しの無い FOW。ホームは「タブを一時的にしまう」、通知は既読も', (tester) async {
    await pump(tester, const Size(400, 800));
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    await tester.longPress(find.byKey(const ValueKey('shell.nav.longPress.home')).first);
    await tester.pumpAndSettle();
    expect(find.byType(TetheredPanel), findsOneWidget, reason: 'ボタンにつながった形');
    expect(find.text('全ての通知を既読'), findsNothing, reason: 'ホームには通知の既読は出さない');
    // 「タブを一時的にしまう」= いま開いている TL をしまう(既定はアプリを閉じるまで、2026-11-26)。
    final current = currentHomeTimelineId.value;
    expect(current, isNotNull);
    final tabsBefore = tester.widgetList(find.byType(Tab)).length;
    await tester.tap(find.text('タブを一時的にしまう'));
    await tester.pumpAndSettle();
    expect(c.read(hiddenTimelinesProvider).keys, [current]);
    expect(tester.widgetList(find.byType(Tab)).length, tabsBefore - 1);
    // もう一度長押し →「タブを再表示」で戻る。
    await tester.longPress(find.byKey(const ValueKey('shell.nav.longPress.home')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('タブを再表示'));
    await tester.pumpAndSettle();
    expect(c.read(hiddenTimelinesProvider), isEmpty);
    expect(tester.widgetList(find.byType(Tab)).length, tabsBefore);
    await tester.longPress(find.byKey(const ValueKey('shell.nav.longPress.notifications')).first);
    await tester.pumpAndSettle();
    expect(find.text('全ての通知を既読'), findsOneWidget);
    expect(find.text('タブを一時的にしまう'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    // ASTell: ルームを作成・検索・通知。
    await tester.longPress(find.byKey(const ValueKey('shell.nav.longPress.vc')).first);
    await tester.pumpAndSettle();
    expect(find.text('ルームを作成'), findsOneWidget);
    expect(find.text('ASTell の通知を切る'), findsOneWidget);
    await tester.tap(find.text('ASTell の通知を切る'));
    await tester.pumpAndSettle();
    expect(c.read(notificationPrefsProvider).isOn(NotificationKind.vc), isFalse);
  });

  testWidgets('横付き(レール)でも長押しのメニューが出る', (tester) async {
    await pump(tester, const Size(1280, 800));
    await tester.longPress(find.byKey(const ValueKey('shell.nav.longPress.home')).first);
    await tester.pumpAndSettle();
    expect(find.text('タブを一時的にしまう'), findsOneWidget);
  });
}

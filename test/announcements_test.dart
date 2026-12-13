import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/announcements_api.dart';
import 'package:rasq_client/features/announcements/announcement_providers.dart';
import 'package:rasq_client/features/learning/contribution.dart' show contributionArea;
import 'package:rasq_client/features/learning/learning_optout.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/shell/nav.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:sns_misskey/sns_misskey.dart';

import 'support/fakes.dart';

/// D-656: RASQ からのお知らせと学習の項目ごとの拒否 / D-657: SNS のサーバーからのお知らせ。
void main() {
  group('学習の項目の初期値', () {
    test('保存したもの → SNS → ON。拒否はどちらに保存したものでも勝つ。読めなければ OFF', () {
      LearningChoice of({bool? server, bool? device, SnsLearningSignal sns = SnsLearningSignal.none}) => resolveLearningChoice(server: server, device: device, sns: sns);
      expect(of().allow, isTrue, reason: '何も無ければ ON');
      expect(of().origin, LearningChoiceOrigin.fallback);
      expect(of(sns: SnsLearningSignal.refuses).allow, isFalse);
      expect(of(sns: SnsLearningSignal.unknown).allow, isFalse, reason: '読めなかったのは「無い」ではない');
      expect(of(server: false, device: true).allow, isFalse);
      expect(of(server: true, device: false).allow, isFalse);
      expect(of(server: true, sns: SnsLearningSignal.refuses).allow, isTrue, reason: '本人が保存したものが SNS より先');
      expect(of(device: false).origin, LearningChoiceOrigin.saved);
    });

    test('SNS の設定(AI の学習を拒否・クローラーを拒否)と記載', () {
      expect(snsRefusesLearning(settings: const {'preventAiLearning': true}), isTrue);
      expect(snsRefusesLearning(settings: const {'noCrawle': true}), isTrue);
      expect(snsRefusesLearning(bio: '絵を描きます。AI学習禁止'), isTrue);
      expect(snsRefusesLearning(fields: const ['policy: #NoAI']), isTrue);
      expect(snsRefusesLearning(settings: const {'preventAiLearning': false}, bio: '猫が好き'), isFalse);
      expect(MisskeyAccountSettings.read(const {'preventAiLearning': true})['preventAiLearning'], isTrue);
      expect(MisskeyAccountSettings.read(const {}).containsKey('preventAiLearning'), isFalse, reason: '持たない版は「設定が無い」');
    });
  });

  test('配られたお知らせの形: 違うものは落とし、言語が無ければ英語 → 日本語', () {
    expect(RasqAnnouncement.fromJson({'id': 'a', 'title': {'ja': '題'}}), isNull, reason: 'page が無い');
    expect(RasqAnnouncement.fromJson({'id': '', 'title': {'ja': '題'}, 'page': {'t': 'Column'}}), isNull);
    final a = RasqAnnouncement.fromJson({'id': 'a', 'title': {'ja': '題', 'en': 'Title'}, 'page': {'t': 'Column'}, 'publishedAt': '2026-11-22T00:00:00Z'})!;
    expect(RasqAnnouncement.localized(a.title, 'ja'), '題');
    expect(RasqAnnouncement.localized(a.title, 'ja-JP'), '題');
    expect(RasqAnnouncement.localized(a.title, 'ko'), 'Title');
  });

  group('通知の画面', () {
    const acc = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'me');
    final rasq = RasqAnnouncement(
      id: 'training',
      title: const {'ja': 'モデル訓練の開始', 'en': 'Model training'},
      page: const {
        't': 'Column',
        'c': [
          {
            't': 'Text',
            'p': {'text': '仕組みの説明'},
          },
          {
            't': 'Slot',
            'p': {'name': 'learning.preferences'},
          },
          {
            't': 'Slot',
            'p': {'name': 'unknown.frame'},
          },
        ],
      },
    );
    const sns = SnsAnnouncementItem(account: acc, announcement: SnsAnnouncement(id: 'm1', title: 'メンテナンス', text: '明日止まります'));

    Future<ProviderContainer> pump(WidgetTester tester, {bool admin = false}) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(MemorySessionStorage({
            SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
          })),
          pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
          rasqAnnouncementsProvider.overrideWith((ref) async => [rasq]),
          snsAnnouncementsProvider.overrideWith((ref) async => [sns]),
          snsAnnouncementsSupportedProvider.overrideWithValue(admin),
        ],
        child: const RasqApp(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(RasqNavTab.notifications.label).first);
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    }

    testWidgets('いちばん上にタイル → ページに枠のスイッチ → OFF を保存 → 既読で一覧から外れる', (tester) async {
      final c = await pump(tester);
      final tile = find.byKey(const ValueKey('announcement.rasq.training'));
      final snsTile = find.byKey(const ValueKey('announcement.sns.m1'));
      expect(tile, findsOneWidget);
      expect(snsTile, findsOneWidget);
      expect(tester.getTopLeft(tile).dy, lessThan(tester.getTopLeft(snsTile).dy), reason: 'RASQ → SNS の順');

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('仕組みの説明'), findsOneWidget);
      expect(find.byKey(const ValueKey('learning.preferences.frame')), findsOneWidget);
      final toggle = find.descendant(of: find.byKey(const ValueKey('learning.frame.relational')), matching: find.byType(Switch));
      expect(tester.widget<Switch>(toggle).value, isTrue, reason: '設定も記載も無ければ ON');
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(toggle).value, isFalse);
      expect(c.read(settingsAreaProvider(contributionArea)).value?['relational'], isFalse);

      await tester.tap(find.byKey(const ValueKey('announcement.read')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('announcement.page')), findsNothing);
      expect(tile, findsNothing, reason: '「すべて」は未読だけ');
      expect(snsTile, findsOneWidget);
    });

    testWidgets('SNS のお知らせ: 既読を SNS に書けなければ未読のまま', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('announcement.sns.m1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('明日止まります', findRichText: true), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('announcement.read')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('announcement.page')), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('announcement.read'))).onPressed, isNotNull);
    });

    testWidgets('運営のタブ (D-915): お知らせを読める SNS があるときだけ。サーバーのお知らせは既読も含めてここに', (tester) async {
      await pump(tester);
      expect(find.text('運営'), findsNothing);
    });

    testWidgets('運営のタブを開くと、サーバーのお知らせだけが並ぶ', (tester) async {
      await pump(tester, admin: true);
      expect(find.text('運営'), findsOneWidget);
      await tester.tap(find.text('運営'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('notifications.admin')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('notifications.admin')), matching: find.byKey(const ValueKey('announcement.sns.m1'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('notifications.admin')), matching: find.byKey(const ValueKey('announcement.rasq.training'))), findsNothing);
    });
  });
}

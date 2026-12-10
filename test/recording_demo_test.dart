import 'dart:async';

import 'package:flutter/material.dart' show ChoiceChip, InkWell, ValueKey;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/navigation.dart' show visibleLocationOf;
import 'package:rasq_client/app/providers.dart' show overlayManagerProvider;
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/device_plans/device_plans.dart';
import 'package:rasq_client/features/device_plans/device_plan_calendar.dart'
    show DevicePlansScreen;
import 'package:rasq_client/shell/third_column.dart' show thirdColumnProvider;
import 'package:rasq_design/rasq_design.dart'
    show RasqActionButton, RasqRadioListTile;

import 'package:rasq_client/features/demo/demo_data.dart';
import 'package:rasq_client/features/demo/recording_demo.dart';
import 'package:rasq_client/features/demo/demo_script.dart';

void main() {
  Future<void> verifyTour(WidgetTester tester, {required bool wide}) async {
    await tester.pumpWidget(
      DemoApp(data: DemoData(DateTime.now()), autoplay: true),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RasqApp)),
    );
    final router = container.read(routerProvider);
    final overlays = container.read(overlayManagerProvider);
    final chip = find.byKey(demoProgressChipKey);
    expect(chip.hitTestable(), findsOneWidget);
    expect(find.text('デモ 1/$demoSceneCount'), findsNothing);
    var elapsed = Duration.zero;
    const settle = Duration(milliseconds: 350);
    for (final scene in recordingScenes) {
      expect(
        visibleLocationOf(router.routerDelegate.currentConfiguration),
        scene.location,
      );
      for (final cue in scene.cues) {
        final topBefore = overlays.entries.lastOrNull;
        if (cue.operation == DemoOperation.choose) {
          final item = find.byKey(ValueKey(cue.target!));
          expect(item, findsOneWidget, reason: cue.label);
          expect(
            tester.widget<InkWell>(item).onTap,
            isNotNull,
            reason: cue.label,
          );
        }
        await tester.pump(cue.at - elapsed);
        await tester.pump(settle);
        elapsed = cue.at + settle;
        expect(
          tester.takeException(),
          isNull,
          reason: '${scene.location}: ${cue.operation.name}',
        );
        if (cue.expectedLocation case final expected?) {
          expect(
            visibleLocationOf(router.routerDelegate.currentConfiguration),
            expected,
            reason: cue.label,
          );
        }
        final operation = cue.operation;
        if (operation == DemoOperation.paneHistory && !wide) {
          expect(overlays.contains('thirdColumn.back'), isFalse);
        } else if (operation == DemoOperation.backToTimeline && wide) {
          expect(overlays.contains('thirdColumn.back'), isFalse);
          expect(container.read(thirdColumnProvider), isNull);
          expect(
            visibleLocationOf(router.routerDelegate.currentConfiguration),
            Routes.home,
          );
        } else if (operation == DemoOperation.threadInPane && wide) {
          expect(
            container.read(thirdColumnProvider)?.location,
            '/home/post/p1',
          );
        } else if (operation == DemoOperation.authorInPane && wide) {
          expect(
            container.read(thirdColumnProvider)?.previous?.location,
            '/home/post/p1',
          );
          expect(
            container.read(thirdColumnProvider)?.location,
            startsWith('/home/user/'),
          );
        } else if (operation == DemoOperation.plusEditShape) {
          await tester.tap(chip);
          await tester.pump();
          expect(find.text(cue.label), findsOneWidget);
          await tester.tap(chip);
          await tester.pump();
          expect(find.text(cue.label), findsNothing);
          expect(
            find.byWidgetPredicate(
              (widget) => widget.key.toString().startsWith("[<'exedit.object."),
            ),
            findsWidgets,
          );
        } else if (cue.target == 'dropdown.devicePlans.views.2' &&
            cue.second == 5) {
          expect(
            find.byKey(const ValueKey('devicePlans.monthRange')),
            findsOneWidget,
          );
        } else if (cue.target?.startsWith('exedit.shapeType.') ?? false) {
          final shape = find.byKey(ValueKey(cue.target!));
          expect(
            tester.widget<ChoiceChip>(shape).selected,
            isTrue,
            reason: cue.label,
          );
        } else if (cue.target?.startsWith('astell.shares.style.') == true ||
            cue.target?.startsWith('astell.holdMusic.source.') == true) {
          final row = tester.widget<RasqRadioListTile>(
            find.byKey(ValueKey(cue.target!)),
          );
          expect(row.groupValue, row.value, reason: cue.label);
        } else if (operation == DemoOperation.permission) {
          expect(
            overlays.contains('settings.sns.permission'),
            isTrue,
            reason: cue.label,
          );
        } else if (operation.overlayId case final id?) {
          expect(
            overlays.contains(id),
            isTrue,
            reason: '${scene.location}: ${operation.name}',
          );
        } else if (operation == DemoOperation.close && topBefore != null) {
          expect(overlays.contains(topBefore.id), isFalse, reason: scene.label);
        } else if (operation == DemoOperation.warning ||
            operation == DemoOperation.poll) {
          final key = operation == DemoOperation.warning
              ? 'composer.tool.cw'
              : 'composer.tool.poll';
          expect(
            tester.widget<RasqActionButton>(find.byKey(ValueKey(key))).done,
            isTrue,
          );
        }
      }
      if (scene.location == Routes.devicePlans) {
        final plans = container.read(devicePlansProvider).requireValue;
        expect(
          plans.map((plan) => plan.title),
          containsAll(['観測写真を整理', '打ち上げ反省会']),
        );
        expect(find.byType(DevicePlansScreen), findsOneWidget);
      }
      if (scene.duration == Duration.zero) break;
      await tester.pump(scene.duration - elapsed);
      await tester.pump(settle);
      elapsed = settle;
      expect(
        tester.takeException(),
        isNull,
        reason: 'Leaving ${scene.location}',
      );
    }
  }

  for (final width in [800.0, 1200.0]) {
    testWidgets('録画デモは実際のページとFOWを巡回する ($width)', (tester) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await verifyTour(tester, wide: width >= 840);
    });
  }

  testWidgets('Esc で自動巡回を止められる', (tester) async {
    await tester.pumpWidget(
      DemoApp(data: DemoData(DateTime.now()), autoplay: true),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RasqApp)),
    );
    final router = container.read(routerProvider);
    final overlays = container.read(overlayManagerProvider);
    await tester.pump(recordingScenes.first.cues.first.at);
    await tester.pumpAndSettle();
    expect(overlays.contains(DemoOperation.accounts.overlayId!), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, Routes.home);
    expect(find.byKey(demoProgressChipKey), findsNothing);
    expect(overlays.contains(DemoOperation.accounts.overlayId!), isFalse);
  });

  testWidgets('手動で別のページへ移ると自動巡回を止める', (tester) async {
    await tester.pumpWidget(
      DemoApp(data: DemoData(DateTime.now()), autoplay: true),
    );
    await tester.pumpAndSettle();
    final router = ProviderScope.containerOf(
      tester.element(find.byType(RasqApp)),
    ).read(routerProvider);
    unawaited(router.push(Routes.settings));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(
      visibleLocationOf(router.routerDelegate.currentConfiguration),
      Routes.settings,
    );
  });

  test('公開台本の投稿を録画用の投稿・添付・投票に変換する', () {
    final data = DemoData(
      DateTime.utc(2026, 12, 3),
      story: const [
        {
          'text': '打ち上げのサンプル',
          'author': {'id': 'douglas', 'name': 'ダグラス', 'handle': 'douglas'},
          'media': [
            {
              'id': 'photo',
              'url': 'https://media.example/files/photos/full/photo.jpg',
              'thumbnail': 'https://media.example/files/photos/thumb/photo.jpg',
              'width': 1600,
              'height': 900,
              'alt': '星空',
            },
          ],
          'poll': {
            'choices': ['見る', 'あとで見る'],
            'multiple': true,
          },
        },
      ],
    );
    final post = data.posts.single;
    expect(post.id, 'p1');
    expect(post.author.account.handle, 'douglas');
    expect(post.media.single.width, 1600);
    expect(
      post.media.single.thumbnailUrl!.path,
      '/files/photos/thumb/photo.jpg',
    );
    expect(post.poll!.options.map((option) => option.text), ['見る', 'あとで見る']);
  });
}

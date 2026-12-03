import 'dart:async';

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

import '../tool/web/demo_data.dart';
import '../tool/web/demo_main.dart';

void main() {
  testWidgets('録画デモは実際のページを巡回し、サンプルの予定を表示する', (tester) async {
    await tester.pumpWidget(
      DemoApp(data: DemoData(DateTime.now()), autoplay: true),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RasqApp)),
    );
    final router = container.read(routerProvider);
    final overlays = container.read(overlayManagerProvider);
    for (final scene in recordingScenes) {
      expect(router.routeInformationProvider.value.uri.path, scene.location);
      if (scene.location == Routes.devicePlans) {
        final plans = container.read(devicePlansProvider).requireValue;
        expect(
          plans.map((plan) => plan.title),
          containsAll(['観測写真を整理', '打ち上げ反省会']),
        );
        expect(
          find.descendant(
            of: find.byType(DevicePlansScreen),
            matching: find.text('観測写真を整理'),
          ),
          findsOneWidget,
        );
      }
      if (scene.panel case final panel?) {
        await tester.pump(demoPanelOpenAfter);
        await tester.pumpAndSettle();
        final entry = overlays.byId(panel.id);
        expect(entry, isNotNull, reason: scene.location);
        await tester.pump(demoPanelExpandAfter - demoPanelOpenAfter);
        await tester.pumpAndSettle();
        expect(entry!.fow!.userResized, isTrue, reason: scene.location);
        await tester.pump(
          scene.duration - demoPanelCloseBefore - demoPanelExpandAfter,
        );
        expect(overlays.contains(panel.id), isFalse);
        await tester.pump(demoPanelCloseBefore);
      } else {
        await tester.pump(scene.duration);
      }
      await tester.pumpAndSettle();
    }
  });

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
    await tester.pump(demoPanelOpenAfter);
    await tester.pumpAndSettle();
    expect(overlays.contains(DemoPanel.composer.id), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, Routes.home);
    expect(overlays.contains(DemoPanel.composer.id), isFalse);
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

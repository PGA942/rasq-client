import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/device_plans/device_plans.dart';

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
    for (final scene in recordingScenes) {
      expect(router.routeInformationProvider.value.uri.path, scene.location);
      if (scene.location == Routes.devicePlans) {
        final plans = container.read(devicePlansProvider).requireValue;
        expect(
          plans.map((plan) => plan.title),
          containsAll(['観測写真を整理', '打ち上げ反省会']),
        );
        expect(find.text('観測写真を整理'), findsOneWidget);
      }
      await tester.pump(scene.duration);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Esc で自動巡回を止められる', (tester) async {
    await tester.pumpWidget(
      DemoApp(data: DemoData(DateTime.now()), autoplay: true),
    );
    await tester.pumpAndSettle();
    final router = ProviderScope.containerOf(
      tester.element(find.byType(RasqApp)),
    ).read(routerProvider);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, Routes.home);
  });

  testWidgets('手動で別のページへ移ると自動巡回を止める', (tester) async {
    await tester.pumpWidget(
      DemoApp(data: DemoData(DateTime.now()), autoplay: true),
    );
    await tester.pumpAndSettle();
    final router = ProviderScope.containerOf(
      tester.element(find.byType(RasqApp)),
    ).read(routerProvider);
    router.go(Routes.settings);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, Routes.settings);
  });
}

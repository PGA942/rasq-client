import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/device_plans/device_plan_adjustment.dart';
import 'package:rasq_client/features/device_plans/device_plan_calendar.dart';
import 'package:rasq_client/features/device_plans/device_plans.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

void main() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  String keyFor(DateTime day) => '${day.year}-${day.month}-${day.day}';

  Future<ProviderContainer> open(
    WidgetTester tester, {
    required double width,
  }) async {
    tester.view.physicalSize = Size(width, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final plans = [
      DevicePlan(
        source: 'p1',
        id: 'meeting',
        title: '午前の予定',
        body: '集合の案内',
        at: today.add(const Duration(hours: 9)),
        notificationId: -1,
      ),
      DevicePlan(
        source: 'p2',
        id: 'overlap',
        title: '重なる予定',
        at: today.add(const Duration(hours: 9, minutes: 15)),
        notificationId: -2,
      ),
      DevicePlan(
        source: 'p3',
        id: 'tomorrow',
        title: '明日の予定',
        at: tomorrow.add(const Duration(hours: 10)),
        notificationId: -3,
      ),
    ];
    final storage = MemorySessionStorage({
      DevicePlans.storageKey: jsonEncode([for (final p in plans) p.toJson()]),
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (_, ref, _) => OverlayHost(
              manager: ref.watch(overlayManagerProvider),
              child: const DevicePlansScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(DevicePlansScreen)),
    );
  }

  testWidgets('狭い画面は上に週、横スワイプは日、縦スクロールは時刻を移動する', (tester) async {
    await open(tester, width: 430);
    final days = find.byKey(const ValueKey('devicePlans.days'));
    final week = find.byKey(const ValueKey('devicePlans.week.horizontal'));
    final plan = find.byKey(const ValueKey('devicePlans.entry.meeting'));
    final overlapping = find.byKey(const ValueKey('devicePlans.entry.overlap'));
    expect(tester.getBottomLeft(week).dy, lessThan(tester.getTopLeft(days).dy));
    expect(
      tester.getTopLeft(plan).dx,
      isNot(tester.getTopLeft(overlapping).dx),
    );

    final y = tester.getTopLeft(plan).dy;
    await tester.drag(
      find.byKey(ValueKey('devicePlans.timeline.${keyFor(today)}')),
      const Offset(0, -155),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(plan).dy, lessThan(y));
    await tester.drag(days, const Offset(-360, 0));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('devicePlans.timeline.${keyFor(tomorrow)}')),
      findsOneWidget,
    );
    expect(find.text('明日の予定'), findsOneWidget);
  });

  testWidgets('幅広画面の週は左、時間帯の予定を押すと調節 FOW で編集できる', (tester) async {
    final container = await open(tester, width: 1100);
    final days = find.byKey(const ValueKey('devicePlans.days'));
    final week = find.byKey(const ValueKey('devicePlans.week.vertical'));
    expect(tester.getTopRight(week).dx, lessThan(tester.getTopLeft(days).dx));

    await tester.tap(find.byKey(const ValueKey('devicePlans.entry.meeting')));
    await tester.pumpAndSettle();
    expect(
      container
          .read(overlayManagerProvider)
          .contains(devicePlanAdjustmentFowId),
      isTrue,
    );
    final material = MaterialLocalizations.of(
      tester.element(find.byType(DevicePlansScreen)),
    );
    await tester.tap(
      find.byKey(const ValueKey('devicePlans.adjust.start.date')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(material.nextMonthTooltip));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(CalendarDatePicker),
            matching: find.text(material.formatDecimal(10)),
          )
          .hitTestable(),
    );
    await tester.tap(find.text(material.okButtonLabel));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('devicePlans.adjust.title')),
      '時間を調節した予定',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('devicePlans.adjust.save')));
    await tester.pumpAndSettle();
    final movedDay = DateTime(today.year, today.month + 1, 10);
    expect(
      find.byKey(ValueKey('devicePlans.timeline.${keyFor(movedDay)}')),
      findsOneWidget,
    );
    expect(find.text('時間を調節した予定'), findsOneWidget);
    expect(
      container
          .read(overlayManagerProvider)
          .contains(devicePlanAdjustmentFowId),
      isFalse,
    );
  });

  testWidgets('複数月ページで日を選ぶとその日の時間軸に戻る', (tester) async {
    await open(tester, width: 440);
    await tester.tap(find.byKey(const ValueKey('devicePlans.months')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('devicePlans.monthRange')),
      findsOneWidget,
    );
    final day = find.byKey(
      ValueKey('devicePlans.month.day.${keyFor(tomorrow)}'),
    );
    await tester.ensureVisible(day);
    await tester.pumpAndSettle();
    await tester.tap(day);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('devicePlans.monthRange')), findsNothing);
    expect(find.text('明日の予定'), findsOneWidget);
  });
}

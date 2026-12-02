import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_design/rasq_design.dart';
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
    bool midnight = false,
  }) async {
    tester.view.physicalSize = Size(width, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final plans = [
      if (midnight)
        DevicePlan(
          source: 'night',
          id: 'night',
          title: '深夜の予定',
          at: today,
          notificationId: -4,
        ),
      DevicePlan(
        source: 'p1',
        id: 'meeting',
        title: '午前の予定',
        body: '集合の案内\n[会場](https://example.org/meeting)',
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

  testWidgets('今日だけ現在時刻バーが出て、午前0時のハンドルは正しい位置から動く', (tester) async {
    final container = await open(tester, width: 440, midnight: true);
    const nowKey = ValueKey('devicePlans.now');
    expect(find.byKey(nowKey), findsOneWidget);
    final event = find.byKey(const ValueKey('devicePlans.entry.night'));
    final start = find.byKey(const ValueKey('devicePlans.handle.night.start'));
    expect(
      tester.getCenter(start).dy,
      closeTo(tester.getTopLeft(event).dy, 0.1),
    );
    await tester.drag(start, const Offset(0, 36));
    await tester.pumpAndSettle();
    final plan = container
        .read(devicePlansProvider)
        .requireValue
        .singleWhere((event) => event.id == 'night');
    expect(plan.at, today.add(const Duration(minutes: 30)));
    await tester.tap(find.byTooltip('前の日'));
    await tester.pumpAndSettle();
    expect(find.byKey(nowKey), findsNothing);
  });

  testWidgets('3本指は当たったタイルに関係なく選択した予定の開始と終了を動かす', (tester) async {
    final container = await open(tester, width: 440);
    final event = find.byKey(const ValueKey('devicePlans.entry.meeting'));
    await tester.tap(event);
    await tester.pumpAndSettle();
    container.read(overlayManagerProvider).close(devicePlanAdjustmentFowId);
    await tester.pumpAndSettle();
    final timeline = find.byKey(ValueKey('devicePlans.timeline.${keyFor(today)}'));
    final origin = tester.getCenter(timeline) + const Offset(0, 55);
    final fingers = [
      for (final dx in [-100.0, 0.0, 100.0])
        await tester.startGesture(origin + Offset(dx, 0)),
    ];
    for (final finger in fingers) {
      await finger.moveBy(const Offset(0, 36));
    }
    for (final finger in fingers.reversed) {
      await finger.up();
    }
    await tester.pumpAndSettle();
    final plans = container.read(devicePlansProvider).requireValue;
    final moved = plans.singleWhere((plan) => plan.id == 'meeting');
    final untouched = plans.singleWhere((plan) => plan.id == 'overlap');
    expect(moved.at, today.add(const Duration(hours: 9, minutes: 30)));
    expect(moved.end.difference(moved.at), const Duration(hours: 1));
    expect(untouched.at, today.add(const Duration(hours: 9, minutes: 15)));
  });

  testWidgets('＋から選択中の日に予定を作成できる', (tester) async {
    final container = await open(tester, width: 440);
    await tester.tap(find.byTooltip('次の日'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('devicePlans.add')));
    await tester.pumpAndSettle();
    expect(
      container.read(overlayManagerProvider).contains(devicePlanCreateFowId),
      isTrue,
    );
    await tester.enterText(
      find.byKey(const ValueKey('devicePlans.adjust.title')),
      '新規の予定',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('devicePlans.adjust.save')));
    await tester.pumpAndSettle();
    final plan = container
        .read(devicePlansProvider)
        .requireValue
        .singleWhere((item) => item.title == '新規の予定');
    expect(plan.at, DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9));
    expect(plan.end.difference(plan.at), const Duration(hours: 1));
    expect(plan.source, 'manual:${plan.id}');
    expect(
      find.byKey(ValueKey('devicePlans.entry.${plan.id}')),
      findsOneWidget,
    );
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
    await tester.tap(
      find.byKey(const ValueKey('devicePlans.adjust.start.time')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(material.inputTimeModeButtonLabel));
    await tester.pumpAndSettle();
    final timeFields = find.descendant(
      of: find.byType(TimePickerDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(timeFields.first, '11');
    await tester.enterText(timeFields.last, '15');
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
    final moved = container
        .read(devicePlansProvider)
        .requireValue
        .singleWhere((p) => p.id == 'meeting');
    expect(
      moved.at,
      DateTime(movedDay.year, movedDay.month, movedDay.day, 11, 15),
    );
    expect(
      container
          .read(overlayManagerProvider)
          .contains(devicePlanAdjustmentFowId),
      isFalse,
    );
  });

  testWidgets('縦帯の両端から開始と終了を15分刻みで保存できる', (tester) async {
    final container = await open(tester, width: 440);
    DevicePlan meeting() => container
        .read(devicePlansProvider)
        .requireValue
        .firstWhere((p) => p.id == 'meeting');
    final initial = meeting();
    final start = find.byKey(
      const ValueKey('devicePlans.handle.meeting.start'),
    );
    final end = find.byKey(const ValueKey('devicePlans.handle.meeting.end'));
    await tester.drag(start, const Offset(0, 36));
    await tester.pumpAndSettle();
    expect(meeting().at, initial.at.add(const Duration(minutes: 30)));
    expect(meeting().end, initial.end);
    await tester.drag(end, const Offset(0, 36));
    await tester.pumpAndSettle();
    expect(meeting().end, initial.end.add(const Duration(minutes: 30)));
  });

  testWidgets('日付見出しから日表示に切り替え、予定本文のバナーを確認できる', (tester) async {
    await open(tester, width: 440);
    final dayLabel = MaterialLocalizations.of(
      tester.element(find.byType(DevicePlansScreen)),
    ).formatFullDate(today);
    await tester.tap(find.byKey(ValueKey('devicePlans.view.$dayLabel')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('日だけ'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('devicePlans.week.horizontal')),
      findsNothing,
    );
    final tile = find.byKey(const ValueKey('devicePlans.entry.meeting'));
    expect(
      find.descendant(of: tile, matching: find.byType(RasqLinkBanner)),
      findsOneWidget,
    );
    await tester.tap(tile);
    final preview = find.text('本文をプレビュー');
    await tester.pumpAndSettle();
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<RasqLinkBanner>(find.byType(RasqLinkBanner))
          .any((banner) => !banner.compact && banner.url.host == 'example.org'),
      isTrue,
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

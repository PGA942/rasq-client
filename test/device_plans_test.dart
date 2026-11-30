import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/device_plans/device_plan_widgets.dart';
import 'package:rasq_client/features/device_plans/device_plans.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/notify/local_notifier.dart';
import 'package:rasq_client/session/session_providers.dart';
import 'package:rasq_client/session/session_storage.dart';

class _Calendar implements DeviceCalendar {
  final events = <String, DevicePlan>{};
  bool denied = false;

  @override
  Future<String> add(DevicePlan plan) async {
    if (denied) throw const DevicePlanException('calendar_permission');
    final id = 'event-${plan.id}';
    events[id] = plan;
    return id;
  }

  @override
  Future<String> update(DevicePlan plan) async {
    if (denied) throw const DevicePlanException('calendar_permission');
    final id = plan.calendarId!;
    events[id] = plan;
    return id;
  }

  @override
  Future<void> remove(DevicePlan plan) async {
    if (denied) throw const DevicePlanException('calendar_permission');
    events.remove(plan.calendarId);
  }
}

void main() {
  test('post dates suggest a local time and reject invalid dates', () {
    final now = DateTime(2026, 11, 30);
    expect(
      devicePlanDateIn('２０２６年１２月５日（土）１９時５分から', now: now),
      DateTime(2026, 12, 5, 19, 5),
    );
    expect(
      devicePlanDateIn('開始 2026-12-01T18:30', now: now),
      DateTime(2026, 12, 1, 18, 30),
    );
    expect(
      devicePlanDateIn('会場 12/5 18:30-20:30', now: now),
      DateTime(2026, 12, 5, 18, 30),
    );
    expect(
      devicePlanDateIn('2026-12-01T09:30Z', now: now),
      DateTime.utc(2026, 12, 1, 9, 30).toLocal(),
    );
    expect(devicePlanDateIn('version 1.20', now: now), isNull);
    expect(devicePlanDateIn('次回 1/15', now: now), DateTime(2027, 1, 15, 9));
    expect(devicePlanDateIn('次回 2/30 18:00', now: now), isNull);
    expect(devicePlanDateIn('参照 https://example.test/12/05', now: now), isNull);
  });

  test(
    'both outputs can be registered, restored and removed independently',
    () async {
      final calendar = _Calendar();
      final notifications = MemoryLocalNotifier();
      final storage = MemorySessionStorage();
      ProviderContainer container() => ProviderContainer(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          deviceCalendarProvider.overrideWithValue(calendar),
          localNotifierProvider.overrideWithValue(notifications),
        ],
      );

      final first = container();
      addTearDown(first.dispose);
      final store = first.read(devicePlansProvider.notifier);
      const draft = DevicePlanDraft(source: 'post:p', title: 'Event');
      final at = DateTime.now().add(const Duration(days: 3));
      final added = await Future.wait([
        store.add(draft, title: draft.title, at: at),
        store.add(draft, title: draft.title, at: at),
      ]);
      final plan = added.first;
      expect(added.last.id, plan.id);
      await Future.wait([
        store.setNotification(plan.id, true),
        store.setCalendar(plan.id, true),
      ]);
      expect(notifications.scheduled[plan.notificationId]?.at, at);
      expect(
        notifications.scheduled[plan.notificationId]?.payload,
        devicePlanNotificationPayload,
      );
      expect(
        calendar.events.values.single.end.difference(at),
        const Duration(hours: 1),
      );

      final second = container();
      addTearDown(second.dispose);
      final restored = (await second.read(devicePlansProvider.future)).single;
      expect(restored.notification, isTrue);
      expect(restored.calendarId, calendar.events.keys.single);
      final restoredStore = second.read(devicePlansProvider.notifier);
      final changedStart = at.add(const Duration(days: 1));
      final changedEnd = changedStart.add(const Duration(minutes: 45));
      await restoredStore.edit(
        restored.id,
        title: 'Updated event',
        body: '**本文**',
        at: changedStart,
        end: changedEnd,
      );
      expect(calendar.events.values.single.end, changedEnd);
      expect(
        notifications.scheduled[restored.notificationId]?.at,
        changedStart,
      );
      expect(
        notifications.scheduled[restored.notificationId]?.title,
        'Updated event',
      );
      final persisted = DevicePlan.fromJson(
        (jsonDecode(
          (await storage.read(DevicePlans.storageKey))!,
        ) as List).single,
      )!;
      expect(persisted.body, '**本文**');
      expect(persisted.end, changedEnd);
      calendar.denied = true;
      final syncErrors = await restoredStore.edit(
        restored.id,
        title: 'Local edit',
        body: '',
        at: at,
        end: changedEnd,
      );
      expect(syncErrors, hasLength(1));
      expect(syncErrors.single, isA<DevicePlanException>());
      expect(
        (await second.read(devicePlansProvider.future)).single.title,
        'Local edit',
      );
      expect(
        (await second.read(devicePlansProvider.future)).single.calendarPending,
        isTrue,
      );
      expect(notifications.scheduled[restored.notificationId]?.at, at);
      calendar.denied = false;
      expect(
        await restoredStore.edit(
          restored.id,
          title: 'Local edit',
          body: '',
          at: at,
          end: changedEnd,
        ),
        isEmpty,
      );
      expect(calendar.events.values.single.at, at);
      expect(
        (await second.read(devicePlansProvider.future)).single.calendarPending,
        isFalse,
      );
      await restoredStore.setNotification(restored.id, false);
      expect(notifications.scheduled, isEmpty);
      expect(calendar.events, hasLength(1));

      calendar.denied = true;
      await expectLater(
        restoredStore.remove(restored.id),
        throwsA(isA<DevicePlanException>()),
      );
      expect(
        (await second.read(devicePlansProvider.future)).single.calendarId,
        restored.calendarId,
      );
      calendar.denied = false;
      await restoredStore.remove(restored.id);
      expect(calendar.events, isEmpty);
      expect(
        jsonDecode((await storage.read(DevicePlans.storageKey))!),
        isEmpty,
      );
    },
  );

  testWidgets('a plan can be saved and deleted inside RASQ', (tester) async {
    final storage = MemorySessionStorage();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDevicePlanEditor(
                  context,
                  DevicePlanDraft(
                    source: 'post:p',
                    title: 'Event',
                    at: DateTime(2027, 2, 10, 15),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('候補の日時を確認してから保存してください'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(
      jsonDecode((await storage.read(DevicePlans.storageKey))!),
      hasLength(1),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('予定を管理'), findsOneWidget);
    await tester.tap(find.text('予定を削除'));
    await tester.pumpAndSettle();
    expect(jsonDecode((await storage.read(DevicePlans.storageKey))!), isEmpty);
  });
}

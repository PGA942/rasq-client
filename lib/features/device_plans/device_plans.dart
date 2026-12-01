import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../notify/local_notifier.dart';
import '../../session/session_providers.dart';
import '../vc/astell_bookmarks.dart';

bool get devicePlanExportsSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

const devicePlanNotificationPayload = 'rasq://device-plans';

class DevicePlanDraft {
  const DevicePlanDraft({
    this.source,
    required this.title,
    this.at,
    this.link,
    this.body = '',
  });

  /// A stable reference when adding from a post or room. Manual plans get their own ID.
  final String? source;
  final String title;
  final DateTime? at;
  final String body;

  /// Only a link that may be shared outside RASQ.
  final String? link;
}

class DevicePlan {
  const DevicePlan({
    required this.source,
    required this.id,
    required this.title,
    required this.at,
    required this.notificationId,
    this.link,
    this.notification = false,
    this.calendarId,
    this.body = '',
    this.endAt,
    this.calendarPending = false,
    this.notificationPending = false,
  });

  final String source;
  final String id;
  final String title;
  final DateTime at;
  final DateTime? endAt;
  final String body;
  final int notificationId;
  final String? link;
  final bool notification;
  final String? calendarId;
  final bool calendarPending;
  final bool notificationPending;

  DateTime get end => endAt ?? at.add(const Duration(hours: 1));

  DevicePlan withDestinations({
    required bool notification,
    required String? calendarId,
    bool? calendarPending,
    bool? notificationPending,
  }) => DevicePlan(
    source: source,
    id: id,
    title: title,
    at: at,
    endAt: endAt,
    body: body,
    notificationId: notificationId,
    link: link,
    notification: notification,
    calendarId: calendarId,
    calendarPending:
        calendarId != null && (calendarPending ?? this.calendarPending),
    notificationPending:
        notification && (notificationPending ?? this.notificationPending),
  );

  Map<String, Object?> toJson() => {
    'source': source,
    'id': id,
    'title': title,
    'at': at.toUtc().toIso8601String(),
    if (endAt != null) 'end': end.toUtc().toIso8601String(),
    if (body.isNotEmpty) 'body': body,
    'notificationId': notificationId,
    'link': link,
    'notification': notification,
    'calendarId': calendarId,
    if (calendarPending) 'calendarPending': true,
    if (notificationPending) 'notificationPending': true,
  };

  static DevicePlan? fromJson(Object? raw) {
    if (raw is! Map) return null;
    if (raw case {
      'source': final String source,
      'id': final String id,
      'title': final String title,
      'at': final String date,
      'notificationId': final int notificationId,
    }) {
      final at = DateTime.tryParse(date)?.toLocal();
      if (at == null) return null;
      final body = raw['body'];
      final rawEnd = raw['end'];
      final end = rawEnd is String
          ? DateTime.tryParse(rawEnd)?.toLocal()
          : null;
      final link = raw['link'];
      final calendarId = raw['calendarId'];
      return DevicePlan(
        source: source,
        id: id,
        title: title,
        at: at,
        endAt: end != null && end.isAfter(at) ? end : null,
        body: body is String ? body : '',
        notificationId: notificationId,
        link: link is String ? link : null,
        notification: raw['notification'] == true,
        calendarId: calendarId is String ? calendarId : null,
        calendarPending: calendarId is String && raw['calendarPending'] == true,
        notificationPending:
            raw['notification'] == true && raw['notificationPending'] == true,
      );
    }
    return null;
  }
}

abstract class DeviceCalendar {
  Future<String> add(DevicePlan plan);
  Future<String> update(DevicePlan plan);
  Future<void> remove(DevicePlan plan);
}

class _NativeCalendar implements DeviceCalendar {
  static const _channel = MethodChannel('rasq/device_calendar');

  @override
  Future<String> add(DevicePlan plan) => _write('add', plan);

  @override
  Future<String> update(DevicePlan plan) => _write('update', plan);

  Future<String> _write(String method, DevicePlan plan) async {
    final id = await _channel.invokeMethod<String>(method, {
      'id': plan.id,
      'eventId': plan.calendarId,
      'title': plan.title,
      'link': plan.link,
      'start': plan.at.millisecondsSinceEpoch,
      'end': plan.end.millisecondsSinceEpoch,
    });
    if (id == null || id.isEmpty) {
      throw const DevicePlanException('calendar_unavailable');
    }
    return id;
  }

  @override
  Future<void> remove(DevicePlan plan) =>
      _channel.invokeMethod<void>('remove', {
        'id': plan.id,
        'eventId': plan.calendarId,
        'start': plan.at.millisecondsSinceEpoch,
        'end': plan.end.millisecondsSinceEpoch,
      });
}

final deviceCalendarProvider = Provider<DeviceCalendar>(
  (ref) => _NativeCalendar(),
);

class DevicePlanException implements Exception {
  const DevicePlanException(this.code);
  final String code;
}

final devicePlansProvider =
    AsyncNotifierProvider<DevicePlans, List<DevicePlan>>(DevicePlans.new);

class DevicePlans extends AsyncNotifier<List<DevicePlan>> {
  // Use a separate local key. This list does not belong to the account vault.
  static const storageKey = 'device.plans.v1';
  final _random = Random.secure();
  Future<void> _pending = Future.value();

  @override
  Future<List<DevicePlan>> build() async {
    final raw = await ref.watch(sessionStorageProvider).read(storageKey);
    if (raw == null) return const [];
    final records = jsonDecode(raw);
    return records is List
        ? [for (final item in records) ?DevicePlan.fromJson(item)]
        : const [];
  }

  Future<T> _serial<T>(Future<T> Function() action) {
    final task = _pending.then((_) => action());
    _pending = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  Future<void> _save(List<DevicePlan> plans) async {
    await ref
        .read(sessionStorageProvider)
        .write(
          storageKey,
          jsonEncode([for (final plan in plans) plan.toJson()]),
        );
    state = AsyncData(plans);
  }

  Future<void> _replace(List<DevicePlan> current, DevicePlan next) => _save([
    for (final plan in current)
      if (plan.id == next.id) next else plan,
  ]);

  Future<DevicePlan> add(
    DevicePlanDraft draft, {
    required String title,
    required DateTime at,
    DateTime? end,
    String? body,
  }) => _serial(() async {
    final current = await future;
    final existing = current
        .where((plan) => plan.source == draft.source)
        .firstOrNull;
    if (existing != null) return existing;
    final newTitle = title.trim();
    if (newTitle.isEmpty) throw const DevicePlanException('title');
    if (end != null && !end.isAfter(at)) {
      throw const DevicePlanException('end');
    }
    final usedIds = {for (final plan in current) plan.notificationId};
    int notificationId;
    do {
      // Existing ASTell and push notifications use nonnegative IDs.
      notificationId = -1 - _random.nextInt(0x7fffffff);
    } while (usedIds.contains(notificationId));
    final id = List.generate(
      4,
      (_) => _random.nextInt(1 << 24).toRadixString(36).padLeft(5, '0'),
    ).join();
    final plan = DevicePlan(
      source: draft.source ?? 'manual:$id',
      id: id,
      title: newTitle,
      at: at.toLocal(),
      endAt: end?.toLocal(),
      body: body ?? draft.body,
      notificationId: notificationId,
      link: draft.link,
    );
    await _save([...current, plan]);
    return plan;
  });

  /// Save the RASQ copy before asking the OS to update its registrations.
  /// Failed registrations remain marked for retry, independently of each other.
  Future<List<Object>> edit(
    String id, {
    required String title,
    required String body,
    required DateTime at,
    required DateTime end,
  }) => _serial(() async {
    final current = await future;
    final previous = current.where((plan) => plan.id == id).firstOrNull;
    if (previous == null) return const [];
    final newTitle = title.trim();
    if (newTitle.isEmpty) throw const DevicePlanException('title');
    if (!end.isAfter(at)) throw const DevicePlanException('end');
    final startChanged = at != previous.at;
    final timingChanged = startChanged || end != previous.end;
    final titleChanged = newTitle != previous.title;
    final edited = timingChanged || titleChanged || body != previous.body;
    var next = DevicePlan(
      source: previous.source,
      id: id,
      title: newTitle,
      body: body,
      at: at.toLocal(),
      endAt: end.toLocal(),
      notificationId: previous.notificationId,
      link: previous.link,
      notification: previous.notification,
      calendarId: previous.calendarId,
      calendarPending:
          previous.calendarPending ||
          (previous.calendarId != null && (timingChanged || titleChanged)),
      notificationPending:
          previous.notificationPending ||
          (previous.notification &&
              (startChanged || (titleChanged && at.isAfter(DateTime.now())))),
    );
    if (edited) await _replace(current, next);
    if (!next.calendarPending && !next.notificationPending) return const [];

    final errors = <Object>[];
    if (next.calendarPending) {
      try {
        final calendarId = await ref.read(deviceCalendarProvider).update(next);
        next = next.withDestinations(
          notification: next.notification,
          calendarId: calendarId,
          calendarPending: false,
        );
      } catch (error) {
        errors.add(error);
      }
    }
    if (next.notificationPending) {
      try {
        final notifier = ref.read(localNotifierProvider);
        final future = at.isAfter(DateTime.now());
        if (future) {
          await _schedule(notifier, next);
        } else {
          await notifier.cancel(next.notificationId, strict: true);
        }
        next = next.withDestinations(
          notification: future,
          calendarId: next.calendarId,
          notificationPending: false,
        );
      } catch (error) {
        errors.add(error);
      }
    }
    await _replace(current, next);
    return errors;
  });

  Future<void> _schedule(LocalNotifier notifier, DevicePlan plan) async {
    if (!plan.at.isAfter(DateTime.now())) {
      throw const DevicePlanException('past');
    }
    if (!await notifier.schedule(
      id: plan.notificationId,
      title: plan.title,
      body: '',
      at: plan.at,
      payload: devicePlanNotificationPayload,
      useAstellSound: plan.source.startsWith('astell:'),
    )) {
      throw const DevicePlanException('notification_unavailable');
    }
  }

  Future<void> setNotification(String id, bool enabled) => _serial(() async {
    final current = await future;
    final plan = current.where((record) => record.id == id).firstOrNull;
    if (plan == null || plan.notification == enabled) return;
    final notifier = ref.read(localNotifierProvider);
    if (enabled) {
      await _schedule(notifier, plan);
    } else {
      await notifier.cancel(plan.notificationId, strict: true);
    }
    try {
      await _replace(
        current,
        plan.withDestinations(
          notification: enabled,
          calendarId: plan.calendarId,
        ),
      );
    } catch (_) {
      if (enabled) await notifier.cancel(plan.notificationId);
      rethrow;
    }
    if (enabled && plan.source.startsWith('astell:')) {
      final roomId = plan.source.substring('astell:'.length);
      final legacy = (await ref.read(astellRemindersProvider.future))
          .where((reminder) => reminder.roomId == roomId)
          .firstOrNull;
      if (legacy != null) await ref.read(localNotifierCancelProvider)(legacy);
    }
  });

  Future<void> setCalendar(String id, bool enabled) => _serial(() async {
    final current = await future;
    final plan = current.where((record) => record.id == id).firstOrNull;
    if (plan == null || (plan.calendarId != null) == enabled) return;
    final calendar = ref.read(deviceCalendarProvider);
    final calendarId = enabled ? await calendar.add(plan) : null;
    if (!enabled) await calendar.remove(plan);
    final next = plan.withDestinations(
      notification: plan.notification,
      calendarId: calendarId,
    );
    try {
      await _replace(current, next);
    } catch (_) {
      if (enabled) {
        try {
          await calendar.remove(next);
        } catch (error) {
          debugPrint('Device calendar rollback failed: ${error.runtimeType}');
        }
      }
      rethrow;
    }
  });

  Future<void> remove(String id) => _serial(() async {
    final current = await future;
    final plan = current.where((record) => record.id == id).firstOrNull;
    if (plan == null) return;
    if (plan.calendarId != null) {
      await ref.read(deviceCalendarProvider).remove(plan);
    }
    if (plan.notification) {
      await ref
          .read(localNotifierProvider)
          .cancel(plan.notificationId, strict: true);
    }
    await _save([
      for (final record in current)
        if (record.id != id) record,
    ]);
  });
}

/// A complete date from a post. A missing year means the nearest upcoming
/// occurrence, and a missing time is offered as 09:00 for the user to confirm.
DateTime? devicePlanDateIn(String text, {required DateTime now}) {
  final normalized = String.fromCharCodes(
    text.runes.map((value) {
      if (value >= 0xff10 && value <= 0xff19) return value - 0xfee0;
      if (value == 0xff1a || value == 0xff0f) return value - 0xfee0;
      return value;
    }),
  );
  final today = DateTime(now.year, now.month, now.day);
  for (final match in _planDate.allMatches(normalized)) {
    final explicitYear = int.tryParse(match.namedGroup('year') ?? '');
    if (explicitYear == null && match.namedGroup('separator') == '.') continue;
    final month = int.parse(match.namedGroup('month')!);
    final day = int.parse(match.namedGroup('day')!);
    final hour = int.tryParse(match.namedGroup('hour') ?? '') ?? 9;
    final minute =
        int.tryParse(
          match.namedGroup('minute') ?? match.namedGroup('minutesJa') ?? '',
        ) ??
        0;
    for (final year
        in explicitYear == null ? [now.year, now.year + 1] : [explicitYear]) {
      final at = DateTime(year, month, day, hour, minute);
      if (at.year != year ||
          at.month != month ||
          at.day != day ||
          at.hour != hour ||
          at.minute != minute) {
        continue;
      }
      final offset = match.namedGroup('offset');
      if (offset != null && match.namedGroup('clockSeparator') == 'T') {
        final zoned = DateTime.tryParse('${at.toIso8601String()}$offset');
        if (zoned != null) return zoned.toLocal();
      }
      if (explicitYear != null || !at.isBefore(today)) return at;
    }
  }
  return null;
}

final _planDate = RegExp(
  r'(?<![\d/@])(?:(?<year>20\d{2})[年/.-])?(?<month>\d{1,2})(?<separator>[月/.-])(?<day>\d{1,2})(?:日|(?![\d/.-]))'
  r'(?:[ （(][月火水木金土日](?:曜(?:日)?)?[）)])?'
  r'(?:(?<clockSeparator>[T \t　]*)(?<hour>\d{1,2})(?::(?<minute>\d{2})(?!\d)|時(?:(?<minutesJa>\d{1,2})分)?)(?<offset>Z|[+-]\d{2}:?\d{2})?)?',
);

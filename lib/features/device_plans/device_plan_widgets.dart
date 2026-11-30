import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import 'device_plans.dart';

Future<void> showDevicePlanEditor(
  BuildContext context,
  DevicePlanDraft draft,
) => showDialog<void>(
  context: context,
  builder: (_) => _DevicePlanEditor(draft),
);

String _formatDate(BuildContext context, DateTime at) {
  final l = MaterialLocalizations.of(context);
  return '${l.formatFullDate(at.toLocal())} · ${l.formatTimeOfDay(TimeOfDay.fromDateTime(at.toLocal()), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
}

class DevicePlansScreen extends ConsumerWidget {
  const DevicePlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Scaffold(
      appBar: RasqPageHeader(title: l.devicePlansTitle),
      body: ref
          .watch(devicePlansProvider)
          .when(
            loading: () => const RasqLoading(),
            error: (_, _) => Center(child: Text(l.devicePlansError)),
            data: (plans) {
              if (plans.isEmpty) return Center(child: Text(l.devicePlansEmpty));
              final sorted = [...plans]..sort((a, b) => a.at.compareTo(b.at));
              return ListView(
                children: [
                  for (final plan in sorted)
                    RasqListTile(
                      key: ValueKey('devicePlans.entry.${plan.id}'),
                      leading: const Icon(Icons.event_outlined),
                      title: plan.title,
                      subtitle: [
                        _formatDate(context, plan.at),
                        if (plan.notification) l.devicePlansNotification,
                        if (plan.calendarId != null) l.devicePlansCalendar,
                      ].join(' · '),
                      onTap: () => showDevicePlanEditor(
                        context,
                        DevicePlanDraft(
                          source: plan.source,
                          title: plan.title,
                          at: plan.at,
                          link: plan.link,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
    );
  }
}

class _DevicePlanEditor extends ConsumerStatefulWidget {
  const _DevicePlanEditor(this.draft);
  final DevicePlanDraft draft;

  @override
  ConsumerState<_DevicePlanEditor> createState() => _DevicePlanEditorState();
}

class _DevicePlanEditorState extends ConsumerState<_DevicePlanEditor> {
  late final _title = TextEditingController(text: widget.draft.title);
  late DateTime _at = widget.draft.at?.toLocal() ?? _nextHour();
  bool _notify = false;
  bool _calendar = false;
  bool _busy = false;
  String? _error;

  static DateTime _nextHour() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, now.hour + 1);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final first = DateTime(2000);
    final last = DateTime(2199, 12, 31);
    final initial = _at.isBefore(first)
        ? first
        : (_at.isAfter(last) ? last : _at);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null && mounted) {
      setState(
        () => _at = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _at.hour,
          _at.minute,
        ),
      );
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
    );
    if (picked != null && mounted) {
      setState(
        () => _at = DateTime(
          _at.year,
          _at.month,
          _at.day,
          picked.hour,
          picked.minute,
        ),
      );
    }
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool close = false,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (close && mounted) Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      final code = switch (error) {
        DevicePlanException(:final code) ||
        PlatformException(:final code) => code,
        _ => '',
      };
      final l = context.l10n;
      setState(
        () => _error = switch (code) {
          'title' => l.devicePlansTitleRequired,
          'past' => l.devicePlansFutureRequired,
          'calendar_permission' => l.devicePlansCalendarPermission,
          'calendar_unavailable' => l.devicePlansCalendarUnavailable,
          'notification_unavailable' => l.devicePlansNotificationUnavailable,
          _ => l.devicePlansError,
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() => _run(() async {
    if (_notify && !_at.isAfter(DateTime.now())) {
      throw const DevicePlanException('past');
    }
    final store = ref.read(devicePlansProvider.notifier);
    final plan = await store.add(widget.draft, title: _title.text, at: _at);
    (Object, StackTrace)? failure;
    if (_notify) {
      try {
        await store.setNotification(plan.id, true);
      } catch (e, stack) {
        failure = (e, stack);
      }
    }
    if (_calendar) {
      try {
        await store.setCalendar(plan.id, true);
      } catch (e, stack) {
        failure ??= (e, stack);
      }
    }
    if (failure case (final error, final stack)) {
      Error.throwWithStackTrace(error, stack);
    }
  }, close: true);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plans = ref.watch(devicePlansProvider);
    final plan = plans.value
        ?.where((record) => record.source == widget.draft.source)
        .firstOrNull;
    final store = ref.read(devicePlansProvider.notifier);
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(plan == null ? l.devicePlansAdd : l.devicePlansManage),
        scrollable: true,
        content: plans.isLoading
            ? const RasqLoading()
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (plan == null) ...[
                    TextField(
                      controller: _title,
                      enabled: !_busy,
                      maxLength: 100,
                      decoration: InputDecoration(labelText: l.devicePlansName),
                    ),
                    if (widget.draft.at != null) Text(l.devicePlansCheckDate),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: _busy ? null : _pickDate,
                          icon: const Icon(Icons.event_outlined),
                          label: Text(
                            MaterialLocalizations.of(context)
                                .formatFullDate(_at),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _busy ? null : _pickTime,
                          icon: const Icon(Icons.schedule),
                          label: Text(
                            MaterialLocalizations.of(context)
                                .formatTimeOfDay(TimeOfDay.fromDateTime(_at)),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Text(
                      plan.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(_formatDate(context, plan.at)),
                  ],
                  if (devicePlanExportsSupported) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.devicePlansNotification),
                      value: plan?.notification ?? _notify,
                      onChanged: _busy
                          ? null
                          : (enabled) {
                              if (plan == null) {
                                setState(() => _notify = enabled);
                              } else {
                                _run(
                                  () => store.setNotification(plan.id, enabled),
                                );
                              }
                            },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l.devicePlansCalendar),
                      subtitle: Text(l.devicePlansCalendarHint),
                      value: plan == null ? _calendar : plan.calendarId != null,
                      onChanged: _busy
                          ? null
                          : (enabled) {
                              if (plan == null) {
                                setState(() => _calendar = enabled);
                              } else {
                                _run(() => store.setCalendar(plan.id, enabled));
                              }
                            },
                    ),
                  ],
                  if (_error != null || plans.hasError)
                    Text(
                      _error ?? l.devicePlansError,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (_busy) const LinearProgressIndicator(),
                ],
              ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l.devicePlansClose),
          ),
          if (plan == null)
            FilledButton(
              onPressed: _busy || !plans.hasValue ? null : _create,
              child: Text(l.devicePlansSave),
            )
          else
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(() => store.remove(plan.id), close: true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(l.devicePlansDelete),
            ),
        ],
      ),
    );
  }
}

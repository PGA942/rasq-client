import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart' show overlayManagerProvider;
import '../../l10n/l10n.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import '../media/viewer_action_panel.dart';
import '../profile/rasq_pages.dart' show RasqMarkdownView;
import 'device_plan_widgets.dart' show devicePlanErrorLabel;
import 'device_plans.dart';

const devicePlanAdjustmentFowId = 'devicePlans.adjustment';

Future<DateTime?> showDevicePlanAdjustment(
  BuildContext context,
  WidgetRef ref,
  DevicePlan plan,
) {
  final manager = ref.read(overlayManagerProvider);
  if (manager.contains(devicePlanAdjustmentFowId)) return Future.value();
  final l = context.l10n;
  return manager.showFow<DateTime>(
    id: devicePlanAdjustmentFowId,
    spec: viewerActionPanelSpec(
      initial: viewerFowExpandedFactor,
      column: fowColumnOf(context),
      title: l.devicePlansAdjust,
      cancelText: l.devicePlansClose,
    ),
    semanticsLabel: l.devicePlansAdjust,
    builder: (_, handle) => _Adjustment(
      plan: plan,
      onClose: (day) => handle.close(result: day),
    ),
  );
}

class _Adjustment extends ConsumerStatefulWidget {
  const _Adjustment({required this.plan, required this.onClose});

  final DevicePlan plan;
  final ValueChanged<DateTime?> onClose;

  @override
  ConsumerState<_Adjustment> createState() => _AdjustmentState();
}

class _AdjustmentState extends ConsumerState<_Adjustment> {
  late final _title = TextEditingController(text: widget.plan.title);
  late final _body = TextEditingController(text: widget.plan.body);
  late DateTime _start = widget.plan.at.toLocal();
  late DateTime _end = widget.plan.end.toLocal();
  bool _busy = false;
  bool _preview = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool start, required bool date}) async {
    final current = start ? _start : _end;
    DateTime next;
    if (date) {
      final picked = await showDatePicker(
        context: context,
        initialDate: current,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200, 12, 31),
      );
      if (picked == null) return;
      next = DateTime(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      );
    } else {
      final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(current),
      );
      if (picked == null) return;
      next = DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      );
    }
    if (!mounted) return;
    setState(() {
      if (start) {
        final length = _end.difference(_start);
        _start = next;
        if (length > Duration.zero) _end = next.add(length);
      } else {
        _end = next;
      }
    });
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
      if (mounted && close) widget.onClose(null);
    } catch (error) {
      if (mounted) {
        setState(() => _error = devicePlanErrorLabel(context, error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final stored =
        ref
            .watch(devicePlansProvider)
            .value
            ?.where((item) => item.id == widget.plan.id)
            .firstOrNull ??
        widget.plan;
    final store = ref.read(devicePlansProvider.notifier);
    final dirty =
        _title.text.trim() != stored.title ||
        _body.text != stored.body ||
        _start != stored.at ||
        _end != stored.end;
    final pending = stored.calendarPending || stored.notificationPending;
    final scheme = Theme.of(context).colorScheme;
    final material = MaterialLocalizations.of(context);

    Widget timeFields({
      required String label,
      required bool start,
      required DateTime value,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: RasqTypography.caption.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        Wrap(
          spacing: RasqSpacing.xs,
          children: [
            OutlinedButton(
              key: ValueKey(
                'devicePlans.adjust.${start ? 'start' : 'end'}.date',
              ),
              onPressed: _busy ? null : () => _pick(start: start, date: true),
              child: Text(material.formatFullDate(value)),
            ),
            OutlinedButton(
              key: ValueKey(
                'devicePlans.adjust.${start ? 'start' : 'end'}.time',
              ),
              onPressed: _busy ? null : () => _pick(start: start, date: false),
              child: Text(
                material.formatTimeOfDay(
                  TimeOfDay.fromDateTime(value),
                  alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                    context,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return Column(
      children: [
        ViewerActionPanelTop(
          actionBar: Padding(
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm),
            child: Row(
              children: [
                IconButton(
                  key: const ValueKey('devicePlans.adjust.save'),
                  tooltip: l.devicePlansSave,
                  onPressed: _busy || !(dirty || pending)
                      ? null
                      : () => _run(() async {
                          final errors = await store.edit(
                            stored.id,
                            title: _title.text,
                            body: _body.text,
                            at: _start,
                            end: _end,
                          );
                          if (!mounted) return;
                          if (errors.isEmpty) {
                            widget.onClose(_start);
                          } else {
                            setState(
                              () => _error = [
                                l.devicePlansSavedLocally,
                                ...errors
                                    .map(
                                      (e) => devicePlanErrorLabel(context, e),
                                    )
                                    .toSet(),
                              ].join('\n'),
                            );
                          }
                        }),
                  icon: const Icon(Icons.save_outlined),
                ),
                if (devicePlanExportsSupported) ...[
                  IconButton(
                    key: const ValueKey('devicePlans.adjust.notification'),
                    tooltip: l.devicePlansNotification,
                    isSelected: stored.notification,
                    selectedIcon: const Icon(Icons.notifications_active),
                    onPressed: _busy || dirty
                        ? null
                        : () => _run(
                            () => store.setNotification(
                              stored.id,
                              !stored.notification,
                            ),
                          ),
                    icon: const Icon(Icons.notifications_off_outlined),
                  ),
                  IconButton(
                    key: const ValueKey('devicePlans.adjust.calendar'),
                    tooltip: l.devicePlansCalendar,
                    isSelected: stored.calendarId != null,
                    selectedIcon: const Icon(Icons.event_available),
                    onPressed: _busy || dirty
                        ? null
                        : () => _run(
                            () => store.setCalendar(
                              stored.id,
                              stored.calendarId == null,
                            ),
                          ),
                    icon: const Icon(Icons.event_outlined),
                  ),
                ],
                const Spacer(),
                IconButton(
                  key: const ValueKey('devicePlans.adjust.delete'),
                  tooltip: l.devicePlansDelete,
                  color: scheme.error,
                  onPressed: _busy
                      ? null
                      : () => _run(() => store.remove(stored.id), close: true),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null || pending)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
            child: Text(
              _error ?? l.devicePlansSavedLocally,
              style: TextStyle(color: scheme.error),
            ),
          ),
        Expanded(
          child: ListView(
            key: const ValueKey('devicePlans.adjust.fields'),
            padding: const EdgeInsets.all(RasqSpacing.page),
            children: [
              TextField(
                key: const ValueKey('devicePlans.adjust.title'),
                controller: _title,
                enabled: !_busy,
                maxLength: 100,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: l.devicePlansName),
              ),
              timeFields(label: l.devicePlansStart, start: true, value: _start),
              const SizedBox(height: RasqSpacing.sm),
              timeFields(label: l.devicePlansEnd, start: false, value: _end),
              const SizedBox(height: RasqSpacing.sm),
              if (_preview)
                RasqMarkdownView(_body.text, linkBanners: true)
              else
                TextField(
                  key: const ValueKey('devicePlans.adjust.body'),
                  controller: _body,
                  enabled: !_busy,
                  minLines: 2,
                  maxLines: 5,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: l.devicePlansBody,
                    helperText: l.devicePlansMarkdownHint,
                    helperMaxLines: 3,
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => setState(() => _preview = !_preview),
                  icon: Icon(
                    _preview ? Icons.edit_outlined : Icons.preview_outlined,
                  ),
                  label: Text(
                    _preview ? l.devicePlansBody : l.devicePlansPreview,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

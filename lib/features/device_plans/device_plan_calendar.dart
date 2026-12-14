import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart' show RasqDropdownItem;

import '../../app/fow_menu.dart';
import '../../shell/timeline_touch_gestures.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../../shell/page_panes.dart';
import '../../text/inline_spans.dart';
import 'device_plan_adjustment.dart';
import 'device_plan_body.dart';
import 'device_plan_widgets.dart' show devicePlanErrorLabel;
import 'device_plans.dart';

DateTime _day(DateTime value, [int offset = 0]) =>
    DateTime(value.year, value.month, value.day + offset);

DateTime _dayAsUtc(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

String _dayKey(DateTime value) => '${value.year}-${value.month}-${value.day}';

bool _sameDay(DateTime a, DateTime b) => _day(a) == _day(b);

DateTime _newPlanStart(DateTime day) {
  final now = DateTime.now();
  if (!_sameDay(day, now)) return DateTime(day.year, day.month, day.day, 9);
  return DateTime(
    now.year,
    now.month,
    now.day,
    now.hour,
    (now.minute ~/ 15 + 1) * 15,
  );
}

bool _overlapsDay(DevicePlan plan, DateTime day) =>
    plan.at.isBefore(_day(day, 1)) && plan.end.isAfter(_day(day));

String _time(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(value),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

enum _CalendarView { weekAndDay, day, months }

Future<_CalendarView?> _viewMenu(BuildContext anchor, _CalendarView current) {
  final l = anchor.l10n;
  return showFowMenu<_CalendarView>(
    anchor,
    id: 'devicePlans.views',
    items: [
      for (final (view, label) in [
        (_CalendarView.weekAndDay, l.devicePlansWeekAndDay),
        (_CalendarView.day, l.devicePlansDayOnly),
        (_CalendarView.months, l.devicePlansMonths),
      ])
        RasqDropdownItem(label, view, checked: view == current),
    ],
  );
}

class DevicePlansScreen extends ConsumerStatefulWidget {
  const DevicePlansScreen({super.key});

  @override
  ConsumerState<DevicePlansScreen> createState() => _DevicePlansScreenState();
}

class _DevicePlansScreenState extends ConsumerState<DevicePlansScreen> {
  static const _initialPage = 200000;
  late final _anchor = _day(DateTime.now());
  DateTime _now = DateTime.now();
  Timer? _clock;
  late DateTime _selected = _anchor;
  DateTime? _revealAt;
  final _pager = PageController(initialPage: _initialPage);
  bool _showWeek = true;
  bool _movingWithTouch = false;
  String? _focusedPlan;

  @override
  void initState() {
    super.initState();
    _scheduleClock();
  }

  void _scheduleClock() {
    final now = DateTime.now();
    const minute = Duration.millisecondsPerMinute;
    final remaining = minute - now.millisecondsSinceEpoch % minute;
    _clock = Timer(Duration(milliseconds: remaining), () {
      setState(() => _now = DateTime.now());
      _scheduleClock();
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _pager.dispose();
    super.dispose();
  }

  void _select(DateTime date) {
    final day = _day(date);
    if (day == _selected) return;
    setState(() => _selected = day);
    final index =
        _initialPage + _dayAsUtc(day).difference(_dayAsUtc(_anchor)).inDays;
    if (_pager.hasClients) {
      _pager.jumpToPage(index);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && day == _selected && _pager.hasClients) {
          _pager.jumpToPage(index);
        }
      });
    }
  }

  Future<void> _openMonths() async {
    final choice = await Navigator.of(context)
        .push<(_CalendarView?, DateTime?)>(
          MaterialPageRoute(
            builder: (_) =>
                _MonthsScreen(selected: _selected, onCreated: _reveal),
          ),
        );
    if (!mounted || choice == null) return;
    final (view, day) = choice;
    if (view != null) _setView(view);
    if (day != null) _select(day);
  }

  Future<void> _openPlan(DevicePlan plan) async {
    final day = await showDevicePlanAdjustment(context, ref, plan);
    if (mounted && day != null && _day(day) != _day(plan.at)) _select(day);
  }

  Future<void> _createPlan() async {
    final date = await showDevicePlanCreation(
      context,
      ref,
      initialStart: _newPlanStart(_selected),
    );
    if (mounted && date != null) _reveal(date);
  }

  void _reveal(DateTime date) {
    _select(date);
    setState(() => _revealAt = date);
  }

  Future<void> _resizePlan(
    DevicePlan plan,
    DateTime start,
    DateTime end,
  ) async {
    try {
      final errors = await ref
          .read(devicePlansProvider.notifier)
          .edit(
            plan.id,
            title: plan.title,
            body: plan.body,
            at: start,
            end: end,
          );
      if (!mounted || errors.isEmpty) return;
      _showError(
        [
          context.l10n.devicePlansSavedLocally,
          ...errors.map((e) => devicePlanErrorLabel(context, e)).toSet(),
        ].join('\n'),
      );
    } catch (error) {
      if (mounted) _showError(devicePlanErrorLabel(context, error));
    }
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickView(BuildContext anchor) async {
    final view = await _viewMenu(
      anchor,
      _showWeek ? _CalendarView.weekAndDay : _CalendarView.day,
    );
    if (!mounted || view == null) return;
    if (view == _CalendarView.months) {
      await _openMonths();
    } else {
      _setView(view);
    }
  }

  void _setView(_CalendarView view) {
    setState(() => _showWeek = view == _CalendarView.weekAndDay);
  }

  Widget _heading(BuildContext context) {
    final l = context.l10n;
    return _CalendarHeading(
      label: MaterialLocalizations.of(context).formatFullDate(_selected),
      previousLabel: l.devicePlansPreviousDay,
      nextLabel: l.devicePlansNextDay,
      onPrevious: () => _select(_day(_selected, -1)),
      onNext: () => _select(_day(_selected, 1)),
      onLabel: _pickView,
    );
  }

  Widget _days(List<DevicePlan> items) => PageView.builder(
        key: const ValueKey('devicePlans.days'),
        controller: _pager,
        physics: _movingWithTouch ? const NeverScrollableScrollPhysics() : null,
        onPageChanged: (i) {
          final day = _day(_anchor, i - _initialPage);
          if (day != _selected) setState(() => _selected = day);
        },
        itemBuilder: (context, i) {
          final day = _day(_anchor, i - _initialPage);
          return _DayTimeline(
            key: ValueKey('devicePlans.day.${_dayKey(day)}'),
            day: day,
            now: _now,
            revealAt: _revealAt,
            plans: [
              for (final plan in items)
                if (_overlapsDay(plan, day)) plan,
            ],
            focusedPlan: _focusedPlan,
            onFocus: (id) => setState(() => _focusedPlan = id),
            onTouchActivity: (active) {
              if (mounted) {
                setState(() => _movingWithTouch = active);
              }
            },
            onOpen: _openPlan,
            onResize: _resizePlan,
          );
        },
      );

  Widget _week(List<DevicePlan> items, {required bool vertical}) => _Week(
        selected: _selected,
        plans: items,
        vertical: vertical,
        onSelect: _select,
        onView: _pickView,
      );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plans = ref.watch(devicePlansProvider);
    final actions = [
      IconButton(
        key: const ValueKey('devicePlans.today'),
        tooltip: l.devicePlansToday,
        onPressed: () => _select(DateTime.now()),
        icon: const Icon(Icons.today_outlined),
      ),
      IconButton(
        key: const ValueKey('devicePlans.months'),
        tooltip: l.devicePlansMonths,
        onPressed: _openMonths,
        icon: const Icon(Icons.calendar_view_month_outlined),
      ),
    ];
    Widget loaded(Widget Function(List<DevicePlan> items) data) => plans.when(
          loading: () => const RasqLoading(),
          error: (_, _) => Center(child: Text(l.devicePlansError)),
          data: data,
        );
    final fab = plans.hasValue ? _AddPlanButton(onPressed: _createPlan) : null;
    final narrow = Scaffold(
      floatingActionButton: fab,
      appBar: RasqPageHeader(title: l.devicePlansTitle, actions: actions),
      body: loaded(
        (items) => LayoutBuilder(
          builder: (context, constraints) {
            final split = constraints.maxWidth >= 760;
            final timeline = Column(children: [_heading(context), Expanded(child: _days(items))]);
            return Flex(
              direction: split ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_showWeek) ...[
                  if (split) SizedBox(width: 260, child: _week(items, vertical: true)) else _week(items, vertical: false),
                  if (split)
                    const VerticalDivider(width: 1)
                  else
                    const Divider(height: 1),
                ],
                Expanded(
                  key: const ValueKey('devicePlans.timelinePane'),
                  child: timeline,
                ),
              ],
            );
          },
        ),
      ),
    );
    // 日だけの表示は 1 カラムのまま。
    if (!_showWeek) return narrow;
    // 2 カラム (D-925): ほかの 2 カラムのページ(設定 / ブックマーク / リスト)と同じ幅・同じ見出しの形。左 = 週、右 = 日。
    // FOW(予定の編集など)もこのカラムに揃う。
    return RasqPagePanes(
      narrow: narrow,
      left: Scaffold(
        appBar: RasqPageHeader(title: l.devicePlansTitle, actions: actions),
        body: loaded((items) => _week(items, vertical: true)),
      ),
      right: Scaffold(
        key: const ValueKey('devicePlans.timelinePane'),
        floatingActionButton: fab,
        appBar: RasqPageHeader(title: MaterialLocalizations.of(context).formatFullDate(_selected), showBack: false, titleWidget: _heading(context)),
        body: loaded(_days),
      ),
    );
  }
}

class _AddPlanButton extends StatelessWidget {
  const _AddPlanButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FloatingActionButton(
    key: const ValueKey('devicePlans.add'),
    heroTag: null,
    tooltip: context.l10n.devicePlansAdd,
    onPressed: onPressed,
    child: const Icon(Icons.add),
  );
}

class _CalendarHeading extends StatelessWidget {
  const _CalendarHeading({
    required this.label,
    required this.previousLabel,
    required this.nextLabel,
    required this.onPrevious,
    required this.onNext,
    this.onLabel,
    this.menuKey,
  });

  final String label;
  final String previousLabel;
  final String nextLabel;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<BuildContext>? onLabel;
  final Key? menuKey;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: previousLabel,
        onPressed: onPrevious,
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Builder(
          builder: (context) {
            final title = Text(
              label,
              textAlign: TextAlign.center,
              style: RasqTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w700,
              ),
            );
            if (onLabel == null) return title;
            return TextButton(
              key: menuKey ?? ValueKey('devicePlans.view.$label'),
              onPressed: () => onLabel!(context),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [title, const Icon(Icons.expand_more, size: 16)],
              ),
            );
          },
        ),
      ),
      IconButton(
        tooltip: nextLabel,
        onPressed: onNext,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class _Week extends StatelessWidget {
  const _Week({
    required this.selected,
    required this.plans,
    required this.vertical,
    required this.onSelect,
    required this.onView,
  });

  final DateTime selected;
  final List<DevicePlan> plans;
  final bool vertical;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<BuildContext> onView;

  @override
  Widget build(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    final l = context.l10n;
    final first = _day(
      selected,
      -((selected.weekday % 7 - material.firstDayOfWeekIndex) % 7),
    );
    final days = List.generate(7, (i) => _day(first, i));
    Widget tile(DateTime day) => _DayButton(
      day: day,
      selected: _sameDay(day, selected),
      hasPlans: plans.any((plan) => _overlapsDay(plan, day)),
      weekday: material.narrowWeekdays[day.weekday % 7],
      wide: vertical,
      onTap: () => onSelect(day),
    );

    final heading = _CalendarHeading(
      label:
          '${material.formatShortMonthDay(first)} – ${material.formatShortMonthDay(days.last)}',
      previousLabel: l.devicePlansPreviousWeek,
      nextLabel: l.devicePlansNextWeek,
      onPrevious: () => onSelect(_day(selected, -7)),
      onNext: () => onSelect(_day(selected, 7)),
      onLabel: onView,
    );
    if (vertical) {
      return ListView(
        key: const ValueKey('devicePlans.week.vertical'),
        padding: const EdgeInsets.all(RasqSpacing.sm),
        children: [heading, for (final day in days) tile(day)],
      );
    }
    return Column(
      key: const ValueKey('devicePlans.week.horizontal'),
      children: [
        heading,
        Padding(
          padding: const EdgeInsets.fromLTRB(
            RasqSpacing.xs,
            0,
            RasqSpacing.xs,
            RasqSpacing.xs,
          ),
          child: Row(
            children: [for (final day in days) Expanded(child: tile(day))],
          ),
        ),
      ],
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.day,
    required this.selected,
    required this.hasPlans,
    required this.onTap,
    this.weekday,
    this.wide = false,
    this.month = false,
  });

  final DateTime day;
  final bool selected;
  final bool hasPlans;
  final VoidCallback onTap;
  final String? weekday;
  final bool wide;
  final bool month;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final today = _sameDay(day, DateTime.now());
    final style = RasqTypography.bodySmall.copyWith(
      color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
      fontWeight: selected || today ? FontWeight.w700 : FontWeight.normal,
    );
    final dot = Opacity(
      opacity: hasPlans ? 1 : 0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
        ),
        child: const SizedBox(width: 5, height: 5),
      ),
    );
    final material = MaterialLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        label: material.formatFullDate(day),
        selected: selected,
        button: true,
        child: Material(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
            side: BorderSide(
              color: today && !selected ? scheme.primary : Colors.transparent,
            ),
          ),
          child: InkWell(
            key: ValueKey(
              'devicePlans.${month ? 'month' : 'week'}.day.${_dayKey(day)}',
            ),
            borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
            onTap: onTap,
            child: wide
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: RasqSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            material.formatMediumDate(day),
                            style: style,
                          ),
                        ),
                        dot,
                      ],
                    ),
                  )
                : SizedBox(
                    height: month ? 42 : 50,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (weekday != null)
                          Text(weekday!, style: RasqTypography.caption),
                        Text(material.formatDecimal(day.day), style: style),
                        const SizedBox(height: 3),
                        dot,
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

const _hourHeight = 70.0;
const _timelineEndPadding = 30.0;
const _handleHeight = 26.0;
const _nowMarkerHeight = 20.0;
const _timeGutter = 62.0;
const _minTileHeight = 58.0;

class _Placement {
  _Placement({
    required this.plan,
    required this.top,
    required this.durationOffset,
    required this.durationHeight,
    required this.height,
    required this.lane,
  });
  final DevicePlan plan;
  final double top;
  final double durationOffset;
  final double durationHeight;
  final double height;
  final int lane;
}

List<List<_Placement>> _placePlans(
  DateTime day,
  double height,
  List<DevicePlan> plans,
) {
  final sorted = [...plans]..sort((a, b) => a.at.compareTo(b.at));
  final groups = <List<_Placement>>[];
  var laneEnds = <double>[];
  for (final plan in sorted) {
    final top = (plan.at.difference(day).inSeconds * _hourHeight / 3600)
        .clamp(0.0, height)
        .toDouble();
    final bottom = (plan.end.difference(day).inSeconds * _hourHeight / 3600)
        .clamp(0.0, height)
        .toDouble();
    final paintedHeight = math.max(_minTileHeight, bottom - top);
    // An event just before midnight still has a tappable preview within the day.
    final previewTop = math.min(top, height - _minTileHeight);
    if (laneEnds.every((end) => end <= previewTop)) {
      groups.add([]);
      laneEnds = [];
    }
    var lane = laneEnds.indexWhere((end) => end <= previewTop);
    if (lane == -1) {
      lane = laneEnds.length;
      laneEnds.add(0);
    }
    laneEnds[lane] = previewTop + paintedHeight;
    groups.last.add(
      _Placement(
        plan: plan,
        top: previewTop,
        durationOffset: top - previewTop,
        durationHeight: bottom - top,
        height: paintedHeight,
        lane: lane,
      ),
    );
  }
  return groups;
}

class _DayTimeline extends StatefulWidget {
  const _DayTimeline({
    super.key,
    required this.day,
    required this.now,
    this.revealAt,
    required this.plans,
    required this.onOpen,
    required this.onResize,
    required this.focusedPlan,
    required this.onFocus,
    required this.onTouchActivity,
  });

  final DateTime day;
  final DateTime now;
  final DateTime? revealAt;
  final List<DevicePlan> plans;
  final ValueChanged<DevicePlan> onOpen;
  final Future<void> Function(DevicePlan, DateTime, DateTime) onResize;
  final String? focusedPlan;
  final ValueChanged<String> onFocus;
  final ValueChanged<bool> onTouchActivity;

  @override
  State<_DayTimeline> createState() => _DayTimelineState();
}

class _DayTimelineState extends State<_DayTimeline> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _initialOffset(),
  );
  DevicePlan? _dragPlan;
  bool _dragStart = false;
  double _dragDistance = 0;
  DateTime? _draftTime;
  bool _saving = false;
  bool _chord = false;
  DevicePlan? _movePlan;
  DateTime? _moveTime;

  void _touchActivity(bool active) {
    setState(() {
      _chord = active;
      if (active && !_saving) {
        _dragPlan = null;
        _draftTime = null;
      }
    });
    widget.onTouchActivity(active);
  }

  void _startMove() {
    if (_saving) return;
    _movePlan = widget.plans
        .where((plan) => plan.id == widget.focusedPlan)
        .firstOrNull;
  }

  void _updateMove(Offset delta) {
    final plan = _movePlan;
    if (plan == null) return;
    const step = 15;
    final minutes = delta.dy * 60 / _hourHeight;
    final minutesFromDay = plan.at.difference(widget.day).inSeconds / 60;
    final nextSlot = ((minutesFromDay + minutes) / step).round();
    final firstSlot = math.min(0, (minutesFromDay / step).floor());
    final lastSlot =
        _day(widget.day, 1).difference(widget.day).inMinutes ~/ step - 1;
    setState(() {
      _moveTime = minutes.abs() < step / 2
          ? plan.at
          : widget.day.add(
              Duration(minutes: nextSlot.clamp(firstSlot, lastSlot) * step),
            );
    });
  }

  Future<void> _finishMove(bool canceled) async {
    final plan = _movePlan;
    final at = _moveTime;
    if (plan == null) return;
    if (!canceled && at != null && at != plan.at) {
      setState(() => _saving = true);
      try {
        await widget.onResize(plan, at, at.add(plan.end.difference(plan.at)));
      } finally {
        if (mounted) _clearMove();
      }
    } else {
      _clearMove();
    }
  }

  void _clearMove() => setState(() {
    _movePlan = null;
    _moveTime = null;
    _saving = false;
  });

  DateTime? _snapped(DevicePlan plan, bool start, double minutes) {
    const step = 15;
    final day = widget.day;
    final dayMinutes = _day(day, 1).difference(day).inMinutes;
    double offset(DateTime value) =>
        value.difference(day).inMilliseconds / Duration.millisecondsPerMinute;
    final lower = start ? 0 : math.max(0, (offset(plan.at) / step).ceil() + 1);
    final upper = start
        ? math.min(dayMinutes ~/ step, (offset(plan.end) / step).floor() - 1)
        : dayMinutes ~/ step;
    if (upper < lower) return null;
    final snapped = ((offset(start ? plan.at : plan.end) + minutes) / step)
        .round()
        .clamp(lower, upper);
    return day.add(Duration(minutes: snapped * step));
  }

  Future<void> _commit(DevicePlan plan, bool start, DateTime? value) async {
    if (value == null || value == (start ? plan.at : plan.end) || _saving) {
      return;
    }
    setState(() {
      _saving = true;
      _dragPlan = plan;
      _dragStart = start;
      _draftTime = value;
    });
    await widget.onResize(
      plan,
      start ? value : plan.at,
      start ? plan.end : value,
    );
    if (mounted) {
      setState(() {
        _saving = false;
        _dragPlan = null;
        _draftTime = null;
      });
    }
  }

  DevicePlan _preview(DevicePlan plan) {
    final moved = _movePlan?.id == plan.id ? _moveTime : null;
    final time = _dragPlan?.id == plan.id ? _draftTime : null;
    if (moved == null && time == null) return plan;
    return DevicePlan(
      source: plan.source,
      id: plan.id,
      title: plan.title,
      body: plan.body,
      at: moved ?? (_dragStart ? time! : plan.at),
      endAt: moved == null
          ? (_dragStart ? plan.end : time!)
          : moved.add(plan.end.difference(plan.at)),
      notificationId: plan.notificationId,
    );
  }

  double _initialOffset() {
    final starts = widget.plans.map(
      (p) => p.at.difference(widget.day).inMinutes,
    );
    final reveal = widget.revealAt;
    final first = reveal != null && _sameDay(reveal, widget.day)
        ? reveal.difference(widget.day).inMinutes - 30
        : starts.isEmpty
        ? 8 * 60
        : starts.reduce(math.min) - 30;
    return (first.clamp(0, 24 * 60) * _hourHeight / 60).toDouble();
  }

  @override
  void didUpdateWidget(covariant _DayTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    final reveal = widget.revealAt;
    if (reveal == null ||
        reveal == oldWidget.revealAt ||
        !_sameDay(reveal, widget.day)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.revealAt != reveal || !_scroll.hasClients) return;
      _scroll.jumpTo(
        _initialOffset().clamp(0.0, _scroll.position.maxScrollExtent),
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final hours = _day(day, 1).difference(day).inMinutes / 60;
    final height = hours * _hourHeight;
    final now = widget.now;
    final groups = _placePlans(
      day,
      height,
      widget.plans.map(_preview).toList(),
    );
    final originalPlans = {for (final plan in widget.plans) plan.id: plan};
    final scheme = Theme.of(context).colorScheme;
    return TimelineTouchGestures(
      onActivityChanged: _touchActivity,
      onMoveStart: _startMove,
      onMoveUpdate: _updateMove,
      onMoveEnd: _finishMove,
      child: SingleChildScrollView(
        physics: _chord ? const NeverScrollableScrollPhysics() : null,
        key: ValueKey('devicePlans.timeline.${_dayKey(day)}'),
        controller: _scroll,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 80, right: 8),
          child: SizedBox(
            height: height + _timelineEndPadding * 2,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final available = math.max(
                  0.0,
                  constraints.maxWidth - _timeGutter,
                );
                return Stack(
                  children: [
                    for (var hour = 0; hour < hours; hour++)
                      Positioned(
                        top: _timelineEndPadding + hour * _hourHeight,
                        left: 0,
                        right: 0,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: _timeGutter,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Text(
                                  _time(
                                    context,
                                    day.add(Duration(hours: hour)),
                                  ),
                                  maxLines: 1,
                                  textAlign: TextAlign.right,
                                  style: RasqTypography.caption.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                height: 1,
                                color: scheme.outlineVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    for (final group in groups)
                      for (final placement in group)
                        _position(placement, available, group),
                    if (_sameDay(now, day))
                      Positioned(
                        top:
                            _timelineEndPadding +
                            now.difference(day).inMilliseconds *
                                _hourHeight /
                                Duration.millisecondsPerHour -
                            _nowMarkerHeight / 2,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: _NowLine(time: _time(context, now)),
                        ),
                      ),
                    for (final group in groups)
                      for (final placement in group)
                        for (final start in [true, false])
                          if (_hasHandle(
                            originalPlans[placement.plan.id]!,
                            start,
                          ))
                            _handle(
                              originalPlans[placement.plan.id]!,
                              placement,
                              start,
                              available,
                              group,
                            ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  bool _hasHandle(DevicePlan plan, bool start) => start
      ? !plan.at.isBefore(widget.day)
      : !plan.end.isAfter(_day(widget.day, 1));

  double _laneWidth(double available, List<_Placement> group) =>
      available / (1 + group.map((p) => p.lane).reduce(math.max));

  Widget _position(_Placement place, double available, List<_Placement> group) {
    final width = _laneWidth(available, group);
    return Positioned(
      key: ValueKey('devicePlans.position.${place.plan.id}'),
      top: _timelineEndPadding + place.top,
      left: _timeGutter + place.lane * width,
      width: width,
      height: place.height,
      child: _PlanTile(
        key: ValueKey('devicePlans.entry.${place.plan.id}'),
        placement: place,
        focused: widget.focusedPlan == place.plan.id,
        onTap: () {
          if (_chord) return;
          widget.onFocus(place.plan.id);
          widget.onOpen(place.plan);
        },
      ),
    );
  }

  Widget _handle(
    DevicePlan plan,
    _Placement placement,
    bool start,
    double available,
    List<_Placement> group,
  ) {
    final renderedTime = start ? placement.plan.at : placement.plan.end;
    final elapsed = renderedTime.difference(widget.day).inMilliseconds;
    final y = elapsed * _hourHeight / Duration.millisecondsPerHour;
    final width = _laneWidth(available, group);
    final left = _timeGutter + placement.lane * width;
    final scheme = Theme.of(context).colorScheme;
    final color = [
      scheme.primary,
      scheme.tertiary,
      scheme.secondary,
    ][placement.lane % 3];
    final label = start
        ? context.l10n.devicePlansStart
        : context.l10n.devicePlansEnd;
    final current = start ? plan.at : plan.end;
    final later = _snapped(plan, start, 15);
    final earlier = _snapped(plan, start, -15);
    final canIncrease =
        _dragPlan == null && later != null && later.isAfter(current);
    final canDecrease =
        _dragPlan == null && earlier != null && earlier.isBefore(current);

    return Positioned(
      key: ValueKey('devicePlans.handle.${plan.id}.${start ? 'start' : 'end'}'),
      left: left - 5,
      top: _timelineEndPadding + y - _handleHeight / 2,
      width: 24,
      height: _handleHeight,
      child: Semantics(
        label: label,
        value: _time(context, renderedTime),
        increasedValue: canIncrease ? _time(context, later) : null,
        decreasedValue: canDecrease ? _time(context, earlier) : null,
        onIncrease: canIncrease ? () => _commit(plan, start, later) : null,
        onDecrease: canDecrease ? () => _commit(plan, start, earlier) : null,
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeUpDown,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onVerticalDragStart: _saving || _chord
                ? null
                : (_) {
                    if (_chord) return;
                    widget.onFocus(plan.id);
                    _dragPlan = plan;
                    _dragStart = start;
                    _dragDistance = 0;
                  },
            onVerticalDragUpdate: _saving || _chord
                ? null
                : (details) {
                    if (_chord ||
                        _dragPlan?.id != plan.id ||
                        _dragStart != start) {
                      return;
                    }
                    _dragDistance += details.primaryDelta ?? 0;
                    setState(
                      () => _draftTime = _snapped(
                        plan,
                        start,
                        _dragDistance * 60 / _hourHeight,
                      ),
                    );
                  },
            onVerticalDragEnd: _saving || _chord
                ? null
                : (_) {
                    if (_chord) return;
                    final time = _draftTime;
                    setState(() {
                      _dragPlan = null;
                      _draftTime = null;
                    });
                    _commit(plan, start, time);
                  },
            onVerticalDragCancel: _saving || _chord
                ? null
                : () {
                    setState(() {
                      _dragPlan = null;
                      _draftTime = null;
                    });
                  },
            child: Align(
              alignment: const Alignment(-0.62, 0),
              child: Container(
                width: 14,
                height: 9,
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(color: scheme.surface, width: 1.5),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NowLine extends StatelessWidget {
  const _NowLine({required this.time});
  final String time;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      key: const ValueKey('devicePlans.now'),
      height: _nowMarkerHeight,
      child: Row(
        children: [
          SizedBox(
            width: _timeGutter,
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  time,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RasqTypography.caption.copyWith(
                    color: scheme.onPrimary,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Divider(height: 1, thickness: 2, color: scheme.primary),
          ),
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    super.key,
    required this.placement,
    required this.onTap,
    required this.focused,
  });

  final _Placement placement;
  final VoidCallback onTap;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final plan = placement.plan;
    final scheme = Theme.of(context).colorScheme;
    final colors = [scheme.primary, scheme.tertiary, scheme.secondary];
    final color = colors[placement.lane % colors.length];
    final titleStyle = RasqTypography.bodySmall.copyWith(
      color: scheme.onSurface,
      fontWeight: FontWeight.w700,
    );
    final bodyStyle = RasqTypography.caption.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final blocks = devicePlanBodyBlocks(plan.body);
    final preview = blocks.where((b) => b.kind != 'hr').firstOrNull;
    final banner = blocks.where((b) => b.kind == 'banner').firstOrNull;
    final times = '${_time(context, plan.at)} – ${_time(context, plan.end)}';
    return Semantics(
      button: true,
      selected: focused,
      label: '${plan.title}, $times',
      child: Padding(
        padding: const EdgeInsets.only(left: 2, right: 3, bottom: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              excludeFromSemantics: true,
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.only(top: placement.durationOffset),
                child: Container(
                  width: 7,
                  height: math.min(
                    placement.height - placement.durationOffset,
                    math.max(3, placement.durationHeight),
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Material(
                color: Color.alphaBlend(
                  color.withValues(alpha: focused ? 0.24 : 0.13),
                  scheme.surface,
                ),
                borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: SizedBox.expand(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final scale = MediaQuery.textScalerOf(context);
                          final titleHeight =
                              scale.scale(titleStyle.fontSize!) *
                              titleStyle.height!;
                          final lineHeight =
                              scale.scale(bodyStyle.fontSize!) *
                              bodyStyle.height!;
                          final hasBody = preview != null;
                          final startsWithBanner = preview?.kind == 'banner';
                          final showBanner =
                              banner != null &&
                              constraints.maxHeight >=
                                  titleHeight + lineHeight + 6 &&
                              (startsWithBanner ||
                                  constraints.maxHeight >=
                                      titleHeight + lineHeight * 2 + 8);
                          return ClipRect(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  plan.title,
                                  style: titleStyle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (!showBanner &&
                                    constraints.maxHeight >=
                                        titleHeight +
                                            lineHeight * (hasBody ? 2 : 1))
                                  Text(
                                    times,
                                    style: bodyStyle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                if (preview != null &&
                                    !startsWithBanner &&
                                    constraints.maxHeight >=
                                        titleHeight + lineHeight)
                                  Flexible(
                                    child: RasqRichText(
                                      InlineSpans.parse(
                                        preview.text,
                                        emojis: const {},
                                      ),
                                      style: bodyStyle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                if (showBanner)
                                  RasqLinkBanner(
                                    url: Uri.parse(banner.extra!),
                                    title: banner.text.isEmpty
                                        ? null
                                        : banner.text,
                                    compact: true,
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthsScreen extends ConsumerStatefulWidget {
  const _MonthsScreen({required this.selected, required this.onCreated});

  final DateTime selected;
  final ValueChanged<DateTime> onCreated;

  @override
  ConsumerState<_MonthsScreen> createState() => _MonthsScreenState();
}

class _MonthsScreenState extends ConsumerState<_MonthsScreen> {
  static const _months = 6;
  late DateTime _first = DateTime(widget.selected.year, widget.selected.month);
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _move(int delta) {
    setState(
      () => _first = DateTime(_first.year, _first.month + delta * _months),
    );
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _pickView(BuildContext anchor) async {
    final view = await _viewMenu(anchor, _CalendarView.months);
    if (mounted && view != null && view != _CalendarView.months) {
      Navigator.of(context).pop((view, null));
    }
  }

  Future<void> _createPlan() async {
    final last = DateTime(_first.year, _first.month + _months);
    final selected = widget.selected;
    final day = selected.isBefore(_first) || !selected.isBefore(last)
        ? _first
        : selected;
    final date = await showDevicePlanCreation(
      context,
      ref,
      initialStart: _newPlanStart(day),
    );
    if (mounted && date != null) {
      Navigator.of(context).pop();
      widget.onCreated(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final material = MaterialLocalizations.of(context);
    final plans = ref.watch(devicePlansProvider).value ?? const <DevicePlan>[];
    final last = DateTime(_first.year, _first.month + _months - 1);
    return Scaffold(
      floatingActionButton: _AddPlanButton(onPressed: _createPlan),
      appBar: RasqPageHeader(
        title: l.devicePlansMonths,
        onBack: () => Navigator.of(context).pop(),
      ),
      body: Column(
        children: [
          _CalendarHeading(
            label:
                '${material.formatMonthYear(_first)} – ${material.formatMonthYear(last)}',
            previousLabel: l.devicePlansPreviousMonths,
            nextLabel: l.devicePlansNextMonths,
            onPrevious: () => _move(-1),
            onNext: () => _move(1),
            onLabel: _pickView,
            menuKey: const ValueKey('devicePlans.monthView.menu'),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 720 ? 2 : 1;
                final width =
                    (constraints.maxWidth - 16 * (columns + 1)) / columns;
                return SingleChildScrollView(
                  key: const ValueKey('devicePlans.monthRange'),
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 18,
                    children: [
                      for (var i = 0; i < _months; i++)
                        SizedBox(
                          width: width,
                          child: _Month(
                            month: DateTime(_first.year, _first.month + i),
                            selected: widget.selected,
                            plans: plans,
                            onSelect: (day) =>
                                Navigator.of(context).pop((null, day)),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({
    required this.month,
    required this.selected,
    required this.plans,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime selected;
  final List<DevicePlan> plans;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    final firstWeekday = material.firstDayOfWeekIndex;
    final offset = (month.weekday % 7 - firstWeekday) % 7;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final end = offset + days;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: RasqSpacing.sm),
          child: Text(
            material.formatMonthYear(month),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Row(
          children: [
            for (var weekday = 0; weekday < 7; weekday++)
              Expanded(
                child: Text(
                  material.narrowWeekdays[(firstWeekday + weekday) % 7],
                  textAlign: TextAlign.center,
                  style: RasqTypography.caption,
                ),
              ),
          ],
        ),
        for (var base = 0; base < end; base += 7)
          Row(
            children: [
              for (var cell = base; cell < base + 7; cell++)
                Expanded(
                  child: cell < offset || cell >= end
                      ? const SizedBox(height: 46)
                      : _cell(_day(month, cell - offset)),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(DateTime day) => _DayButton(
    day: day,
    month: true,
    selected: _sameDay(day, selected),
    hasPlans: plans.any((plan) => _overlapsDay(plan, day)),
    onTap: () => onSelect(day),
  );
}

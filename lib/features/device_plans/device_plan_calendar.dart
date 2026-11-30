import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../../text/inline_spans.dart';
import 'device_plan_adjustment.dart';
import 'device_plans.dart';

DateTime _day(DateTime value, [int offset = 0]) =>
    DateTime(value.year, value.month, value.day + offset);

DateTime _dayAsUtc(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

String _dayKey(DateTime value) => '${value.year}-${value.month}-${value.day}';

bool _sameDay(DateTime a, DateTime b) => _day(a) == _day(b);

bool _overlapsDay(DevicePlan plan, DateTime day) =>
    plan.at.isBefore(_day(day, 1)) && plan.end.isAfter(_day(day));

String _time(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(value),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

class DevicePlansScreen extends ConsumerStatefulWidget {
  const DevicePlansScreen({super.key});

  @override
  ConsumerState<DevicePlansScreen> createState() => _DevicePlansScreenState();
}

class _DevicePlansScreenState extends ConsumerState<DevicePlansScreen> {
  static const _initialPage = 200000;
  late final _anchor = _day(DateTime.now());
  late DateTime _selected = _anchor;
  final _pager = PageController(initialPage: _initialPage);

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  void _select(DateTime date) {
    final day = _day(date);
    if (day == _selected) return;
    setState(() => _selected = day);
    final index =
        _initialPage + _dayAsUtc(day).difference(_dayAsUtc(_anchor)).inDays;
    if (_pager.hasClients) _pager.jumpToPage(index);
  }

  Future<void> _openMonths() async {
    final day = await Navigator.of(context).push<DateTime>(
      MaterialPageRoute(builder: (_) => _MonthsScreen(selected: _selected)),
    );
    if (mounted && day != null) _select(day);
  }

  Future<void> _openPlan(DevicePlan plan) async {
    final day = await showDevicePlanAdjustment(context, ref, plan);
    if (mounted && day != null && _day(day) != _day(plan.at)) _select(day);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plans = ref.watch(devicePlansProvider);
    return Scaffold(
      appBar: RasqPageHeader(
        title: l.devicePlansTitle,
        actions: [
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
        ],
      ),
      body: plans.when(
        loading: () => const RasqLoading(),
        error: (_, _) => Center(child: Text(l.devicePlansError)),
        data: (items) => LayoutBuilder(
          builder: (context, constraints) {
            final split = constraints.maxWidth >= 760;
            final week = _Week(
              selected: _selected,
              plans: items,
              vertical: split,
              onSelect: _select,
            );
            final timeline = Column(
              children: [
                _CalendarHeading(
                  label: MaterialLocalizations.of(context)
                      .formatFullDate(_selected),
                  previousLabel: l.devicePlansPreviousDay,
                  nextLabel: l.devicePlansNextDay,
                  onPrevious: () => _select(_day(_selected, -1)),
                  onNext: () => _select(_day(_selected, 1)),
                ),
                Expanded(
                  child: PageView.builder(
                    key: const ValueKey('devicePlans.days'),
                    controller: _pager,
                    onPageChanged: (i) {
                      final day = _day(_anchor, i - _initialPage);
                      if (day != _selected) setState(() => _selected = day);
                    },
                    itemBuilder: (context, i) {
                      final day = _day(_anchor, i - _initialPage);
                      return _DayTimeline(
                        key: ValueKey('devicePlans.day.${_dayKey(day)}'),
                        day: day,
                        plans: [
                          for (final plan in items)
                            if (_overlapsDay(plan, day)) plan,
                        ],
                        onOpen: _openPlan,
                      );
                    },
                  ),
                ),
              ],
            );
            if (split) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 260, child: week),
                  const VerticalDivider(width: 1),
                  Expanded(child: timeline),
                ],
              );
            }
            return Column(
              children: [
                week,
                const Divider(height: 1),
                Expanded(child: timeline),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CalendarHeading extends StatelessWidget {
  const _CalendarHeading({
    required this.label,
    required this.previousLabel,
    required this.nextLabel,
    required this.onPrevious,
    required this.onNext,
  });

  final String label;
  final String previousLabel;
  final String nextLabel;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: previousLabel,
        onPressed: onPrevious,
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700),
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
  });

  final DateTime selected;
  final List<DevicePlan> plans;
  final bool vertical;
  final ValueChanged<DateTime> onSelect;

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
    required this.plans,
    required this.onOpen,
  });

  final DateTime day;
  final List<DevicePlan> plans;
  final ValueChanged<DevicePlan> onOpen;

  @override
  State<_DayTimeline> createState() => _DayTimelineState();
}

class _DayTimelineState extends State<_DayTimeline> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _initialOffset(),
  );

  double _initialOffset() {
    final starts = widget.plans.map(
      (p) => p.at.difference(widget.day).inMinutes,
    );
    final first = starts.isEmpty ? 8 * 60 : starts.reduce(math.min) - 30;
    return (first.clamp(0, 24 * 60) * _hourHeight / 60).toDouble();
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
    final groups = _placePlans(day, height, widget.plans);
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      key: ValueKey('devicePlans.timeline.${_dayKey(day)}'),
      controller: _scroll,
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8, right: 8),
        child: SizedBox(
          height: height,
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
                      top: hour * _hourHeight,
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
                                _time(context, day.add(Duration(hours: hour))),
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
                      _position(context, placement, available, group),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _position(
    BuildContext context,
    _Placement place,
    double available,
    List<_Placement> group,
  ) {
    final lanes = 1 + group.map((p) => p.lane).reduce(math.max);
    final width = available / lanes;
    return Positioned(
      top: place.top,
      left: _timeGutter + place.lane * width,
      width: width,
      height: place.height,
      child: _PlanTile(
        key: ValueKey('devicePlans.entry.${place.plan.id}'),
        placement: place,
        onTap: () => widget.onOpen(place.plan),
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({super.key, required this.placement, required this.onTap});

  final _Placement placement;
  final VoidCallback onTap;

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
    final times = '${_time(context, plan.at)} – ${_time(context, plan.end)}';
    return Semantics(
      button: true,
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
                  color.withValues(alpha: 0.13),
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
                          final hasBody = plan.body.isNotEmpty;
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
                                if (constraints.maxHeight >=
                                    titleHeight +
                                        lineHeight * (hasBody ? 2 : 1))
                                  Text(
                                    times,
                                    style: bodyStyle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                if (hasBody &&
                                    constraints.maxHeight >=
                                        titleHeight + lineHeight)
                                  Flexible(
                                    child: RasqRichText(
                                      InlineSpans.parse(
                                        plan.body,
                                        emojis: const {},
                                      ),
                                      style: bodyStyle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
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
  const _MonthsScreen({required this.selected});

  final DateTime selected;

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

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final material = MaterialLocalizations.of(context);
    final plans = ref.watch(devicePlansProvider).value ?? const <DevicePlan>[];
    final last = DateTime(_first.year, _first.month + _months - 1);
    return Scaffold(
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
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
                            onSelect: (day) => Navigator.of(context).pop(day),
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

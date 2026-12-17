import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../child_safe/child_safe_providers.dart';
import '../settings/settings_dsl.dart';
import 'node_tabs.dart';
import '../../shell/window_controls.dart';

typedef TinyTimelineSource = ({String accountKey, String kindId});

String _tinyTimelineArea(TimelineKind kind, String? accountKey) =>
    nodeprogAreaFor(
      kind == TimelineKind.bundle ? null : accountKey,
      'tiny.${kind.id}',
    );

final tinyTimelineSourceProvider = FutureProvider.autoDispose
    .family<TinyTimelineSource?, (TimelineKind, String?)>((ref, target) async {
      final (kind, accountKey) = target;
      final data = await ref.watch(
        settingsAreaProvider(_tinyTimelineArea(kind, accountKey)).future,
      );
      return switch (data['source']) {
        [String account, String timeline] => (
          accountKey: account,
          kindId: timeline,
        ),
        _ => null,
      };
    });

class TinyTimelineConfigScreen extends ConsumerStatefulWidget {
  const TinyTimelineConfigScreen({super.key, required this.kind});

  final TimelineKind kind;

  @override
  ConsumerState<TinyTimelineConfigScreen> createState() =>
      _TinyTimelineConfigScreenState();
}

class _TinyTimelineConfigScreenState
    extends ConsumerState<TinyTimelineConfigScreen> {
  bool _busy = false;

  Future<void> _choose(
    String? accountKey,
    List<({SnsSession session, TimelineKind timeline})> choices,
  ) async {
    final picked = await showModalBottomSheet<TinyTimelineSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: choices.length,
          itemBuilder: (_, i) {
            final (:session, :timeline) = choices[i];
            return ListTile(
              leading: const Icon(Icons.dynamic_feed_outlined),
              title: Text(timeline.label),
              subtitle: Text('${session.account}'),
              onTap: () => Navigator.of(sheetContext)
                  .pop((accountKey: session.account.key, kindId: timeline.id)),
            );
          },
        ),
      ),
    );
    if (!mounted || picked == null) return;
    final gate = ref.read(childGateProvider);
    if (gate.inTimeWindow ||
        gate.timelineKindBlockReason(picked.kindId) != null ||
        ref.read(sessionForAccountProvider(picked.accountKey))?.account.key !=
            picked.accountKey ||
        (widget.kind != TimelineKind.bundle &&
            ref.read(currentAccountProvider)?.key != accountKey)) {
      return;
    }

    setState(() => _busy = true);
    try {
      await ref
          .read(
            settingsAreaProvider(_tinyTimelineArea(widget.kind, accountKey))
                .notifier,
          )
          .set('source', [picked.accountKey, picked.kindId]);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsHomeSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final gate = ref.watch(childGateProvider);
    final current = ref.watch(currentAccountProvider)?.key;
    final accounts = widget.kind == TimelineKind.bundle
        ? ref
                  .watch(sessionsProvider)
                  .value
                  ?.sessions
                  .map((s) => s.account.key) ??
              const <String>[]
        : [?current];
    final choices = [
      if (!gate.inTimeWindow)
        for (final account in accounts)
          if (ref.watch(sessionForAccountProvider(account)) case final session?
              when session.account.key == account)
            for (final timeline in session.timelines)
              if (gate.timelineKindBlockReason(timeline.id) == null)
                (session: session, timeline: timeline),
    ];
    final source = ref.watch(
      tinyTimelineSourceProvider((widget.kind, current)),
    );
    final defaultChoices = choices.where(
      (c) => c.session.account.key == current,
    );
    final defaultKind = widget.kind == TimelineKind.bundle
        ? defaultChoices
                  .where((c) => c.timeline == TimelineKind.home)
                  .firstOrNull
                  ?.timeline ??
              defaultChoices.firstOrNull?.timeline
        : widget.kind;
    final selected =
        source.value ??
        (current != null && defaultKind != null
            ? (accountKey: current, kindId: defaultKind.id)
            : null);
    final choice = choices
        .where(
          (c) =>
              c.session.account.key == selected?.accountKey &&
              c.timeline.id == selected?.kindId,
        )
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(leadingWidth: windowAwareLeadingWidth(context), leading: windowAwareImpliedLeading(context), title: Text(l.homeTimelineSettings)),
      body: ListView(
        children: [
          RasqSectionHeader(
            title: l.nodeprogTimelineAlgorithmsHeader,
            topMargin: 0,
          ),
          TextButton.icon(
            key: const ValueKey('tiny.tl.addAlgorithm'),
            onPressed: null,
            icon: const Icon(Icons.add),
            label: Text(l.nodeprogTimelineAddAlgorithm),
          ),
          RasqSectionHeader(title: l.nodeprogTimelineSourcesHeader),
          if (source.isLoading)
            const RasqLoading()
          else
            ListTile(
              key: const ValueKey('tiny.tl.source'),
              leading: const Icon(Icons.dynamic_feed_outlined),
              title: Text(choice?.timeline.label ?? widget.kind.label),
              subtitle: choice == null
                  ? null
                  : Text('${choice.session.account}'),
            ),
          TextButton.icon(
            key: const ValueKey('tiny.tl.addSource'),
            onPressed: choices.isEmpty || _busy || source.isLoading
                ? null
                : () => _choose(current, choices),
            icon: const Icon(Icons.add),
            label: Text(l.nodeprogTimelineAddSource),
          ),
        ],
      ),
    );
  }
}

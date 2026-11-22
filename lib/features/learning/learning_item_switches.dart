import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import 'learning_optout.dart';

/// 学習の項目のスイッチ (D-656)。設定の「学習へのデータ提供」と、お知らせのページの枠(`learning.preferences`)が同じものを使う。
class LearningItemSwitch extends ConsumerStatefulWidget {
  const LearningItemSwitch({super.key, required this.item, required this.title, required this.subtitle, this.detail});
  final LearningItem item;
  final String title;
  final String subtitle;
  final String? detail;

  @override
  ConsumerState<LearningItemSwitch> createState() => _LearningItemSwitchState();
}

class _LearningItemSwitchState extends ConsumerState<LearningItemSwitch> {
  bool _saving = false;

  Future<void> _set(bool allow) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = allow ? context.l10n.settingsLearningItemAllowFailed : context.l10n.settingsLearningItemRefuseFailed;
    setState(() => _saving = true);
    final ok = await ref.read(savedLearningPreferencesProvider.notifier).save(widget.item, allow);
    if (mounted) setState(() => _saving = false);
    if (!ok) messenger?.showSnackBar(SnackBar(content: Text(failed)));
  }

  @override
  Widget build(BuildContext context) {
    final choice = ref.watch(learningChoiceProvider(widget.item));
    final l = context.l10n;
    final origin = switch (choice?.origin) {
      LearningChoiceOrigin.sns => l.settingsLearningItemFromSns,
      LearningChoiceOrigin.unknown => l.settingsLearningItemUnknown,
      _ => null,
    };
    return RasqSwitchListTile(
      title: widget.title,
      subtitle: origin == null ? widget.subtitle : '${widget.subtitle}\n$origin',
      detail: widget.detail,
      value: choice?.allow ?? false,
      enabled: choice != null && !_saving,
      onChanged: choice == null || _saving ? null : _set,
    );
  }
}

/// お知らせのページに埋め込む枠: 全部の項目と、ON が同意ではないことの注意。
class LearningPreferencesFrame extends StatelessWidget {
  const LearningPreferencesFrame({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('learning.preferences.frame'),
      margin: const EdgeInsets.symmetric(vertical: RasqSpacing.sm),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(RasqSizes.radiusMd)),
      child: Material(
        type: MaterialType.transparency,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LearningItemSwitch(
            key: const ValueKey('learning.frame.relational'),
            item: LearningItem.relational,
            title: l.settingsLearningKindRelationalTitle,
            subtitle: l.settingsLearningKindRelationalSubtitle,
          ),
          LearningItemSwitch(
            key: const ValueKey('learning.frame.cloudRelational'),
            item: LearningItem.cloudRelational,
            title: l.settingsLearningKindCloudTitle,
            subtitle: l.settingsLearningKindCloudSubtitle,
          ),
          LearningItemSwitch(key: const ValueKey('learning.frame.rai'), item: LearningItem.rai, title: 'RAi', subtitle: l.settingsLearningKindRaiSubtitle),
          Padding(
            padding: const EdgeInsets.all(RasqSpacing.sm),
            child: Text(l.settingsLearningItemNotConsent, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
          ),
        ]),
      ),
    );
  }
}

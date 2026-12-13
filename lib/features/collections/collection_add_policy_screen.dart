import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../backend/rasq_collections_api.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';

/// 自分を RASQ リスト / クリップに入れてよい人 (D-904、Central S-158)。
/// 誰でも / 制限あり / フォローしている人だけ / 指定した人だけ / 自分だけ。新しく入れられるときだけ効く(すでに入っているものは「抜ける」で)。
final collectionAddPolicyProvider = FutureProvider.autoDispose<RasqCollectionAddPolicy?>((ref) async {
  final api = ref.watch(rasqCollectionsApiProvider);
  return api?.addPolicy();
});

class CollectionAddPolicyScreen extends ConsumerStatefulWidget {
  const CollectionAddPolicyScreen({super.key});
  @override
  ConsumerState<CollectionAddPolicyScreen> createState() => _CollectionAddPolicyScreenState();
}

class _CollectionAddPolicyScreenState extends ConsumerState<CollectionAddPolicyScreen> {
  RasqAddPolicy? _policy;
  List<String>? _allowed;
  final _handle = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _handle.dispose();
    super.dispose();
  }

  Future<void> _save(RasqAddPolicy policy, {List<String>? allowed}) async {
    final api = ref.read(rasqCollectionsApiProvider);
    if (api == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await api.setAddPolicy(policy, allowedHandles: allowed);
      if (!mounted) return;
      setState(() {
        _policy = r.policy;
        _allowed = [for (final a in r.allowed) a.handle];
      });
    } catch (e) {
      if (mounted) setState(() => _error = context.l10n.collectionsActionFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final loaded = ref.watch(collectionAddPolicyProvider);
    final remote = loaded.value;
    final policy = _policy ?? remote?.policy ?? RasqAddPolicy.everyone;
    final allowed = _allowed ?? [for (final a in remote?.allowed ?? const <RasqCollectionOwner>[]) a.handle];
    final options = <(RasqAddPolicy, String, String)>[
      (RasqAddPolicy.everyone, l10n.collectionsAddPolicyEveryone, l10n.collectionsAddPolicyEveryoneHint),
      (RasqAddPolicy.restricted, l10n.collectionsAddPolicyRestricted, l10n.collectionsAddPolicyRestrictedHint),
      (RasqAddPolicy.followees, l10n.collectionsAddPolicyFollowees, l10n.collectionsAddPolicyFolloweesHint),
      (RasqAddPolicy.allowed, l10n.collectionsAddPolicyAllowed, l10n.collectionsAddPolicyAllowedHint),
      (RasqAddPolicy.none, l10n.collectionsAddPolicyNone, l10n.collectionsAddPolicyNoneHint),
    ];
    return Scaffold(
      appBar: RasqPageHeader(title: l10n.collectionsAddPolicyTitle),
      body: loaded.isLoading && remote == null
          ? const RasqLoading()
          : ListView(padding: const EdgeInsets.only(bottom: 48), children: [
              Padding(
                padding: const EdgeInsets.all(RasqSpacing.page),
                child: Text(l10n.collectionsAddPolicyIntro, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
              ),
              if (_error != null || loaded.hasError)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
                  child: Text(_error ?? '${loaded.error}', key: const ValueKey('addPolicy.error'), style: RasqTypography.bodySmall.copyWith(color: RasqTokens.of(context).danger)),
                ),
              RadioGroup<RasqAddPolicy>(
                groupValue: policy,
                onChanged: (v) {
                  if (v != null && !_busy) _save(v);
                },
                child: Column(children: [
                  for (final (p, title, hint) in options)
                    RadioListTile<RasqAddPolicy>(key: ValueKey('addPolicy.${p.wire}'), value: p, title: Text(title), subtitle: Text(hint, style: RasqTypography.caption)),
                ]),
              ),
              if (policy == RasqAddPolicy.allowed) ...[
                RasqSectionHeader(title: l10n.collectionsAddPolicyAllowedList, topMargin: RasqSpacing.sm),
                for (final h in allowed)
                  RasqListTile(
                    key: ValueKey('addPolicy.allowed.$h'),
                    title: '@$h',
                    trailing: IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: _busy ? null : () => _save(RasqAddPolicy.allowed, allowed: [for (final x in allowed) if (x != h) x]),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
                  child: Row(children: [
                    Expanded(child: RasqInput(key: const ValueKey('addPolicy.handle'), controller: _handle, hintText: l10n.collectionsAddPolicyHandleHint)),
                    const SizedBox(width: RasqSpacing.sm),
                    FilledButton(
                      key: const ValueKey('addPolicy.add'),
                      onPressed: _busy
                          ? null
                          : () {
                              final h = _handle.text.trim().replaceFirst(RegExp('^@'), '');
                              if (h.isEmpty) return;
                              _handle.clear();
                              _save(RasqAddPolicy.allowed, allowed: {...allowed, h}.toList());
                            },
                      child: Text(l10n.collectionsAddPolicyAdd),
                    ),
                  ]),
                ),
              ],
            ]),
    );
  }
}

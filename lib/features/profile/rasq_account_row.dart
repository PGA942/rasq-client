import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../app/navigation.dart';
import '../../backend/orgate_client.dart';
import '../../backend/rasq_account.dart' show currentCentralAccountIdProvider;
import '../../backend/rasq_account_page_api.dart';
import '../../l10n/l10n.dart';
import '../vc/astell_providers.dart' show astellFollowingProvider;

/// RASQ アカウントの人の行 (D-941)。SNS の人の行 ([RasqUserRow]、フォロー中 / フォロワー / リアクションした人の一覧) と
/// **同じ並び**にそろえる: 大きいアイコン → 名前 / @ハンドル + RASQ の印 → (右) フォローのピル。下に [subtitle](時刻など)と
/// [bio](あれば 2 行まで)。行を押すと、その人の RASQ アカウントのページ。
///
/// フォローのピルは自分と、ログインしていないときは出さない。押すと Central `PUT/DELETE /me/following/{id}` (D-896)。
class RasqAccountRow extends ConsumerStatefulWidget {
  const RasqAccountRow({super.key, required this.id, required this.handle, required this.displayName, this.avatarUrl, this.subtitle, this.bio, this.leading, this.onTap});

  final String id;
  final String handle;
  final String displayName;
  final Uri? avatarUrl;
  final String? subtitle;
  final String? bio;

  /// アイコンの前に置くもの(リアクションの絵など)。
  final Widget? leading;

  /// null = その人のアカウントページへ。
  final VoidCallback? onTap;

  @override
  ConsumerState<RasqAccountRow> createState() => _RasqAccountRowState();
}

class _RasqAccountRowState extends ConsumerState<RasqAccountRow> {
  bool _busy = false;
  bool? _pending;

  Future<void> _toggle(bool following) async {
    final api = ref.read(rasqAccountPageApiProvider);
    if (api == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _pending = !following;
    });
    try {
      await api.setFollowing(widget.id, !following);
      ref.invalidate(rasqFollowingProvider);
      ref.invalidate(astellFollowingProvider);
      await ref.read(rasqFollowingProvider.future);
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.profilePageFollowFailed(e is OrgateException ? e.message : '$e'))));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pending = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final me = ref.watch(currentCentralAccountIdProvider);
    final showFollow = me != null && widget.id.isNotEmpty && widget.id != me;
    final state = showFollow ? ref.watch(rasqFollowingProvider) : null;
    final following = _pending ?? state?.value?.contains(widget.id) ?? false;
    final name = widget.displayName.isEmpty ? widget.handle : widget.displayName;
    final bio = widget.bio;
    return InkWell(
      key: ValueKey('rasqAccountRow.${widget.handle}'),
      onTap: widget.onTap ?? () => context.pushRasqAccount(widget.handle),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.md),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.leading != null) ...[widget.leading!, const SizedBox(width: RasqSpacing.sm)],
          RasqAvatar(imageUrl: widget.avatarUrl, size: RasqSizes.avatarLg, fallbackLabel: name),
          const SizedBox(width: RasqSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: RasqTypography.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Row(children: [
                      Flexible(child: Text('@${widget.handle}', style: RasqTypography.handle.copyWith(color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 4),
                      const _RasqMark(),
                    ]),
                    if (widget.subtitle != null) Text(widget.subtitle!, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
                  ]),
                ),
                if (showFollow)
                  RasqTogglePillButton(
                    key: ValueKey('rasqAccountRow.follow.${widget.handle}'),
                    label: l10n.profilePageFollow,
                    activeLabel: l10n.profilePageFollowing,
                    active: following,
                    onPressed: _busy || !(state?.hasValue ?? false) ? null : () => _toggle(following),
                  ),
              ]),
              if (bio != null && bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(bio, style: RasqTypography.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// SNS の行の SNS の印 ([RasqSnsPill]) の代わり: RASQ のアイコン + 「RASQ」。
class _RasqMark extends StatelessWidget {
  const _RasqMark();
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Image.asset(RasqBrandAssets.icon, package: RasqBrandAssets.package, width: 12, height: 12),
        const SizedBox(width: 3),
        Text('RASQ', style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant, fontSize: 10, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

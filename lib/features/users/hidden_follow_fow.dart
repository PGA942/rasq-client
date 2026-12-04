import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart' show overlayManagerProvider;
import '../../app/router.dart' show routerProvider;
import '../../l10n/l10n.dart';
import '../../session/session_providers.dart' show currentSnsSessionProvider;
import '../../shell/third_column.dart' show fowColumnOf;

const hiddenFollowFowId = 'profile.hiddenFollowCount';

/// SNS の「アカウント」の設定ページ(Misskey ではフォロー / フォロワーの公開範囲がある、`settings_pages.dart`)。
const hiddenFollowSettingsRoute = '/settings/dsl/sns.account';

/// 🔒 のフォロー / フォロワーの説明 (D-791、ユーザー指定 2026-12-04): 太字で「このユーザーは、フォローを非公開にしています」、
/// その下に「Misskey ではフォローリストを非公開にすることができます。」と「設定へ移動」。見出しにキャンセル。
/// 外を押すと閉じる(後ろは触れない、D-788)。
Future<void> showHiddenFollowExplain(
  WidgetRef ref,
  BuildContext anchor, {
  required String key,
  required FollowListVisibility visibility,
  required String label,
}) {
  final box = anchor.findRenderObject() as RenderBox;
  return ref.read(overlayManagerProvider).showFow<void>(
        id: hiddenFollowFowId,
        barrierBehavior: OverlayBarrierBehavior.dismissDiscard,
        spec: FowSpec(
          title: label,
          cancelText: MaterialLocalizations.of(anchor).cancelButtonLabel,
          anchor: box.localToGlobal(Offset.zero) & box.size,
          columnIndex: fowColumnOf(anchor),
          initialHeightFactor: 0.3,
        ),
        builder: (_, handle) => HiddenFollowExplain(
          followers: key == 'followers',
          visibility: visibility,
          onOpenSettings: () {
            handle.cancel();
            ref.read(routerProvider).push(hiddenFollowSettingsRoute);
          },
        ),
      );
}

/// 説明の中身。設定へは、いま使っているアカウントが Misskey のときだけ(ほかの SNS の設定ページには公開範囲が無い)。
class HiddenFollowExplain extends ConsumerWidget {
  const HiddenFollowExplain({super.key, required this.followers, required this.visibility, required this.onOpenSettings});
  final bool followers;
  final FollowListVisibility visibility;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final misskey = ref.watch(currentSnsSessionProvider)?.account.kind == SnsKind.misskey;
    final headline = switch ((followers, visibility)) {
      (false, FollowListVisibility.followers) => l.profilePageHiddenFollowingFollowersOnly,
      (true, FollowListVisibility.followers) => l.profilePageHiddenFollowersFollowersOnly,
      (false, _) => l.profilePageHiddenFollowing,
      (true, _) => l.profilePageHiddenFollowers,
    };
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        key: const ValueKey('hiddenFollow.body'),
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.page),
        children: [
          Text(headline, key: const ValueKey('hiddenFollow.headline'), style: RasqTypography.body.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: RasqSpacing.xs),
          Text(
            followers ? l.profilePageHiddenFollowersMisskey : l.profilePageHiddenFollowingMisskey,
            style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (misskey) ...[
            const SizedBox(height: RasqSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('hiddenFollow.settings'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
                onPressed: onOpenSettings,
                child: Text(l.profilePageHiddenFollowSettings),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart' show rasqUltraLowResource;

import '../features/child_safe/child_safe_providers.dart' show childGateProvider;
import '../features/dm/dm_providers.dart' show dmRoomsProvider;
import '../features/home/new_posts_pill.dart' show homeUnseenTimelinesProvider;
import '../features/notifications/notifications_screen.dart' show unreadNotificationCountProvider;
import '../features/vc/astell_providers.dart' show astellHomeProvider;
import '../l10n/l10n.dart';
import 'nav.dart';

/// フッター(幅の広い画面ではレール)のアイコンのバッジ (D-611)。
///
/// - ホーム: 点 = 「新しい投稿」の札 (D-506) を出している TL がある(届いたのに、まだ上まで見ていない投稿)。
///   隠れた TL は読み直さない (D-508) ので、ほかのタブにいる間に届いた分は、ホームへ戻って読み直したときに付く。
/// - ASTell: 点 = フォロー中のホストか招待のルームが開いている(予約中は除く)。
/// - 通知: 数 = 未読の通知(RASQ アカウント FOW の左端と同じ、D-557)。
/// - DM: 数 = ルームの未読の合計。
/// 見守りでそのタブを止めていれば出さない。数は 99 を超えたら「99+」。

/// タブのバッジ: null = 無し、0 = 点、1 以上 = 数。
final navBadgeProvider = Provider.family<int?, RasqNavTab>((ref, tab) {
  switch (tab) {
    case RasqNavTab.home:
      return ref.watch(homeUnseenTimelinesProvider).isEmpty ? null : 0;
    case RasqNavTab.vc:
      if (!ref.watch(childGateProvider).featureAllowed('astell.join')) return null;
      final home = ref.watch(astellHomeProvider).value;
      final live = home != null && [...home.following, ...home.invited].any((r) => r.isOpen && !r.isScheduled);
      return live ? 0 : null;
    case RasqNavTab.notifications:
      final n = ref.watch(unreadNotificationCountProvider);
      return n > 0 ? n : null;
    case RasqNavTab.dm:
      final rooms = ref.watch(dmRoomsProvider).value ?? const [];
      final n = rooms.fold<int>(0, (sum, r) => sum + r.unreadCount);
      return n > 0 ? n : null;
    case RasqNavTab.search:
      return null;
  }
});

/// バッジの読み上げ(タブの名前に足す)。
String? navBadgeSemantics(int? badge) => switch (badge) {
      null => null,
      0 => appL10n.shellNavBadgeNew,
      final n => appL10n.shellNavBadgeCount(n),
    };

/// アイコンにバッジを重ねる。[blocked] = 見守りで止めたタブ(出さない)。
class RasqNavBadge extends ConsumerWidget {
  const RasqNavBadge({super.key, required this.tab, required this.child, this.blocked = false});
  final RasqNavTab tab;
  final Widget child;
  final bool blocked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badge = blocked || rasqUltraLowResource ? null : ref.watch(navBadgeProvider(tab));
    if (badge == null) return child;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: navBadgeSemantics(badge),
      child: Badge(
        key: ValueKey('nav.badge.${tab.name}'),
        backgroundColor: scheme.error,
        textColor: scheme.onError,
        smallSize: 9,
        label: badge == 0 ? null : Text(badge > 99 ? '99+' : '$badge'),
        child: child,
      ),
    );
  }
}

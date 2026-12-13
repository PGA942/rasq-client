import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../backend/announcements_api.dart';
import '../../l10n/l10n.dart';
import 'announcement_page.dart';
import 'announcement_providers.dart';
import 'announcement_sample.dart';

/// 通知の一覧のいちばん上に重ねる、RASQ からのお知らせ (D-656) と SNS のサーバーからのお知らせ (D-657)。
///
/// 「すべて」= 未読だけ。「RASQ」= 既読も含めて全部([all]、読み返す場所)。
/// SNS のお知らせは「運営」のタブ (D-915) に分けたので、「RASQ」では出さない([sns] = false)。
class AnnouncementTiles extends ConsumerWidget {
  const AnnouncementTiles({super.key, this.all = false, this.sns = true});
  final bool all;
  final bool sns;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(announcementReadProvider);
    final tag = Localizations.localeOf(context).toLanguageTag();
    final rasq = <RasqAnnouncement>[
      ...?ref.watch(rasqAnnouncementsProvider).value,
      if (RasqDeveloperMode.of(context)) sampleAnnouncement(context.l10n, tag),
    ];
    final sns = this.sns ? ref.watch(snsAnnouncementsProvider).value ?? const <SnsAnnouncementItem>[] : const <SnsAnnouncementItem>[];
    final tiles = <Widget>[
      for (final a in rasq)
        if (all || !isRasqAnnouncementRead(read, a)) RasqAnnouncementTile(announcement: a, read: isRasqAnnouncementRead(read, a)),
      for (final x in sns)
        if (all || !isSnsAnnouncementRead(read, x)) SnsAnnouncementTile(item: x, read: isSnsAnnouncementRead(read, x)),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('announcements.tiles'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final t in tiles) ...[t, const Divider(height: 1)],
      ],
    );
  }
}

Widget _unreadGround(BuildContext context, {required bool read, required Widget child}) =>
    read ? child : ColoredBox(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08), child: child);

class RasqAnnouncementTile extends StatelessWidget {
  const RasqAnnouncementTile({super.key, required this.announcement, required this.read});
  final RasqAnnouncement announcement;
  final bool read;

  @override
  Widget build(BuildContext context) {
    final a = announcement;
    final l = context.l10n;
    final tag = Localizations.localeOf(context).toLanguageTag();
    final from = a.sample ? l.notificationsAnnouncementFromSample : l.notificationsAnnouncementFromRasq;
    final summary = RasqAnnouncement.localized(a.summary, tag);
    return _unreadGround(
      context,
      read: read,
      child: RasqListTile(
        key: ValueKey('announcement.rasq.${a.id}'),
        leading: const Icon(Icons.campaign_outlined),
        title: RasqAnnouncement.localized(a.title, tag),
        subtitle: summary.isEmpty ? from : '$from\n$summary',
        divider: false,
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RasqAnnouncementPage(announcement: a))),
      ),
    );
  }
}

class SnsAnnouncementTile extends StatelessWidget {
  const SnsAnnouncementTile({super.key, required this.item, required this.read});
  final SnsAnnouncementItem item;
  final bool read;

  @override
  Widget build(BuildContext context) {
    final a = item.announcement;
    return _unreadGround(
      context,
      read: read,
      child: RasqListTile(
        key: ValueKey('announcement.sns.${a.id}'),
        leading: RasqSnsPill(account: item.account, showLabel: false, dotSize: 22),
        title: a.title.isEmpty ? context.l10n.notificationsAnnouncementUntitled : a.title,
        subtitle: context.l10n.notificationsAnnouncementFromSns(item.account.instance),
        divider: false,
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SnsAnnouncementPage(item: item))),
      ),
    );
  }
}

/// 通知の「運営」タブ (D-915): Misskey などのサーバーからのお知らせを、既読も含めて全部(新しい順)。RASQ のお知らせは「RASQ」のタブ。
class SnsAnnouncementsView extends ConsumerWidget {
  const SnsAnnouncementsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(announcementReadProvider);
    final items = ref.watch(snsAnnouncementsProvider);
    Future<void> refresh() async {
      ref.invalidate(snsAnnouncementsProvider);
      await ref.read(snsAnnouncementsProvider.future);
    }

    final list = items.value ?? const <SnsAnnouncementItem>[];
    return RefreshIndicator(
      onRefresh: refresh,
      child: items.isLoading && list.isEmpty
          ? const RasqLoading()
          : ListView(key: const ValueKey('notifications.admin'), physics: const AlwaysScrollableScrollPhysics(), children: [
              if (list.isEmpty) ...[const SizedBox(height: 120), RasqEmptyView(title: context.l10n.notificationsAdminEmpty)],
              for (final x in list) ...[SnsAnnouncementTile(item: x, read: isSnsAnnouncementRead(read, x)), const Divider(height: 1)],
            ]),
    );
  }
}

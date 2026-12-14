import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rrl_core/rrl_core.dart';
import 'package:rrl_renderer/rrl_renderer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../web/content_menu.dart' show ContentMenuArea;
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../backend/announcements_api.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../../text/inline_spans.dart';
import '../learning/learning_item_switches.dart';
import '../users/open_mention.dart';
import 'announcement_providers.dart';

/// お知らせのページに埋め込める枠(`Slot` の名前 → アプリの部品)。足すときはここへ。知らない名前は何も出さない。
const announcementFrames = <String, Widget>{'learning.preferences': LearningPreferencesFrame()};

/// RASQ からのお知らせのページ (D-656): RRL の木 + 埋め込みの枠 + 既読のボタン。**既読は同意ではない**。
/// 木はプラグインと同じ描き手・同じ予算で描く。画像は端末内だけ(`localOnly`)、イベントは受けない。
class RasqAnnouncementPage extends ConsumerWidget {
  const RasqAnnouncementPage({super.key, required this.announcement});
  final RasqAnnouncement announcement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = announcement;
    final l = context.l10n;
    RrlNode? node;
    try {
      node = RrlNode.fromJson(a.page);
    } catch (e) {
      debugPrint('announcement ${a.id}: $e');
    }
    return _AnnouncementScaffold(
      title: l.notificationsAnnouncementPageTitle,
      heading: RasqAnnouncement.localized(a.title, Localizations.localeOf(context).toLanguageTag()),
      from: a.sample ? l.notificationsAnnouncementFromSample : l.notificationsAnnouncementFromRasq,
      at: a.publishedAt,
      read: isRasqAnnouncementRead(ref.watch(announcementReadProvider), a),
      onRead: () async {
        await markRasqAnnouncementRead(ref, a);
        return true;
      },
      body: node == null
          ? Text(l.notificationsAnnouncementBroken)
          : RrlRenderer(
              node: node,
              host: RrlHost(instanceScope: 'announcement:${a.id}', scope: RrlScope(const {}), slots: announcementFrames),
            ),
    );
  }
}

/// SNS のサーバーからのお知らせのページ (D-657)。既読は SNS へも書く。
class SnsAnnouncementPage extends ConsumerWidget {
  const SnsAnnouncementPage({super.key, required this.item});
  final SnsAnnouncementItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = item.announcement;
    final l = context.l10n;
    final account = item.account;
    final image = a.imageUrl;
    return _AnnouncementScaffold(
      title: l.notificationsAnnouncementPageTitle,
      heading: a.title.isEmpty ? l.notificationsAnnouncementUntitled : a.title,
      from: l.notificationsAnnouncementFromSns(account.instance),
      at: a.createdAt,
      read: isSnsAnnouncementRead(ref.watch(announcementReadProvider), item),
      onRead: () => markSnsAnnouncementRead(ref, item),
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ContentMenuArea(child: RasqRichText(
          InlineSpans.parse(
            a.text,
            emojis: ref.watch(emojiCacheProvider),
            onLink: (u) => launchUrl(u, mode: LaunchMode.externalApplication),
            onMention: (handle, host) => openMention(context, ref, handle: handle, host: host ?? account.instance, account: account.key),
            onHashtag: (t) => context.pushTrend(t),
          ),
          style: RasqTypography.body,
        )),
        if (image != null && rasqMediaAllowed(context, image)) ...[
          const SizedBox(height: RasqSpacing.md),
          Image(image: rasqMediaImage(context, image), fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
        ],
      ]),
    );
  }
}

class _AnnouncementScaffold extends StatefulWidget {
  const _AnnouncementScaffold({required this.title, required this.heading, required this.from, required this.read, required this.onRead, required this.body, this.at});
  final String title;
  final String heading;
  final String from;
  final DateTime? at;
  final bool read;
  final Future<bool> Function() onRead;
  final Widget body;

  @override
  State<_AnnouncementScaffold> createState() => _AnnouncementScaffoldState();
}

class _AnnouncementScaffoldState extends State<_AnnouncementScaffold> {
  bool _busy = false;

  Future<void> _read() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.notificationsAnnouncementReadFailed;
    setState(() => _busy = true);
    final ok = await widget.onRead();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      navigator.pop();
    } else {
      messenger?.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final at = widget.at;
    return Scaffold(
      appBar: RasqPageHeader(title: widget.title, showMore: false, onBack: () => Navigator.of(context).maybePop()),
      body: ListView(
        key: const ValueKey('announcement.page'),
        padding: const EdgeInsets.all(RasqSpacing.page),
        children: [
          Text(widget.heading, style: RasqTypography.title),
          const SizedBox(height: RasqSpacing.xs),
          Row(children: [
            Expanded(child: Text(widget.from, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
            if (at != null) RasqTimestamp(at),
          ]),
          const SizedBox(height: RasqSpacing.md),
          widget.body,
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.sm),
          child: FilledButton(
            key: const ValueKey('announcement.read'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            onPressed: widget.read || _busy ? null : _read,
            child: Text(widget.read ? l.notificationsAnnouncementAlreadyRead : l.notificationsAnnouncementMarkRead),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../shell/header_account_button.dart' show showAccountPickerPanel;
import '../compose/account_select.dart';
import '../compose/compose_target.dart';
import '../compose/composer_sheet.dart';
import '../post/share_fow.dart' show ShareChip;
import '../plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../post/share_out.dart' show externalSharerProvider;

/// **Web ページの共有 FOW** (D-801): Web カラムのヘッダーの操作欄の共有ボタンで開く。投稿の共有 FOW(`share_fow.dart`、D-170 / D-521)
/// と同じ作法 — ふつうの FOW(カラムの下にドック、見出しの左にアカウントの選択、キャンセル / 外側のタップで閉じる、
/// フッターにリンク)、上段に正方形のボタンを横に並べ、下に「その他」。
///
/// - 上段: 外部ブラウザー / リンクをコピー / 他のアカウントで共有(選んだアカウントのコンポーザーに URL)/ 他のアプリ(OS の共有シート)。
/// - その他: DM で共有(選んだアカウントの DM の部屋 → コンポーザーに URL)。
/// - 共有するのは**利用者が今見ているページの URL** だけ。ページを開いたプラグインには何も渡さない(「プラグインに共有」の段は出さない)。
const webShareFowId = 'fow.web.share';
const webShareDmFowId = 'fow.web.share.dm';

Future<void> showWebPageShareFow(WidgetRef ref, Uri url, {int column = 0}) async {
  final manager = ref.read(overlayManagerProvider);
  final sessions = ref.read(sessionsProvider).value?.sessions ?? const <AccountSession>[];
  final current = ref.read(currentAccountSessionProvider);
  final selected = ValueNotifier<AccountSession?>(sessions.where((s) => s.account.key == current?.account.key).firstOrNull ?? sessions.firstOrNull);
  final link = '$url';

  Future<void> openComposer(ComposeTarget target) async {
    final s = selected.value;
    manager.close(webShareFowId);
    await showComposer(ref, target, initialText: link, postAs: s, column: column);
  }

  final spec = FowSpec(
    type: FowPanelType.widget,
    initialHeightFactor: 0.5,
    minHeightFactor: 0.3,
    maxHeightFactor: 0.92,
    dockAboveFooter: true,
    columnIndex: column,
    cancelText: appL10n.postShareCancel,
    closeOnOutsideTap: true,
    headerLeading: Padding(
      padding: const EdgeInsets.only(left: RasqSpacing.sm),
      child: ValueListenableBuilder<AccountSession?>(
        valueListenable: selected,
        builder: (context, s, _) {
          if (s == null) return const SizedBox(width: 200);
          return Builder(
            builder: (ctx) => AccountSelectPill(
              key: const ValueKey('web.share.account'),
              maxWidth: 220,
              account: s.account,
              displayName: s.displayName,
              avatarUrl: s.avatarUrl,
              tooltip: sessions.length > 1 ? ctx.l10n.postShareAccountTooltip : ctx.l10n.postShareAccountFixedTooltip,
              onTap: sessions.length <= 1
                  ? null
                  : () async {
                      final pick = await showAccountPickerPanel(ctx, ref, id: 'web.share.account', accounts: [for (final c in sessions) c.account], selected: s.account);
                      if (pick != null) selected.value = sessions.where((c) => c.account == pick).firstOrNull ?? selected.value;
                    },
            ),
          );
        },
      ),
    ),
    footer: FowFooter(leading: Text(link, key: const ValueKey('web.share.link'), maxLines: 1, overflow: TextOverflow.ellipsis)),
  );
  try {
    await manager.showFow<void>(
      id: webShareFowId,
      spec: spec,
      semanticsLabel: appL10n.webShareSemantics,
      builder: (ctx, handle) => _WebShareBody(url: url, selected: selected, column: column, onComposer: openComposer),
    );
  } finally {
    manager.closeOwnedBy(webShareFowId);
    selected.dispose();
  }
}

class _WebShareBody extends ConsumerWidget {
  const _WebShareBody({required this.url, required this.selected, required this.column, required this.onComposer});
  final Uri url;
  final ValueNotifier<AccountSession?> selected;
  final int column;
  final Future<void> Function(ComposeTarget target) onComposer;

  void _snack(WidgetRef ref, String message) => ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(message)));

  Future<void> _dm(BuildContext context, WidgetRef ref) async {
    final s = selected.value;
    final session = s == null ? ref.read(currentSnsSessionProvider) : ref.read(pluginRegistryProvider).session(s);
    if (session == null) return;
    final room = await ref.read(overlayManagerProvider).showFow<DmRoom>(
      id: webShareDmFowId,
      ownerId: webShareFowId,
      spec: FowSpec(type: FowPanelType.widget, title: context.l10n.postShareDmTitle, cancelText: context.l10n.postShareClose, initialHeightFactor: 0.5, dockAboveFooter: true, columnIndex: column),
      builder: (ctx, handle) => FutureBuilder<List<DmRoom>>(
        future: session.dmRooms(),
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final rooms = snap.data ?? const <DmRoom>[];
          if (rooms.isEmpty) return Center(child: Text(ctx.l10n.postShareDmNoRooms, style: RasqTypography.bodySmall));
          return ListView(padding: EdgeInsets.zero, children: [
            for (final r in rooms)
              RasqListTile(
                key: ValueKey('web.share.dm.${r.id}'),
                leading: RasqAvatar(imageUrl: r.peer.avatarUrl, size: RasqSizes.avatarSm, fallbackLabel: r.peer.displayName),
                title: r.displayTitle,
                subtitle: '@${r.peer.handle}',
                onTap: () => handle.close(result: r),
              ),
          ]);
        },
      ),
    );
    if (room != null) await onComposer(ComposeDm(room));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final link = '$url';
    final actions = [
      ShareChip(
        key: const ValueKey('web.share.browser'),
        icon: Icons.open_in_browser,
        label: l.postShareOpenBrowser,
        onTap: () => unawaited(launchUrl(url, mode: LaunchMode.externalApplication)),
      ),
      ShareChip(
        key: const ValueKey('web.share.copyLink'),
        icon: Icons.link,
        label: l.postShareCopyLink,
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: link));
          _snack(ref, l.postShareLinkCopied);
        },
      ),
      ShareChip(key: const ValueKey('web.share.otherAccount'), icon: Icons.switch_account_outlined, label: l.postShareOtherAccount, onTap: () => unawaited(onComposer(const ComposeNormal()))),
      Builder(
        builder: (chip) => ShareChip(
          key: const ValueKey('web.share.external'),
          icon: Icons.ios_share,
          label: l.postShareExternal,
          onTap: () {
            // iPad の共有シートは押したボタンから出す。
            final box = chip.findRenderObject() as RenderBox?;
            final origin = box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size;
            unawaited(ref.read(externalSharerProvider)(text: link, origin: origin));
          },
        ),
      ),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.page), children: [
      SizedBox(
        height: ShareChip.edge,
        child: ListView.separated(
          key: const ValueKey('web.share.quickActions'),
          scrollDirection: Axis.horizontal,
          itemCount: actions.length,
          itemBuilder: (_, index) => actions[index],
          separatorBuilder: (_, _) => const SizedBox(width: RasqSpacing.sm),
        ),
      ),
      RasqSectionHeader(title: l.postShareOtherHeader, topMargin: RasqSpacing.md),
      RasqListTile(key: const ValueKey('web.share.dm'), leading: Icon(Icons.mail_outline, size: 20, color: scheme.onSurfaceVariant), title: l.postShareDmTitle, subtitle: l.postShareDmSubtitle, onTap: () => unawaited(_dm(context, ref))),
    ]);
  }
}

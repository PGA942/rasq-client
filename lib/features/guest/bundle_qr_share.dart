import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../post/share_out.dart' show externalSharerProvider;
import '../profile/rasq_account_page_screen.dart' show RasqSnsTileChip;
import '../web/tile_link.dart';
import 'bundle_qr.dart';

/// 未ログインのバンドルの共有 (D-838)。共有の FOW(D-604 の他のアプリへの共有と同じ形: 見本 → 切り替え → 共有する)。
const bundleQrShareFowId = 'fow.share.bundle';

/// 書き出しの口(テストで同じ isolate にする)。端末では別の isolate で。
final bundleQrRendererProvider = Provider<Future<Uint8List> Function(List<BundleQrAccount>)>(
  (ref) => (accounts) => kIsWeb ? Future.value(renderBundleQrPng(accounts)) : compute(renderBundleQrPng, accounts),
);

/// 共有の文面: アカウントごとのプロフィールの URL を 1 行ずつ(どの SNS の人にも開ける形)。
String bundleQrShareText(List<BundleQrAccount> accounts) => [for (final a in accounts.take(bundleQrMaxAccounts)) a.profileUrl.toString()].join('\n');

Future<void> showBundleQrShare(WidgetRef ref, List<BundleQrAccount> accounts, {int column = 0}) async {
  final manager = ref.read(overlayManagerProvider);
  final spec = FowSpec(
    type: FowPanelType.widget,
    initialHeightFactor: 0.8,
    minHeightFactor: 0.4,
    maxHeightFactor: 0.95,
    dockAboveFooter: true,
    columnIndex: column,
    title: appL10n.guestBundleShareTitle,
    cancelText: appL10n.postShareCancel,
    closeOnOutsideTap: true,
  );
  await manager.showFow<void>(
    id: bundleQrShareFowId,
    spec: spec,
    semanticsLabel: appL10n.guestBundleShareTitle,
    builder: (ctx, handle) => BundleQrShareBody(accounts: accounts, onDone: () => manager.close(bundleQrShareFowId)),
  );
}

/// 共有の FOW の中身: 文面 → 見本(QR を埋め込んだ画像)→「画像に複数アカウントの QR を埋め込む」→ 共有する。
class BundleQrShareBody extends ConsumerStatefulWidget {
  const BundleQrShareBody({super.key, required this.accounts, required this.onDone});
  final List<BundleQrAccount> accounts;
  final VoidCallback onDone;

  @override
  ConsumerState<BundleQrShareBody> createState() => _BundleQrShareBodyState();
}

class _BundleQrShareBodyState extends ConsumerState<BundleQrShareBody> {
  /// 画像に QR を埋め込む(既定は入れる)。外すと文字だけ。
  bool _withQr = true;
  Uint8List? _png;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_render());
  }

  Future<void> _render() async {
    try {
      final png = await ref.read(bundleQrRendererProvider)(widget.accounts);
      if (mounted) setState(() => _png = png);
    } catch (e) {
      debugPrint('bundle qr: $e');
      if (mounted) setState(() => _withQr = false);
    }
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      await ref.read(externalSharerProvider)(text: bundleQrShareText(widget.accounts), png: _withQr ? _png : null);
      widget.onDone();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final note = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
    final over = widget.accounts.length > bundleQrMaxAccounts;
    return ListView(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.page), children: [
      Text(bundleQrShareText(widget.accounts), key: const ValueKey('share.bundle.text'), style: RasqTypography.bodySmall),
      const SizedBox(height: RasqSpacing.md),
      SwitchListTile(
        key: const ValueKey('share.bundle.qr'),
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.guestBundleShareEmbedQr),
        subtitle: Text(over ? l10n.guestBundleShareEmbedQrOver(bundleQrMaxAccounts) : l10n.guestBundleShareEmbedQrHint),
        value: _withQr,
        onChanged: _png == null ? null : (v) => setState(() => _withQr = v),
      ),
      if (_withQr)
        _png == null
            ? Padding(padding: const EdgeInsets.all(RasqSpacing.md), child: Text(l10n.guestBundleShareRendering, key: const ValueKey('share.bundle.rendering'), style: note))
            : DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant)),
                child: Image.memory(_png!, key: const ValueKey('share.bundle.preview'), fit: BoxFit.contain, filterQuality: FilterQuality.none),
              ),
      const SizedBox(height: RasqSpacing.sm),
      FilledButton.icon(
        key: const ValueKey('share.bundle.share'),
        onPressed: _busy || (_withQr && _png == null) ? null : _share,
        icon: const Icon(Icons.ios_share, size: 18),
        label: Text(l10n.guestBundleShareButton),
      ),
    ]);
  }
}

/// 読み取った側 (D-838): QR から読んだアカウントを、アカウントページのタイルで並べる(タップでアプリ内のユーザーページか
/// ブラウザ、長押しで開き方を選ぶ)。
class BundleQrAccountsList extends StatelessWidget {
  const BundleQrAccountsList({super.key, required this.accounts});
  final List<BundleQrAccount> accounts;

  @override
  Widget build(BuildContext context) => Wrap(
        key: const ValueKey('bundleQr.accounts'),
        spacing: RasqSpacing.sm,
        runSpacing: RasqSpacing.sm,
        children: [
          for (final a in accounts)
            SizedBox(
              height: 40,
              child: Builder(builder: (context) {
                final tile = a.toTile();
                final link = TileLink.account(tile);
                return RasqSnsTileChip(tile: tile, onTap: () => link.open(context), onLongPress: (anchor) => link.choose(anchor));
              }),
            ),
        ],
      );
}

/// `rasq://bundle?a=…`(目次の QR を端末のカメラで読んだとき)の行き先 `/bundle-qr?a=…` (D-838)。
class BundleQrScreen extends StatelessWidget {
  const BundleQrScreen({super.key, required this.accounts});
  final List<BundleQrAccount> accounts;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: RasqPageHeader(title: l10n.guestBundleQrTitle, showMore: false),
      body: ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [
        Text(accounts.isEmpty ? l10n.guestBundleQrNone : l10n.guestBundleQrIntro(accounts.length), style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: RasqSpacing.md),
        BundleQrAccountsList(accounts: accounts),
      ]),
    );
  }
}

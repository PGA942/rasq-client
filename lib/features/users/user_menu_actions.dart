import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_store/rasq_store.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../collections/rasq_collections.dart' show showAddToRasqListSheet;
import '../servers/server_info_tile.dart' show showServerInfoFow;

/// 人のメニューの SNS の操作 (2026-11-26 / D-878): SNS のユーザーページの「…」と、RASQ アカウントページの「…」(つないでいる
/// SNS アカウントに向けて)で同じ処理。[action] は下の名前、[acct] = 操作に使うアカウント(`AccountId.key`、ページを引いたもの)。
///
/// - `list` / `antenna`: SNS のリスト / アンテナを選んで足す
/// - `renoteMute`: リノートのミュート
/// - `rasqList`: RASQ リストに足す(SNS の操作ではない、D-343)
/// - `server`: サーバー情報の FOW
/// - `mute` / `block` / `report`: ミュート・ブロック(確かめてから)・報告(確かめてから)。ミュート / ブロックは今の状態の逆にする
const snsUserMenuActions = {'list', 'antenna', 'renoteMute', 'rasqList', 'server', 'mute', 'block', 'report'};

Future<void> runSnsUserAction(
  WidgetRef ref, {
  required String action,
  required UserSummary u,
  required String? acct,
  required Rect anchor,
  required void Function(String message) toast,
}) async {
  final l10n = appL10n;
  final manager = ref.read(overlayManagerProvider);
  final viewer = ref.read(viewerForAccountProvider(acct));
  if (action == 'server') return showServerInfoFow(ref, u.account.instance);
  if (action == 'rasqList') {
    if (viewer != null) await showAddToRasqListSheet(ref, u, via: viewer);
    return;
  }
  final s = ref.read(sessionForAccountProvider(acct));
  if (s == null || viewer == null) return;
  final store = ref.read(followStateProvider.notifier);
  final key = followUserKey(viewer, u.id);
  final st = store.of(viewer.key, key);
  switch (action) {
    case 'mute':
      store.apply(viewer.key, key, await s.setMuted(u.id, !st.muted));
    case 'block':
      final ok = st.blocked || await manager.showAlert(id: 'user.block', title: l10n.usersBlockConfirmTitle(u.displayName), message: l10n.usersBlockConfirmMessage, confirmText: l10n.usersMenuBlock, cancelText: l10n.usersCancel, destructive: true);
      if (ok) store.apply(viewer.key, key, await s.setBlocked(u.id, !st.blocked));
    case 'report':
      final ok = await manager.showAlert(id: 'user.report', title: l10n.usersReportConfirmTitle(u.displayName), message: l10n.usersReportConfirmMessage, confirmText: l10n.usersMenuReport, cancelText: l10n.usersCancel, destructive: true);
      if (ok) await s.reportUser(u.id, 'Reported from RASQ');
    case 'renoteMute':
      await s.setRenoteMuted(u.id, true);
      toast(l10n.usersMenuRenoteMuted);
    case 'list':
      final lists = await s.lists();
      final id = lists.isEmpty
          ? null
          : await manager.showDropdown<String>(id: 'user.menu.list', anchor: anchor, items: [for (final x in lists) RasqDropdownItem(x.name, x.id)]);
      if (lists.isEmpty) toast(l10n.usersMenuNoLists);
      if (id == null) return;
      await s.addToList(id, u.id);
      toast(l10n.usersMenuAdded(lists.firstWhere((x) => x.id == id).name));
    case 'antenna':
      final antennas = await s.antennas();
      final id = antennas.isEmpty
          ? null
          : await manager.showDropdown<String>(id: 'user.menu.antenna', anchor: anchor, items: [for (final x in antennas) RasqDropdownItem(x.name, x.id)]);
      if (antennas.isEmpty) toast(l10n.usersMenuNoLists);
      if (id == null) return;
      await s.addToAntenna(id, u);
      toast(l10n.usersMenuAdded(antennas.firstWhere((x) => x.id == id).name));
  }
}

/// リストを持てる SNS か(Bluesky のリストは別の画面、Mastodon / Misskey は SNS のリスト)。
bool snsSupportsLists(SnsSession s) => s.account.kind == SnsKind.misskey || s.account.kind == SnsKind.mastodon;

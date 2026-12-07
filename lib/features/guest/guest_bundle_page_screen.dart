import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../backend/rasq_account.dart';
import '../../backend/rasq_account_page_api.dart' show RasqSnsTile;
import '../../l10n/l10n.dart';
import '../../session/guest_memos.dart';
import '../../session/rasq_account_logout.dart' show RasqProviderRead;
import '../../session/rasq_login_carry.dart';
import '../../shell/headers.dart';
import '../plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../../shell/third_column.dart' show fowColumnOf;
import '../compose/compose_target.dart';
import '../compose/composer_sheet.dart';
import '../onboarding/rasq_register_screen.dart' show openRasqAccountCreation;
import '../profile/rasq_account_page_screen.dart' show RasqSnsTileChip;
import '../web/tile_link.dart';
import 'bundle_qr.dart';
import 'bundle_qr_share.dart';
import 'local_bundle_look.dart';

/// 未ログインのアカウントバンドルの仮のアカウントページ (D-836)。
///
/// RASQ アカウントにログインせずに SNS アカウントをまとめているとき(台帳の「この端末のみ」の行)、RASQ アカウントページ
/// (D-270) の代わりに出す。作りはアカウントページに合わせる: 上から バナー / アイコン / 表示名・ハンドル(「この端末のみ」)
/// → **SNS アカウントのタイル**(同じ [RasqSnsTileChip]、タップでアプリ内のユーザーページかブラウザ)→ タブ **メモ** (D-837)。
/// - 右上の「共有」: バンドルの SNS アカウントを、文字か **複数アカウントの QR を埋め込んだ画像** (D-838) で他のアプリへ。
/// - RASQ アカウント: ログインしていなければ「ログイン / 作る」、この端末がログインしている RASQ アカウントがあれば
///   「引き継ぐ」(D-839。選んだ SNS アカウントをそのアカウントへ移して `syncBundle` で写す。メモは端末に残す)。
/// - 新しいメモは「投稿と同じ + FAB」: いつものコンポーザーをメモとして開く(送らずに端末にだけ保存)。
class GuestBundlePageScreen extends ConsumerWidget {
  const GuestBundlePageScreen({super.key, this.recordId = RasqAccountsNotifier.localId});

  /// 台帳の行の id(既定は「この端末のみ」)。
  final String recordId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final record = ref.watch(rasqAccountsProvider.select((s) => s.value?.accounts.where((a) => a.id == recordId).firstOrNull));
    final sessions = guestBundleSessions(ref.watch(sessionsProvider).value?.allSessions ?? const [], record?.sessionKeys ?? const []);
    final memos = ref.watch(guestMemosProvider.select((m) => m[recordId] ?? const <GuestMemo>[]));
    final first = sessions.firstOrNull;
    final name = (record?.displayName?.isNotEmpty ?? false) ? record!.displayName! : (first?.displayName?.isNotEmpty ?? false) ? first!.displayName! : l10n.guestBundleDefaultName;
    final handle = (record?.handle?.isNotEmpty ?? false) ? record!.handle! : first?.account.handle ?? '';
    final avatar = record?.avatarUrl ?? first?.avatarUrl;
    return Scaffold(
      appBar: RasqPageHeader(
        title: l10n.guestBundleTitle,
        actions: [
          // 名前とアイコン (D-868)。
          if (record != null && !record.isCentral)
            IconButton(
              key: const ValueKey('guestPage.edit'),
              tooltip: l10n.guestBundleEditTooltip,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => openLocalBundleLookSheet(context, ref, recordId: recordId),
            ),
          if (sessions.isNotEmpty)
            IconButton(
              key: const ValueKey('guestPage.share'),
              tooltip: l10n.guestBundleShareTooltip,
              icon: const Icon(Icons.ios_share),
              onPressed: () => showBundleQrShare(ref, [for (final s in sessions) BundleQrAccount.of(s.account, displayName: s.displayName)], column: fowColumnOf(context)),
            ),
        ],
      ),
      // 新しいメモ: 投稿と同じ + の FAB(コンポーザーをメモとして開く)。
      floatingActionButton: FloatingActionButton(
        key: const ValueKey('guestPage.compose'),
        heroTag: 'fab.guestPage',
        tooltip: l10n.guestBundleMemoCompose,
        shape: const CircleBorder(),
        onPressed: () => showComposer(ref, const ComposeNormal(), memoOwner: recordId, column: fowColumnOf(context)),
        child: const Icon(Icons.add),
      ),
      body: DefaultTabController(
        length: 1,
        child: NestedScrollView(
          headerSliverBuilder: (_, _) => [
            SliverToBoxAdapter(child: _Header(name: name, handle: handle, avatar: avatar, sessions: sessions)),
            SliverToBoxAdapter(child: _RasqAccountNotice(recordId: recordId, sessions: sessions, memoCount: memos.length)),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [Tab(text: l10n.guestBundleTabMemos)]), scheme.surface),
            ),
          ],
          body: TabBarView(children: [_MemosTab(recordId: recordId, memos: memos, name: name, avatar: avatar)]),
        ),
      ),
    );
  }
}

/// 台帳の行の SNS アカウント([keys] の順)。
List<AccountSession> guestBundleSessions(List<AccountSession> all, List<String> keys) {
  final byKey = {for (final s in all) s.account.key: s};
  return [for (final k in keys) ?byKey[k]];
}

/// 仮のアカウントページを開く (D-836)。
void openGuestBundlePage(BuildContext context, {String recordId = RasqAccountsNotifier.localId}) =>
    context.push(recordId == RasqAccountsNotifier.localId ? Routes.guestBundle : '${Routes.guestBundle}?id=${Uri.encodeQueryComponent(recordId)}');

class _Header extends StatelessWidget {
  const _Header({required this.name, required this.handle, required this.avatar, required this.sessions});
  final String name;
  final String handle;
  final Uri? avatar;
  final List<AccountSession> sessions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Stack(clipBehavior: Clip.none, children: [
        SizedBox(height: 120, width: double.infinity, child: ColoredBox(color: scheme.surfaceContainerHighest)),
        Positioned(
          left: RasqSpacing.page,
          bottom: -32,
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: scheme.surface, width: 3)),
            child: RasqAvatar(imageUrl: avatar, size: 72, fallbackLabel: name),
          ),
        ),
      ]),
      const SizedBox(height: 40),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, key: const ValueKey('guestPage.name'), style: RasqTypography.title),
          Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (handle.isNotEmpty) Text('@$handle', style: muted),
            // RASQ アカウントではない(この端末のみ)ことを、ハンドルの横で。
            Container(
              key: const ValueKey('guestPage.localBadge'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), border: Border.all(color: scheme.outlineVariant)),
              child: Text(context.l10n.guestBundleLocalBadge, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
            ),
          ]),
          const SizedBox(height: RasqSpacing.xs),
          Text(context.l10n.guestBundleIntro, style: muted),
        ]),
      ),
      // ── SNS アカウントのタイル(RASQ アカウントページと同じ部品)──
      if (sessions.isNotEmpty)
        SizedBox(
          height: 56,
          child: ListView.separated(
            key: const ValueKey('guestPage.tiles'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
            itemCount: sessions.length,
            separatorBuilder: (_, _) => const SizedBox(width: RasqSpacing.sm),
            itemBuilder: (_, i) {
              final tile = guestBundleTileOf(sessions[i]);
              final link = TileLink.account(tile);
              return RasqSnsTileChip(tile: tile, onTap: () => link.open(context), onLongPress: (anchor) => link.choose(anchor));
            },
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.all(RasqSpacing.page),
          child: Text(context.l10n.guestBundleNoAccounts, key: const ValueKey('guestPage.noAccounts'), style: muted),
        ),
    ]);
  }
}

/// SNS のセッション → アカウントページのタイル。
RasqSnsTile guestBundleTileOf(AccountSession s) {
  final a = BundleQrAccount.of(s.account, displayName: s.displayName);
  return RasqSnsTile(kind: a.kind.name, instance: a.instance, handle: a.handle, displayName: s.displayName, avatarUrl: s.avatarUrl, profileUrl: a.profileUrl);
}

/// RASQ アカウントの案内 (D-839): ログインしていなければ「ログイン / 作る」、ログインしている RASQ アカウントがあれば「引き継ぐ」。
class _RasqAccountNotice extends ConsumerWidget {
  const _RasqAccountNotice({required this.recordId, required this.sessions, required this.memoCount});
  final String recordId;
  final List<AccountSession> sessions;
  final int memoCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final ledger = ref.watch(rasqAccountsProvider).value;
    final signedIn = ref.watch(centralSignedInAccountIdsProvider) ?? const <String>{};
    final targets = [for (final a in ledger?.accounts ?? const <RasqAccountRecord>[]) if (a.isCentral && signedIn.contains(a.centralAccountId)) a];
    if (targets.isNotEmpty) {
      if (sessions.isEmpty) return const SizedBox.shrink();
      return RasqNotice(
        key: const ValueKey('guestPage.carry'),
        margin: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm),
        title: l10n.guestBundleCarryTitle,
        text: l10n.guestBundleCarryText(sessions.length),
        action: Wrap(spacing: RasqSpacing.sm, children: [
          for (final t in targets.take(3))
            TextButton(
              key: ValueKey('guestPage.carry.${t.id}'),
              onPressed: () => carryGuestBundle(ProviderScope.containerOf(context, listen: false).read, target: t, sessions: sessions, memoCount: memoCount),
              child: Text(l10n.guestBundleCarryTo(t.handle ?? '')),
            ),
        ]),
      );
    }
    return RasqNotice(
      key: const ValueKey('guestPage.signIn'),
      margin: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm),
      title: l10n.guestBundleSignInTitle,
      text: l10n.guestBundleSignInText,
      action: Wrap(spacing: RasqSpacing.sm, children: [
        TextButton(key: const ValueKey('guestPage.login'), onPressed: () => context.push('${Routes.settings}/account-login'), child: Text(l10n.guestBundleSignInLogin)),
        TextButton(
          key: const ValueKey('guestPage.create'),
          onPressed: () async {
            final messenger = ScaffoldMessenger.maybeOf(context);
            await openRasqAccountCreation(GoRouter.of(context), ProviderScope.containerOf(context, listen: false).read,
                onMessage: (m) => messenger?.showSnackBar(SnackBar(content: Text(m))));
          },
          child: Text(l10n.guestBundleSignInCreate),
        ),
      ]),
    );
  }
}

/// バンドルを RASQ アカウントへ引き継ぐ (D-839): どれを持ち込むかを聞き(はじめは全部選んだ状態。D-461 と同じ問い)、選んだ
/// SNS アカウントを [target] の行へ移し(「この端末のみ」からは外す)、そのアカウントに切り替えて `syncBundle` でバンドルへ写す
/// (足すだけ。ほかの端末でつないだぶんは消さない)。メモは移さない(この端末の「この端末のみ」に残る)。戻り = 引き継いだ数。
/// [read] はコンテナから(切り替えで画面が作り直されても続けられるように)。
Future<int> carryGuestBundle(RasqProviderRead read, {required RasqAccountRecord target, required List<AccountSession> sessions, int memoCount = 0}) async {
  final id = target.centralAccountId;
  if (id == null || sessions.isEmpty) return 0;
  final candidates = [for (final s in sessions) RasqLoginCarryCandidate(session: s)];
  final picked = await read(rasqLoginCarryAskProvider)(
    RasqLoginCarryQuestion(accountHandle: target.handle ?? '', candidates: candidates, memoCount: memoCount, initial: {for (final c in candidates) c.key}),
  );
  final carried = [for (final s in sessions) if (picked?.contains(s.account.key) ?? false) s];
  if (carried.isEmpty) return 0;
  final accounts = read(rasqAccountsProvider.notifier);
  await accounts.addCentralSessionKeys([for (final s in carried) s.account.key], centralAccountId: id);
  await accounts.select(target.id);
  try {
    await read(orgateAccountProvider.future);
    await read(orgateAccountProvider.notifier).syncBundle(carried, prune: false, accountId: id);
  } catch (e) {
    // 写せなくても、台帳はもうそのアカウントの行(次の同期で送り直す)。
    debugPrint('guest bundle carry: $e');
  }
  read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(appL10n.guestBundleCarried(carried.length, target.handle ?? ''))));
  return carried.length;
}

class _MemosTab extends ConsumerWidget {
  const _MemosTab({required this.recordId, required this.memos, required this.name, required this.avatar});
  final String recordId;
  final List<GuestMemo> memos;
  final String name;
  final Uri? avatar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final muted = RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant);
    if (memos.isEmpty) {
      return ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [Text(context.l10n.guestBundleMemosEmpty, key: const ValueKey('guestPage.memos.empty'), style: muted)]);
    }
    return ListView.separated(
      key: const ValueKey('guestPage.memos'),
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: memos.length,
      separatorBuilder: (_, _) => Divider(height: 1, color: scheme.outlineVariant),
      itemBuilder: (_, i) => _MemoRow(recordId: recordId, memo: memos[i], name: name, avatar: avatar),
    );
  }
}

class _MemoRow extends ConsumerStatefulWidget {
  const _MemoRow({required this.recordId, required this.memo, required this.name, required this.avatar});
  final String recordId;
  final GuestMemo memo;
  final String name;
  final Uri? avatar;

  @override
  ConsumerState<_MemoRow> createState() => _MemoRowState();
}

class _MemoRowState extends ConsumerState<_MemoRow> {
  /// 注釈の付いたメモの本文を開いている。
  bool _open = false;

  Future<void> _delete() async {
    final ok = await ref.read(overlayManagerProvider).showAlert(
          id: 'guestPage.memo.delete',
          title: appL10n.guestBundleMemoDeleteTitle,
          message: appL10n.guestBundleMemoDeleteMessage,
          confirmText: appL10n.guestBundleMemoDeleteConfirm,
          cancelText: appL10n.guestBundleMemoDeleteCancel,
        );
    if (ok) await ref.read(guestMemosProvider.notifier).remove(widget.recordId, widget.memo.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final m = widget.memo;
    final muted = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
    final hidden = m.cw.isNotEmpty && !_open;
    return Padding(
      key: ValueKey('guestPage.memo.${m.id}'),
      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.xs, RasqSpacing.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RasqAvatar(imageUrl: widget.avatar, size: RasqSizes.avatarSm, fallbackLabel: widget.name),
        const SizedBox(width: RasqSpacing.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(widget.name, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 6),
              Icon(Icons.phone_iphone, size: 12, color: scheme.onSurfaceVariant),
              const SizedBox(width: 2),
              Text('${RasqDateFormat.monthDay(m.createdAt)} ${RasqDateFormat.time(m.createdAt)}', style: muted),
            ]),
            if (m.cw.isNotEmpty)
              InkWell(
                key: ValueKey('guestPage.memo.cw.${m.id}'),
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text('${m.cw}  ${_open ? context.l10n.guestBundleMemoCwHide : context.l10n.guestBundleMemoCwShow}', style: RasqTypography.bodySmall.copyWith(color: scheme.primary)),
                ),
              ),
            if (!hidden) SelectableText(m.text, key: ValueKey('guestPage.memo.text.${m.id}'), style: RasqTypography.body),
          ]),
        ),
        RasqIconButton(key: ValueKey('guestPage.memo.delete.${m.id}'), icon: Icons.delete_outline, size: 20, tooltip: context.l10n.guestBundleMemoDeleteTooltip, onPressed: _delete),
      ]),
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  _TabBarDelegate(this.bar, this.color);
  final TabBar bar;
  final Color color;
  @override
  double get minExtent => bar.preferredSize.height;
  @override
  double get maxExtent => bar.preferredSize.height;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => ColoredBox(color: color, child: bar);
  @override
  bool shouldRebuild(covariant _TabBarDelegate old) => old.bar != bar || old.color != color;
}

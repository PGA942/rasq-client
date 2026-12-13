import 'window_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart' show NotificationKind;
import 'package:rasq_overlay/rasq_overlay.dart' show FowStickPadding, OverlayPresets, RasqDropdownItem;

import '../app/navigation.dart' show RasqNavigation, lastOpenedTrend;
import '../app/providers.dart';
import '../app/router.dart' show Routes, routerProvider;
import '../backend/rasq_account.dart';
import '../features/child_safe/child_safe_providers.dart' show childGateProvider;
import '../features/child_safe/child_safe_screens.dart' show ChildSafeWindowBanner;
import '../features/home/timeline_hide.dart' show currentHomeTimelineId, hiddenTimelinesProvider;
import '../features/settings/settings_dsl.dart' show settingsAreaProvider;
import '../features/home/home_header.dart' show homeHeaderArea, homeHeaderCollapsedProvider, setHomeHeaderCollapsed;
import '../features/notifications/notification_prefs.dart' show notificationPrefsProvider;
import '../features/vc/astell_fows.dart' show openAstellCreateFow;
import '../features/vc/vc_screen.dart' show astellSearchRequests;
import '../l10n/l10n.dart';
import 'header_collapse.dart';
import 'nav_badges.dart';
import '../features/plugins/sideload_trust.dart' show ownDevKeyFingerprintsProvider;
import '../session/sns_share.dart' show snsShareProvider;
import '../features/notifications/notifications_screen.dart';
import '../features/onboarding/feature_tour.dart' show FeatureTourListener;
import '../features/onboarding/rasq_account_nudge.dart' show RasqAccountNudgeListener;
import '../features/plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import 'column_layout.dart';
import 'column_takeover.dart';
import 'extra_column.dart';
import 'headers.dart';
import 'nav.dart';
import 'pane_swipe_back.dart';
import 'scroll_to_top.dart';
import 'sidebar.dart';
import 'third_column.dart';

/// App shell: layout (モバイル / タブレット) and global nav. Overlays are
/// rendered by [AppOverlayRoot] above the whole navigator.
///
/// * < 840dp: header + content + bottom global nav.
/// * ≥ 840dp: fixed sidebar rail + main pane + third pane (検索 or 1つ前の画面);
///   VC pip docks to the bottom of the third pane (ワイヤーフレーム「タブレット」).
class RasqShell extends ConsumerWidget {
  const RasqShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // アカウントバンドル (D-087) をサーバーへ同期し続ける。シェルは常時
    // 生きているので、ここで 1 度 watch しておけばログインの増減に追随する。
    // 接続先が未設定なら何もしない。
    ref.watch(orgateBundleSyncProvider);
    // 自分の開発者鍵の指紋 (D-306) を起動時から取っておく(サイドロードの段を決める。変わってもシェルは作り直さない)。
    if (!rasqUltraLowResource) ref.listen(ownDevKeyFingerprintsProvider, (_, _) {});
    // SNS のアクセストークンの端末間共有 (D-319): 起動から見回りを続ける(新しい端末の承認の問い / 本体との同期)。
    ref.listen(snsShareProvider, (_, _) {});
    // タイルから登録した人に、最初のオンボーディングのあとで RASQ アカウントを聞く (D-413)。
    // 入れてから最初のログインのあと(ほかのオンボーディングが済んでから)RASQ の機能の紹介を開く (D-471)。
    final shell = RasqAccountNudgeListener(
      child: LayoutBuilder(builder: (context, constraints) {
        final tablet = usesTabletShell(constraints.maxWidth);
        return ScrollConfiguration(
          behavior: const RasqPaneScrollBehavior(),
          child: tablet ? _TabletLayout(shell: navigationShell) : _MobileLayout(shell: navigationShell),
        );
      }),
    );
    return rasqUltraLowResource ? shell : FeatureTourListener(child: shell);
  }

  static void openSidebar(BuildContext context, WidgetRef ref) {
    RasqSidebar.open(ref.read(overlayManagerProvider));
  }
}

/// チャイルドセーフで止めているタブは薄く出す。
String? _tabBlocked(WidgetRef ref, RasqNavTab tab) =>
    ref.watch(childGateProvider).routeBlockReason(tab.path);

void _selectTab(WidgetRef ref, RasqNavTab tab, ValueChanged<int> onSelected) {
  final reason = ref.read(childGateProvider).routeBlockReason(tab.path);
  if (reason == null) {
    onSelected(tab.index);
  } else {
    ref.read(rootMessengerKeyProvider).currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(reason)));
  }
}

void _goTab(WidgetRef ref, StatefulNavigationShell shell, int i) {
  // 開いているタブをもう一度押した (D-505): タブの中で別のページを開いていれば一番上の画面へ戻り(今までどおり)、
  // 一番上の画面ならその画面をいちばん上へ送る。
  if (i == shell.currentIndex && !(shell.route.branches[i].navigatorKey.currentState?.canPop() ?? false)) {
    ref.read(scrollToTopHubProvider).scrollToTop(RasqNavTab.values[i]);
    return;
  }
  shell.goBranch(i, initialLocation: i == shell.currentIndex);
}

/// いま開いているタブのヘッダーをしまっているか (ホーム D-377 / 通知 D-609 / DM D-610)。
bool headerCollapsedOn(WidgetRef ref, RasqNavTab tab) => switch (tab) {
      RasqNavTab.home => ref.watch(homeHeaderCollapsedProvider),
      RasqNavTab.notifications => ref.watch(headerCollapsedProvider(notificationsHeaderArea)),
      RasqNavTab.dm => ref.watch(headerCollapsedProvider(dmHeaderArea)),
      _ => false,
    };

Widget _greyed(bool blocked, Widget child) => blocked ? Opacity(opacity: 0.38, child: child) : child;

class _MobileLayout extends ConsumerWidget {
  const _MobileLayout({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // 幅の広い画面で足したカラム (D-472) が開いたまま狭くなったら、全画面に重ねて出す(中身はそのまま移す)。
    final extra = rasqUltraLowResource ? null : ref.watch(extraColumnProvider);
    // ヘッダーをしまっている間は下のタブの行もしまう (D-625、狭い画面だけ)。戻すのはヘッダーと同じ、左上に浮かべたアイコン。
    final footerHidden = extra == null && headerCollapsedOn(ref, RasqNavTab.values[shell.currentIndex]);
    return Scaffold(
      // 見守りの時間の帯 (D-307)。
      // 畳まれた stick FOW があれば、そのぶん中身を縮める (D-397)。
      body: Stack(fit: StackFit.expand, children: [
        Column(children: [const ChildSafeWindowBanner(), Expanded(child: FowStickPadding(manager: ref.watch(overlayManagerProvider), child: shell))]),
        if (extra != null) Positioned.fill(child: ColoredBox(color: scheme.surface, child: ExtraColumnView(column: extra))),
      ]),
      bottomNavigationBar: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: footerHidden
            ? const SizedBox(width: double.infinity)
            : RasqNavFooter(selectedIndex: shell.currentIndex, onSelected: (i) => _goTab(ref, shell, i)),
      ),
    );
  }
}

/// 狭い画面で使うアプリ共通のフッター。
class RasqNavFooter extends ConsumerWidget {
  const RasqNavFooter({super.key, required this.selectedIndex, required this.onSelected});

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
        key: const ValueKey('shell.footer'),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: scheme.onSurface, width: rasqNavFooterBorder))),
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: (i) => _selectTab(ref, RasqNavTab.values[i], onSelected),
          destinations: [
            for (final t in RasqNavTab.values)
              NavigationDestination(
                // バッジ (D-611): 未読の数 / 新着の点。
                icon: _greyed(_tabBlocked(ref, t) != null, _LongPressable(tab: t, child: RasqNavBadge(tab: t, blocked: _tabBlocked(ref, t) != null, child: _navIcon(t, selected: false)))),
                selectedIcon: _LongPressable(tab: t, child: RasqNavBadge(tab: t, blocked: _tabBlocked(ref, t) != null, child: _navIcon(t, selected: true))),
                label: t.label,
                tooltip: _tabBlocked(ref, t) ?? t.label,
              ),
          ],
        ),
      );
  }
}

Widget _navIcon(RasqNavTab tab, {required bool selected}) => switch (tab) {
      RasqNavTab.search => RasqSearchIcon(size: 31.2, selected: selected),
      RasqNavTab.vc => RasqAsTellIcon(size: 26, selected: selected),
      _ when tab.glyph != null => RasqGlyphIcon(tab.glyph!, selected: selected),
      _ => Icon(selected ? tab.selectedIcon : tab.icon),
    };

/// 下のタブの長押し (ユーザー指定 2026-11-23「フッターメニューを長押しした時に FOW メニュー(ヘッダーなしのボタン付き FOW)」):
/// ボタンにつながった、見出しの無い FOW の選択肢。
/// - ホーム: タブを一時的にしまう / 再表示・通知オフ
/// - 通知 / DM: 全ての通知を既読・フォロー中の通知を既読・タブを一時的にしまう / 再表示・通知オフ
/// 検索・ASTell は、まだ呼べる機能が無いので出さない(最後に開いたトレンド・画像検索・ルームを作成・画面共有は後で)。
class _LongPressable extends ConsumerWidget {
  const _LongPressable({required this.tab, required this.child});
  final RasqNavTab tab;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      key: ValueKey('shell.nav.longPress.${tab.name}'),
      onLongPress: () {
        final box = context.findRenderObject() as RenderBox;
        showNavTabMenu(context, ref, tab, box.localToGlobal(Offset.zero) & box.size, icon: child);
      },
      child: child,
    );
  }
}

/// 下のタブ(横付きのときはレール)の長押しのメニュー([_LongPressable])。
/// - ホーム: タブを一時的にしまう / 再表示・通知オフ
/// - 検索: 最後に開いたトレンドへ(開いていれば)
/// - ASTell: ルームを作成・トレンド ASTell を検索・ASTell の通知を切る / 入れる
/// - 通知 / DM: 既読・タブをしまう / 再表示・通知オフ
Future<void> showNavTabMenu(BuildContext context, WidgetRef ref, RasqNavTab tab, Rect anchor, {Widget? icon}) async {
  final manager = ref.read(overlayManagerProvider);
  final l10n = appL10n;
  final headerArea = switch (tab) {
    RasqNavTab.home => homeHeaderArea,
    RasqNavTab.notifications => notificationsHeaderArea,
    RasqNavTab.dm => dmHeaderArea,
    _ => null,
  };
  final collapsed = headerArea == null ? false : (tab == RasqNavTab.home ? ref.read(homeHeaderCollapsedProvider) : ref.read(headerCollapsedProvider(headerArea)));
  // ホームの「タブを一時的にしまう」= いま開いている TL をしまう(2026-11-26)。しまったものがあれば「タブを再表示」。
  final hiddenTls = ref.read(hiddenTimelinesProvider);
  final currentTl = currentHomeTimelineId.value;
  final notif = tab == RasqNavTab.notifications || tab == RasqNavTab.dm;
  final trend = lastOpenedTrend.value;
  final astellOn = ref.read(notificationPrefsProvider).isOn(NotificationKind.vc);
  final items = <RasqDropdownItem<String>>[
    if (notif) RasqDropdownItem(l10n.notificationsQuickReadAll, 'readAll'),
    if (notif) RasqDropdownItem(l10n.notificationsQuickReadFollowing, 'readFollowing'),
    if (tab == RasqNavTab.search && trend != null) RasqDropdownItem(l10n.appNavMenuLastTrend(trend.tag), 'trend'),
    if (tab == RasqNavTab.vc) ...[
      RasqDropdownItem(l10n.appNavMenuAstellCreate, 'astellCreate'),
      RasqDropdownItem(l10n.appNavMenuAstellSearch, 'astellSearch'),
      RasqDropdownItem(astellOn ? l10n.appNavMenuAstellNotifyOff : l10n.appNavMenuAstellNotifyOn, 'astellNotify'),
    ],
    if (tab == RasqNavTab.home) ...[
      if (hiddenTls.isNotEmpty) RasqDropdownItem(l10n.appNavMenuShowTabs, 'showTls'),
      if (currentTl != null) RasqDropdownItem(l10n.appNavMenuHideTabs, 'hideTl'),
    ] else if (headerArea != null)
      RasqDropdownItem(collapsed ? l10n.appNavMenuShowTabs : l10n.appNavMenuHideTabs, 'tabs'),
    if (headerArea != null) RasqDropdownItem(l10n.notificationsQuickOff, 'off'),
  ];
  if (items.isEmpty) return;
  final pick = await manager.showDropdown<String>(id: 'shell.nav.menu', anchor: anchor, tetherAnchorChild: icon, items: items);
  if (!context.mounted) return;
  switch (pick) {
    case 'readAll' || 'readFollowing':
      await markAllNotificationsRead(ref);
    case 'tabs':
      await setHeaderCollapsed(ref, headerArea!, !collapsed);
    case 'hideTl':
      await ref.read(hiddenTimelinesProvider.notifier).hide(currentTl!, '${ref.read(settingsAreaProvider('appearance.timeline')).value?['tabHideUntil'] ?? 'session'}');
    case 'showTls':
      await ref.read(hiddenTimelinesProvider.notifier).showAll();
    case 'off':
      ref.read(notificationPrefsProvider.notifier).setEnabled(false);
    case 'trend':
      ref.read(routerProvider).go(Routes.search);
      if (context.mounted) context.pushTrend(trend!.tag, account: trend.account);
    case 'astellCreate':
      ref.read(routerProvider).go(Routes.vc);
      await openAstellCreateFow(context, ref);
    case 'astellSearch':
      ref.read(routerProvider).go(Routes.vc);
      WidgetsBinding.instance.addPostFrameCallback((_) => astellSearchRequests.value++);
    case 'astellNotify':
      ref.read(notificationPrefsProvider.notifier).setKind(NotificationKind.vc, !astellOn);
  }
}

class _TabletLayout extends ConsumerWidget {
  const _TabletLayout({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    // ペインモデル (D-057): 第3カラムにページが開いている間は第2カラムが
    // 小型カラムへ縮み、第3カラムが大型に広がる。空のときは逆。
    // 小型 / 大型の幅は設定「カラムの幅」 (D-320) の比で決める。
    final occupied = ref.watch(thirdColumnProvider) != null;
    final layout = ref.watch(columnLayoutProvider);
    // さらに 1 カラム (D-472): 開いた画面(落書きの編集画面など)を、開いたカラムの右に足す。ほかのカラムは比のまま縮む。
    final extra = ref.watch(extraColumnProvider);
    return Scaffold(
      body: LayoutBuilder(builder: (context, constraints) {
        final extraWidth = extra == null ? 0.0 : extraColumnWidth(constraints.maxWidth - rasqNavRailWidth);
        final split = splitColumns(constraints.maxWidth - rasqNavRailWidth - extraWidth, layout);
        final col2Width = occupied ? split.small : split.large;
        // 0 から広げる(第2カラムが縮むのと同じ速さ。合わせて広がるので、途中で並びがはみ出さない)。
        Widget extraPane(ExtraColumn e) => TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: extraWidth),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              builder: (_, w, child) => SizedBox(width: w, child: child),
              child: Container(
                key: const ValueKey('shell.extraColumn'),
                decoration: BoxDecoration(color: scheme.surface, border: Border(left: BorderSide(color: scheme.outlineVariant))),
                // 広がる途中は中身を最後の幅で組み、はみ出しは切る。
                child: ClipRect(child: OverflowBox(alignment: Alignment.centerLeft, minWidth: extraWidth, maxWidth: extraWidth, child: SafeArea(child: ExtraColumnView(column: e)))),
              ),
            );
        return RasqRailScope(child: Row(children: [
          // iPad の窓の 🚥 は左上: レールのいちばん上のアイコンが重なるので、レールを下へ (D-909)。
          AvoidWindowControls(axis: Axis.vertical, child: RasqNavRail(
            selectedIndex: shell.currentIndex,
            onSelected: (i) => _goTab(ref, shell, i),
            onAvatarPressed: () {
              final tab = RasqNavTab.values[shell.currentIndex];
              final area = switch (tab) { RasqNavTab.notifications => notificationsHeaderArea, RasqNavTab.dm => dmHeaderArea, _ => null };
              if (tab == RasqNavTab.home && ref.read(homeHeaderCollapsedProvider)) {
                setHomeHeaderCollapsed(ref, false);
              } else if (area != null && ref.read(headerCollapsedProvider(area))) {
                setHeaderCollapsed(ref, area, false);
              } else {
                RasqShell.openSidebar(context, ref);
              }
            },
          )),
          PagePaneWidth(
            width: col2Width,
            // 左カラムも右へスワイプで戻る (D-388): タブの中のページは router のルートだが、幅の広い画面では端末の
            // 「スワイプで戻る」が効かなかった(デスクトップ / タブレットの横)。戻れるページがあるときだけ。
            child: Column(children: [
              const ChildSafeWindowBanner(),
              Expanded(
                // 畳まれた stick FOW がこのカラムにあれば、そのぶん中身を縮める (D-397)。
                child: FowStickPadding(
                  manager: ref.watch(overlayManagerProvider),
                  // カラムを置き換えて開く画面 (D-413: Swing を作る画面) は、このカラムの上に重ねる。
                  child: ColumnTakeoverHost(
                    column: 0,
                    child: PaneSwipeBack(
                      key: const ValueKey('pane.swipe.left'),
                      canBack: () => GoRouter.of(context).canPop(),
                      onBack: () {
                        final router = GoRouter.of(context);
                        if (router.canPop()) router.pop();
                      },
                      child: shell,
                    ),
                  ),
                ),
              ),
            ]),
          ),
          if (extra != null && extra.afterColumn == 0) extraPane(extra),
          // 第3カラム (D-056/D-057): 空のときは検索(設定で変更可)。ページが
          // 開くと広がり、M5c 以降は FOW の移動先になる。
          Expanded(
            child: Container(
              decoration: BoxDecoration(border: Border(left: BorderSide(color: scheme.outlineVariant))),
              // VC ミニプレイヤーのスタブは撤去 (D-178): AsTell は FOW で動く。
              child: SafeArea(child: FowStickPadding(manager: ref.watch(overlayManagerProvider), column: 1, child: ColumnTakeoverHost(column: 1, child: ThirdColumnView(leftTab: RasqNavTab.values[shell.currentIndex])))),
            ),
          ),
          if (extra != null && extra.afterColumn != 0) extraPane(extra),
        ]));
      }),
    );
  }
}


/// 幅の広い画面に置くアプリ共通のナビゲーション。
class RasqNavRail extends ConsumerWidget {
  const RasqNavRail({super.key, required this.selectedIndex, required this.onSelected, this.onAvatarPressed});

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onAvatarPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('shell.rail'),
      width: rasqNavRailWidth,
      alignment: Alignment.topCenter,
      decoration: BoxDecoration(border: Border(right: BorderSide(color: scheme.outlineVariant))),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(children: [
            const SizedBox(height: RasqSpacing.md),
            RasqHeaderAvatarButton(
              key: const ValueKey('rail.avatar'),
              me: ref.watch(bundleViewProvider) ? ref.watch(rasqAccountProvider) : ref.watch(currentUserProvider),
              onTap: onAvatarPressed ?? () => RasqShell.openSidebar(context, ref),
            ),
            const SizedBox(height: RasqSpacing.xl),
            for (final tab in RasqNavTab.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: RasqSpacing.sm),
                child: IconButton(
                  tooltip: _tabBlocked(ref, tab) ?? tab.label,
                  isSelected: selectedIndex == tab.index,
                  onPressed: () => _selectTab(ref, tab, onSelected),
                  icon: _greyed(_tabBlocked(ref, tab) != null, _LongPressable(tab: tab, child: RasqNavBadge(tab: tab, blocked: _tabBlocked(ref, tab) != null, child: _navIcon(tab, selected: false)))),
                  selectedIcon: _LongPressable(tab: tab, child: RasqNavBadge(tab: tab, blocked: _tabBlocked(ref, tab) != null, child: _navIcon(tab, selected: true))),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

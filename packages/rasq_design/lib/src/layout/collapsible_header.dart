import 'package:flutter/material.dart';

/// コラプシブルヘッダー＋リスト系: the top tile scrolls away, the tab bar pins.
/// Used by user pages, plugin pages, threads, reactions.
class RasqCollapsibleTabScaffold extends StatelessWidget {
  const RasqCollapsibleTabScaffold({
    super.key,
    required this.header,
    required this.tabs,
    required this.tabViews,
    this.controller,
    this.pinnedTabsBackground,
    this.nestedScrollKey,
    this.tabViewPhysics,
    this.initialIndex = 0,
    this.onRefresh,
  }) : assert(tabViews.length > 0);

  /// The collapsible top tile (e.g. UserTileLarge).
  final Widget header;

  /// Pinned tab bar (usually [RasqTabs]).
  final PreferredSizeWidget tabs;
  final List<Widget> tabViews;
  final TabController? controller;
  final Color? pinnedTabsBackground;

  /// 中の [NestedScrollView] のキー (D-514)。`GlobalKey<NestedScrollViewState>` を渡すと、タブの一覧の位置
  /// (`innerController`)を外から見て、いちばん上へ送れる。
  final Key? nestedScrollKey;

  /// タブの中身の横のスワイプ (D-514)。`NeverScrollableScrollPhysics` で、指をチャートに置いている間などに止める。
  final ScrollPhysics? tabViewPhysics;

  /// はじめに開くタブ (D-902、[controller] が無いとき)。範囲の外なら先頭。
  final int initialIndex;

  /// ヘッダーより上まで引っ張ったときの再読み込み (D-902)。null なら引っ張っても何もしない。
  /// タブの中の一覧がいちばん上で、ヘッダーも出ているときだけ始まる(タブの中身の一覧の通知 = 深さ 2 を見る)。
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final bg = pinnedTabsBackground ?? Theme.of(context).colorScheme.surface;
    Widget body(TabController ctrl) => NestedScrollView(
          key: nestedScrollKey,
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverOverlapAbsorber(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
              sliver: SliverToBoxAdapter(child: header),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _PinnedTabsDelegate(tabs, bg),
            ),
          ],
          body: TabBarView(controller: ctrl, physics: tabViewPhysics, children: tabViews),
        );
    Widget wrap(TabController ctrl) {
      final refresh = onRefresh;
      if (refresh == null) return body(ctrl);
      return RefreshIndicator(
        key: const ValueKey('collapsible.refresh'),
        onRefresh: refresh,
        // NestedScrollView の上で: 外の一覧(深さ 0)はヘッダーを畳むだけ。タブの中の縦の一覧(TabBarView の中 = 深さ 2)が
        // いちばん上から引っ張られたときに出す。
        notificationPredicate: (n) => n.depth == 2 && n.metrics.axis == Axis.vertical,
        child: body(ctrl),
      );
    }

    if (controller != null) return wrap(controller!);
    final start = initialIndex >= 0 && initialIndex < tabViews.length ? initialIndex : 0;
    return DefaultTabController(length: tabViews.length, initialIndex: start, child: Builder(builder: (context) => wrap(DefaultTabController.of(context))));
  }
}

class _PinnedTabsDelegate extends SliverPersistentHeaderDelegate {
  _PinnedTabsDelegate(this.tabs, this.background);
  final PreferredSizeWidget tabs;
  final Color background;

  @override
  double get minExtent => tabs.preferredSize.height;
  @override
  double get maxExtent => tabs.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => ColoredBox(color: background, child: tabs);

  @override
  bool shouldRebuild(covariant _PinnedTabsDelegate old) => old.tabs != tabs || old.background != background;
}

import 'window_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart' hide Page;
import 'package:rasq_overlay/rasq_overlay.dart';

import '../app/providers.dart';
import '../l10n/l10n.dart';
import 'scroll_to_top.dart' show scrollToTopIn;
import 'third_column.dart';

/// ルーターで積んだページの名前 (D-966、ユーザー指摘 2026-12-17「設定画面で < の履歴が出てこない」): 長押しの履歴は
/// 第3カラムのページ (D-059) だけだった。[RasqPageHeader] が自分のページ(go_router の `pageKey`)の名前を覚え、
/// < の長押しで go_router の積み(`currentConfiguration`)を名前つきで出す。名前の無いページは飛ばす。
final _pageTitles = <LocalKey, String>{};

void rememberPageTitle(BuildContext context, String title) {
  final key = ModalRoute.of(context)?.settings is Page ? (ModalRoute.of(context)!.settings as Page).key : null;
  if (key == null || title.isEmpty) return;
  if (_pageTitles.length > 200) _pageTitles.remove(_pageTitles.keys.first);
  _pageTitles[key] = title;
}

/// go_router の積みのページの key(下から順、シェルの中も)。
List<LocalKey> routerPageKeys(RouteMatchList list) {
  final out = <LocalKey>[];
  void walk(List<RouteMatchBase> ms) {
    for (final m in ms) {
      switch (m) {
        case ImperativeRouteMatch():
          out.add(m.pageKey);
        case ShellRouteMatch():
          walk(m.matches);
        case RouteMatch():
          out.add(m.pageKey);
      }
    }
  }

  walk(list.matches);
  return out;
}

/// いまのページから戻れる先(近い順、名前のあるものだけ)と、そこまでに閉じるページの数。
List<({String title, int pops})> routerBackChain(RouteMatchList list) {
  final keys = routerPageKeys(list);
  final out = <({String title, int pops})>[];
  for (var i = keys.length - 2; i >= 0; i--) {
    final t = _pageTitles[keys[i]];
    if (t != null) out.add((title: t, pops: keys.length - 1 - i));
  }
  return out;
}

@visibleForTesting
void debugClearPageTitles() => _pageTitles.clear();

Future<void> _routerBackMenu(BuildContext ctx) async {
  final router = GoRouter.maybeOf(ctx);
  if (router == null) return;
  final chain = routerBackChain(router.routerDelegate.currentConfiguration);
  if (chain.isEmpty) return;
  final box = ctx.findRenderObject() as RenderBox;
  final anchor = box.localToGlobal(Offset.zero) & box.size;
  final manager = ProviderScope.containerOf(ctx, listen: false).read(overlayManagerProvider);
  final picked = await manager.showDropdown<int>(id: 'page.back', anchor: anchor, dense: true, items: [
    for (final c in chain) RasqDropdownItem(c.title, c.pops),
  ]);
  if (picked == null || !ctx.mounted) return;
  for (var i = 0; i < picked && router.canPop(); i++) {
    router.pop();
  }
}

/// ヘッダー4種 (原典: UI_Elements「ヘッダー（4種）」). All expose the same
/// 56dp height so content offsets are stable across tabs.

/// 幅の広い画面(左にナビゲーションのレールがある)か (D-429)。レールがあれば、ホーム / 通知(DM)/ 検索のヘッダーの左のアイコン
/// (アカウント、押すとサイドバー)はレールの下端へ移る(スマホのフッターメニューに当たる所)。
class RasqRailScope extends InheritedWidget {
  const RasqRailScope({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<RasqRailScope>() != null;

  @override
  bool updateShouldNotify(RasqRailScope oldWidget) => false;
}

/// ヘッダーの左のアイコン。レールの中では [RasqHeaderAvatarButton] をそのまま使う。
Widget _leadingAvatar(BuildContext context, UserSummary me, VoidCallback? onTap) =>
    RasqRailScope.of(context) ? const SizedBox(width: RasqSpacing.xs) : RasqHeaderAvatarButton(me: me, onTap: onTap);

/// ホームヘッダー: avatar (opens sidebar) + VC widget + trailing chevron.
class RasqHomeHeader extends StatelessWidget implements PreferredSizeWidget {
  const RasqHomeHeader({super.key, required this.me, this.onAvatarTap, this.vcWidget, this.onTrailingTap, this.trailingIcon = Icons.keyboard_arrow_down, this.trailingTooltip, this.trailingKey});

  final UserSummary me;
  final VoidCallback? onAvatarTap;

  /// VCウィジェット (参加中のVC表示) — host-only slot.
  final Widget? vcWidget;
  final VoidCallback? onTrailingTap;
  final IconData trailingIcon;
  final String? trailingTooltip;
  final Key? trailingKey;

  @override
  Size get preferredSize => const Size.fromHeight(RasqSizes.headerHeight);

  @override
  Widget build(BuildContext context) => _HeaderBar(
        leading: _leadingAvatar(context, me, onAvatarTap),
        middle: vcWidget ?? const SizedBox.shrink(),
        middleAlignment: Alignment.centerLeft,
        trailing: RasqIconButton(key: trailingKey, icon: trailingIcon, onPressed: onTrailingTap, tooltip: trailingTooltip ?? context.l10n.shellHeaderTimelineSwitchTooltip),
      );
}

/// しまったホームヘッダー (D-377): バーもタブ行も無く、TL の上に**浮かべて**左のアイコンと新着(AsTell / Swing、1 分だけ)だけ。
/// D-410: 右端の ↓ は無くし、**浮かべたアイコンを押すとヘッダーを戻す**(しまっている間、アイコンはサイドバーを開かない)。
/// D-437: レールのある幅の広い画面では、アイコンを浮かべない(レールの一番上のアイコンと 2 つになっていた)。
/// そのときはレールのアイコンを押すとヘッダーを戻す(`RasqShell` の `_TabletLayout`)。
class RasqFloatingHomeHeader extends StatelessWidget {
  const RasqFloatingHomeHeader({super.key, required this.me, this.arrivals, required this.onExpand, this.expandKey = const ValueKey('home.header.expand')});
  final UserSummary me;
  final Widget? arrivals;

  /// アイコンを押したとき(ヘッダーを戻す)。
  final VoidCallback onExpand;

  /// 浮かべたアイコンのキー(通知 / DM でも使う、D-609 / D-610)。
  final Key expandKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget float(Widget child) => Material(color: scheme.surface, elevation: 3, shape: const CircleBorder(), clipBehavior: Clip.antiAlias, child: child);
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: RasqSizes.headerHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm),
          child: Row(children: [
            if (!RasqRailScope.of(context)) ...[
              AvoidWindowControls(child: float(Tooltip(message: context.l10n.shellHeaderExpandTooltip, child: RasqHeaderAvatarButton(key: expandKey, me: me, onTap: onExpand, semanticsLabel: context.l10n.shellHeaderExpandTooltip)))),
              const SizedBox(width: RasqSpacing.sm),
            ],
            Expanded(child: Align(alignment: Alignment.centerLeft, child: arrivals ?? const SizedBox.shrink())),
          ]),
        ),
      ),
    );
  }
}

/// 通知ヘッダー: like home but no VC widget, explicit title.
class RasqNotificationHeader extends StatelessWidget implements PreferredSizeWidget {
  const RasqNotificationHeader({super.key, required this.me, this.onAvatarTap, this.onTrailingTap, this.title, this.trailing, this.trailingTooltip, this.trailingKey});

  final UserSummary me;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onTrailingTap;
  final String? title;

  /// 右端の ↑ の代わりに置く部品(第3カラムの通知では第3カラムの設定ボタン、D-397)。
  final Widget? trailing;

  /// 右端の ↑ の説明とキー(通知 / DM では「ヘッダーをしまう」、D-609 / D-610)。
  final String? trailingTooltip;
  final Key? trailingKey;

  @override
  Size get preferredSize => const Size.fromHeight(RasqSizes.headerHeight);

  @override
  Widget build(BuildContext context) => _HeaderBar(
        leading: _leadingAvatar(context, me, onAvatarTap),
        middle: title == null ? const SizedBox.shrink() : Text(title!, style: RasqTypography.title),
        trailing: trailing ?? RasqIconButton(key: trailingKey, icon: Icons.keyboard_arrow_up, onPressed: onTrailingTap, tooltip: trailingTooltip ?? context.l10n.shellHeaderScrollToTopTooltip),
      );
}

/// 検索ヘッダー: search bar is the main actor. Shared by 検索 and DM tabs.
class RasqSearchHeader extends StatelessWidget implements PreferredSizeWidget {
  const RasqSearchHeader({super.key, required this.me, this.onAvatarTap, this.hintText, this.controller, this.onSubmitted, this.onDropdownTap, this.onSearchTap, this.readOnly = false, this.trailing, this.focusNode});

  final UserSummary me;
  final VoidCallback? onAvatarTap;
  final String? hintText;
  final TextEditingController? controller;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onDropdownTap;
  final VoidCallback? onSearchTap;
  final bool readOnly;
  final Widget? trailing;
  final FocusNode? focusNode;

  @override
  Size get preferredSize => const Size.fromHeight(RasqSizes.headerHeight);

  @override
  Widget build(BuildContext context) => _HeaderBar(
        leading: _leadingAvatar(context, me, onAvatarTap),
        middle: RasqSearchBar(controller: controller, focusNode: focusNode, hintText: hintText ?? context.l10n.shellHeaderSearchHint, onSubmitted: onSubmitted, onDropdownTap: onDropdownTap, onTap: onSearchTap, readOnly: readOnly),
        middlePadding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm),
        trailing: trailing ?? const SizedBox(width: RasqSpacing.sm),
      );
}

/// Gives a full-screen page access to the same sidebar as the tab shell.
class PageSidebarScope extends InheritedWidget {
  const PageSidebarScope({super.key, required this.onOpen, required super.child});

  final VoidCallback onOpen;

  static VoidCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageSidebarScope>()?.onOpen;

  @override
  bool updateShouldNotify(PageSidebarScope oldWidget) => onOpen != oldWidget.onOpen;
}

/// ページヘッダー: 戻る＋タイトル＋`…`.
class RasqPageHeader extends StatelessWidget implements PreferredSizeWidget {
  const RasqPageHeader({super.key, required this.title, this.onBack, this.onMore, this.actions = const [], this.leadingAvatar, this.leading, this.bottom, this.showMore = true, this.closeIcon = false, this.showBack = true, this.titleWidget});

  /// タイトルの代わりに真ん中に置く部品(Web カラムの操作欄、D-801)。[title] は使わない。
  final Widget? titleWidget;

  /// 戻るを × で出す (D-772: PlusEdit など、閉じると編集をやめる画面)。動きは戻ると同じ。
  final bool closeIcon;
  final bool showBack;

  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onMore;
  final List<Widget> actions;

  /// 右端の … を出すか(ストアホームは … の代わりに歯車、D-353)。[onMore] が無ければ出さない。
  final bool showMore;

  /// Optional avatar between back and title (スレッド展開画面 / リアクション).
  final UserSummary? leadingAvatar;

  /// 戻るの右に置く任意の部品(RAi ホームのサイドバーのボタンなど、D-214)。
  final Widget? leading;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize => Size.fromHeight(RasqSizes.headerHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    // 第3カラム内のページ (D-059): 戻りはこの < に統合される(カラム専用の
    // ヘッダー行は出さない)。長押しで「どこまで戻るか」のドロップダウン
    // (この長押し履歴は将来他の画面の < にも広げる予定)。
    final paneEntry = PaneScope.maybeOf(context)?.entry;
    final inPane = paneEntry != null && paneEntry.location != null;
    final openSidebar = PageSidebarScope.of(context);
    // D-966: ルーターで積んだページ(設定など)にも長押しの履歴。このページの名前を覚えておく。
    if (!inPane) rememberPageTitle(context, title);
    final bar = _HeaderBar(
      leading: Row(mainAxisSize: MainAxisSize.min, children: [
        if (showBack)
        // 既定の戻るは GoRouter を優先する — go_router 管理下のネスト
        // ナビゲータを直接 pop すると `!_debugLocked` アサーションで落ちる
        // ことがある(リストページ等の戻るボタン)。
        Builder(builder: (ctx) {
          return RasqActionButton.icon(
            key: inPane ? const ValueKey('thirdColumn.back.button') : null,
            icon: closeIcon ? Icons.close : Icons.arrow_back_ios_new,
            tooltip: closeIcon ? MaterialLocalizations.of(context).closeButtonTooltip : context.l10n.shellHeaderBackTooltip,
            onTap: onBack ??
                () {
                  if (inPane) return paneBackTo(ctx, paneEntry, target: paneEntry.previous);
                  final router = GoRouter.maybeOf(context);
                  if (router?.canPop() ?? false) {
                    router!.pop();
                  } else {
                    Navigator.of(context).maybePop();
                  }
                },
            onLongPress: !inPane
                ? (onBack != null || closeIcon ? null : () => _routerBackMenu(ctx))
                : () async {
                    final box = ctx.findRenderObject() as RenderBox;
                    final anchor = box.localToGlobal(Offset.zero) & box.size;
                    final manager = ProviderScope.containerOf(ctx, listen: false).read(overlayManagerProvider);
                    final picked = await manager.showDropdown<(ThirdColumnEntry?,)>(id: 'thirdColumn.back', anchor: anchor, dense: true, items: [
                      for (final p in paneBackChain(paneEntry)) RasqDropdownItem(p.title, (p,)),
                      RasqDropdownItem(ctx.l10n.shellHeaderCloseButton, (null,)),
                    ]);
                    if (picked != null && ctx.mounted) paneBackTo(ctx, paneEntry, target: picked.$1);
                  },
          );
        }),
        if (openSidebar != null)
          RasqIconButton(
            icon: Icons.menu,
            tooltip: context.l10n.shellHeaderOpenSidebarSemantics,
            onPressed: openSidebar,
          ),
        if (leadingAvatar != null) RasqAvatar(imageUrl: leadingAvatar!.avatarUrl, size: RasqSizes.avatarSm, fallbackLabel: leadingAvatar!.displayName),
        ?leading,
      ]),
      middle: titleWidget ?? Text(title, style: RasqTypography.title, overflow: TextOverflow.ellipsis),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        ...actions,
        // … は押して何かが起きるページだけ(ユーザー指定 2026-11-23: 機能の割り当ての無いページでは出さない)。
        if (showMore && onMore != null) RasqIconButton(icon: Icons.more_horiz, onPressed: onMore, tooltip: context.l10n.shellHeaderMenuTooltip),
      ]),
    );
    // 短押しでページのいちばん上へ (D-793、iOS のステータスバーのタップと同じ)。ボタン(戻る / … など)は先に押される。
    // 送る先は、このヘッダーを持つ Scaffold の中で、いま見えている縦の一覧(下のナビの押し直しと同じ [scrollToTopIn])。
    final tappable = Builder(
      builder: (ctx) => GestureDetector(
        key: const ValueKey('pageHeader.scrollToTop'),
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onTap: () {
          final page = Scaffold.maybeOf(ctx)?.context;
          if (page != null && page.mounted) scrollToTopIn(page);
        },
        child: bar,
      ),
    );
    if (bottom == null) return tappable;
    return Column(mainAxisSize: MainAxisSize.min, children: [tappable, bottom!]);
  }
}

/// ヘッダーの左のアカウントのアイコン(押すとサイドバー)。幅の広い画面ではナビゲーションのレールの下端にも (D-429)。
class RasqHeaderAvatarButton extends StatelessWidget {
  const RasqHeaderAvatarButton({super.key, required this.me, this.onTap, this.semanticsLabel});
  final UserSummary me;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: semanticsLabel ?? context.l10n.shellHeaderOpenSidebarSemantics,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox(
            width: RasqSizes.minTap,
            height: RasqSizes.minTap,
            child: Center(child: RasqAvatar(imageUrl: me.avatarUrl, size: RasqSizes.avatarMd - 4, fallbackLabel: me.displayName)),
          ),
        ),
      );
}

class _HeaderBar extends StatelessWidget {
  const _HeaderBar({required this.leading, required this.middle, required this.trailing, this.middleAlignment = Alignment.center, this.middlePadding = EdgeInsets.zero});
  final Widget leading;
  final Widget middle;
  final Widget trailing;
  final Alignment middleAlignment;
  final EdgeInsets middlePadding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: RasqSizes.headerHeight,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.onSurface, width: 1.2))),
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm),
          child: Row(children: [
            // iPad の窓の 🚥 に重なるときは右へ (D-909)。
            AvoidWindowControls(child: leading),
            Expanded(child: Padding(padding: middlePadding, child: Align(alignment: middleAlignment, child: middle))),
            trailing,
          ]),
        ),
      ),
    );
  }
}
